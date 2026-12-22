"""Orb — adaptateur de plateforme Hermes pour l'app iPhone Orb.

Transport HTTP local au VPS (derrière Caddy en HTTPS public, ou sur l'IP
WireGuard) avec :
- POST /orb/messages  : l'app envoie un message (dispatch vers le gateway Hermes)
- GET  /orb/messages  : long-poll des messages sortants mis en file (réponses
                        de l'agent + résultats de cron, y compris hors ligne)
- POST /orb/ack       : accusé de réception par l'app (nettoyage de la file)
- GET  /orb/health    : contrôle de connexion (auth requise)

Le cron Hermes livre via deliver=orb (canal ORB_HOME_CHANNEL) : le message
est écrit dans la même mailbox persistée, que l'app relève à l'ouverture.
Le standalone_sender_fn couvre le cas d'un job cron exécuté hors du
processus gateway.
"""

from __future__ import annotations

import asyncio
import base64
import hashlib
import hmac
import json
import os
import re
import time
import uuid
from pathlib import Path
from typing import Any

from gateway.config import Platform, PlatformConfig
from gateway.platforms._shared import extra_or_secret, get_scoped_secret, seed_extra_from_env
from gateway.platforms.base import BasePlatformAdapter, SendResult
from gateway.platforms.event import MessageEvent, MessageType

try:
    from .hermes_models import list_models as _list_models
    from .hermes_models import set_model as _set_model
    from .outbox import MailboxStore, default_mailbox_path, split_bubbles
    from .planning_store import default_planning_store
    from .vault_bridge import list_entries as vault_list_entries
    from .vault_bridge import sync_entries as vault_sync_entries
except ImportError:  # chargé comme fichier simple dans les tests
    from hermes_models import list_models as _list_models
    from hermes_models import set_model as _set_model
    from outbox import MailboxStore, default_mailbox_path, split_bubbles
    from planning_store import default_planning_store
    from vault_bridge import list_entries as vault_list_entries
    from vault_bridge import sync_entries as vault_sync_entries

_DEFAULT_CHAT_ID = "nathan"
_DEFAULT_USER_ID = "nathan"
_TYPING_TTL = 8.0


def _mailbox_from_config(pconfig: Any) -> MailboxStore:
    extra = getattr(pconfig, "extra", None) or {}
    raw = str(extra.get("mailbox_path") or "").strip() if isinstance(extra, dict) else ""
    return MailboxStore(Path(raw) if raw else default_mailbox_path())


async def _standalone_send(pconfig, chat_id, message, *, thread_id=None, media_files=None, force_document=False, **_kw):
    """Livraison cron hors processus gateway : écrit directement dans la mailbox."""
    try:
        store = _mailbox_from_config(pconfig)
        item = store.append(str(chat_id), str(message), kind="text")
        return {"success": True, "platform": "orb", "chat_id": str(chat_id), "message_id": str(item["seq"])}
    except Exception as exc:  # noqa: BLE001 - surface l'erreur au dispatcher cron
        return {"error": f"Orb standalone send failed: {exc}"}


_MAX_ATTACHMENT_BYTES = 8 * 1024 * 1024
_MAX_TOTAL_ATTACHMENT_BYTES = 25 * 1024 * 1024
_MAX_ATTACHMENTS = 10


def _hermes_home() -> Path:
    try:
        from hermes_constants import get_hermes_home  # type: ignore

        return Path(get_hermes_home())
    except Exception:
        return Path(os.environ.get("HERMES_HOME", Path.home() / ".hermes"))


def _attachments_dir() -> Path:
    raw = os.environ.get("ORB_ATTACHMENTS_PATH", "").strip()
    if raw:
        return Path(raw)
    return _hermes_home() / "orb" / "attachments"


def _save_attachments(raw: Any) -> list[tuple[Path, str, str]]:
    """Sauvegarde les pièces jointes base64 de l'app dans ~/.hermes/orb/attachments/."""
    if raw is None:
        return []
    if not isinstance(raw, list):
        raise ValueError("attachments doit être une liste")
    if len(raw) > _MAX_ATTACHMENTS:
        raise ValueError(f"maximum {_MAX_ATTACHMENTS} pièces jointes par message")
    directory = _attachments_dir()
    directory.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(directory, 0o700)
    except OSError:
        pass
    saved: list[tuple[Path, str, str]] = []
    total = 0
    for item in raw:
        if not isinstance(item, dict):
            raise ValueError("chaque pièce jointe doit être un objet")
        encoded = str(item.get("data_base64") or "")
        if not encoded:
            raise ValueError("data_base64 requis pour chaque pièce jointe")
        try:
            data = base64.b64decode(encoded, validate=True)
        except Exception as exc:
            raise ValueError("data_base64 invalide") from exc
        if len(data) > _MAX_ATTACHMENT_BYTES:
            raise ValueError("pièce jointe trop volumineuse (8 Mo maximum par fichier)")
        total += len(data)
        if total > _MAX_TOTAL_ATTACHMENT_BYTES:
            raise ValueError("total des pièces jointes trop volumineux (25 Mo maximum)")
        filename = re.sub(r"[^A-Za-z0-9._-]+", "_", str(item.get("filename") or "fichier")).strip("._") or "fichier"
        mime = str(item.get("mime_type") or item.get("mime") or "application/octet-stream")
        path = directory / f"{uuid.uuid4().hex[:12]}-{filename}"
        path.write_bytes(data)
        saved.append((path, filename, mime))
    return saved


def _make_media_file(path: Path, filename: str, mime: str):
    """Construit un MediaFile Hermes si le type existe, sinon None (défensif)."""
    try:
        from gateway.platforms.event import MediaFile  # type: ignore
    except Exception:
        return None
    import dataclasses

    values = {
        "path": str(path),
        "file_path": str(path),
        "filepath": str(path),
        "filename": filename,
        "name": filename,
        "mime_type": mime,
        "content_type": mime,
        "mime": mime,
        "media_type": mime,
        "size": path.stat().st_size if path.exists() else 0,
    }
    try:
        if dataclasses.is_dataclass(MediaFile):
            names = {f.name for f in dataclasses.fields(MediaFile)}
            return MediaFile(**{k: v for k, v in values.items() if k in names})
        return MediaFile(str(path))  # type: ignore[call-arg]
    except Exception:
        return None


def _outgoing_attachment_payload(path: Path) -> dict[str, Any] | None:
    import mimetypes

    try:
        data = path.read_bytes()
    except OSError:
        return None
    if not data or len(data) > _MAX_ATTACHMENT_BYTES:
        return None
    mime = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    return {
        "filename": path.name,
        "mime_type": mime,
        "data_base64": base64.b64encode(data).decode("ascii"),
    }


def _collect_outgoing_attachments(
    content: str, metadata: Any
) -> tuple[str, list[dict[str, Any]]]:
    """Extrait les fichiers à joindre au message sortant vers l'app.

    - Chemins absolus mentionnés dans le texte et situés dans le dossier des
      pièces jointes Orb (retirés du texte livré, remplacés par le visuel app).
    - Fichiers présents dans metadata (media_files/attachments du gateway).
    """
    attachments: list[dict[str, Any]] = []
    clean = content
    base = _attachments_dir().resolve()

    def _under_attachments_dir(candidate: Path) -> bool:
        try:
            return candidate.resolve().is_relative_to(base)
        except Exception:
            return False

    for token in re.findall(r"[A-Za-z]:\\[^\s\"'<>)\]]+|/[^\s\"'<>)\]]+", content):
        token = token.rstrip(".,;:!?*`'\"")
        path = Path(token).expanduser()
        if not _under_attachments_dir(path) or not path.is_file():
            continue
        payload = _outgoing_attachment_payload(path)
        if payload is None:
            continue
        attachments.append(payload)
        clean = clean.replace(token, "").strip()

    meta_items: list[Any] = []
    if isinstance(metadata, dict):
        for key in ("media_files", "attachments", "media", "files"):
            value = metadata.get(key)
            if isinstance(value, list):
                meta_items.extend(value)
            elif value is not None:
                meta_items.append(value)
    for item in meta_items:
        raw_path: Any = None
        if isinstance(item, (str, os.PathLike)):
            raw_path = item
        elif isinstance(item, dict):
            raw_path = item.get("path") or item.get("file_path") or item.get("filepath")
        elif hasattr(item, "path"):
            raw_path = getattr(item, "path")
        if raw_path is None:
            continue
        path = Path(str(raw_path)).expanduser()
        if not path.is_file():
            continue
        payload = _outgoing_attachment_payload(path)
        if payload is not None and payload not in attachments:
            attachments.append(payload)

    # Nettoie les lignes devenues vides après retrait des chemins.
    clean = re.sub(r"\n{3,}", "\n\n", clean).strip()
    return clean, attachments[:_MAX_ATTACHMENTS]


def _attach_media_files(event_kwargs: dict[str, Any], saved: list[tuple[Path, str, str]]) -> None:
    """Ajoute media_files/attachments à l'événement si MessageEvent les supporte."""
    import dataclasses

    try:
        field_names = (
            {f.name for f in dataclasses.fields(MessageEvent)}
            if dataclasses.is_dataclass(MessageEvent)
            else set()
        )
    except Exception:
        field_names = set()
    media_files = []
    for path, filename, mime in saved:
        media = _make_media_file(path, filename, mime)
        if media is not None:
            media_files.append(media)
    if not media_files:
        return
    if "media_files" in field_names:
        event_kwargs["media_files"] = media_files
    elif "attachments" in field_names:
        event_kwargs["attachments"] = media_files


def check_requirements() -> bool:
    if not get_scoped_secret("ORB_TOKEN", "").strip():
        return False
    try:
        import aiohttp  # noqa: F401
    except ImportError:
        return False
    return True


def validate_config(config) -> bool:
    return bool(extra_or_secret(getattr(config, "extra", None), "token", "ORB_TOKEN"))


def _env_enablement() -> dict | None:
    token = get_scoped_secret("ORB_TOKEN", "").strip()
    if not token:
        return None
    return {"token": token, **seed_extra_from_env(
        (
            ("ORB_PORT", "port", int),
            ("ORB_HOST", "host", None),
            ("ORB_ALLOWED_USERS", "allowed_users", None),
        ),
        home_env="ORB_HOME_CHANNEL",
    )}


class OrbAdapter(BasePlatformAdapter):
    """Plateforme « orb » : l'app iPhone Orb parle au gateway via HTTP + mailbox."""

    def __init__(self, config: PlatformConfig):
        super().__init__(config, Platform("orb"))
        extra = getattr(config, "extra", None) or {}
        self.token = extra_or_secret(extra, "token", "ORB_TOKEN")
        self.host = str(extra.get("host") or get_scoped_secret("ORB_HOST", "127.0.0.1")).strip() or "127.0.0.1"
        try:
            self.port = int(extra.get("port") or get_scoped_secret("ORB_PORT", "8650") or 8650)
        except (TypeError, ValueError):
            self.port = 8650
        self.home_channel = str(
            extra.get("home_channel") or get_scoped_secret("ORB_HOME_CHANNEL", _DEFAULT_CHAT_ID) or _DEFAULT_CHAT_ID
        )
        self.store = _mailbox_from_config(config)
        self.planning = default_planning_store()
        self._runner = None
        self._site = None
        self._typing: dict[str, float] = {}

    # -- cycle de vie -----------------------------------------------------

    async def connect(self, *, is_reconnect: bool = False) -> bool:
        from aiohttp import web

        app = web.Application()
        app.router.add_get("/orb/health", self._handle_health)
        app.router.add_post("/orb/messages", self._handle_post_message)
        app.router.add_get("/orb/messages", self._handle_poll_messages)
        app.router.add_post("/orb/ack", self._handle_ack)
        app.router.add_get("/orb/planning", self._handle_get_planning)
        app.router.add_put("/orb/planning", self._handle_put_planning)
        app.router.add_get("/orb/vault", self._handle_get_vault)
        app.router.add_put("/orb/vault", self._handle_put_vault)
        app.router.add_get("/orb/models", self._handle_get_models)
        app.router.add_put("/orb/model", self._handle_put_model)

        self._runner = web.AppRunner(app)
        await self._runner.setup()
        self._site = web.TCPSite(self._runner, self.host, self.port)
        await self._site.start()
        self._mark_connected()
        return True

    async def disconnect(self) -> None:
        if self._site is not None:
            await self._site.stop()
            self._site = None
        if self._runner is not None:
            await self._runner.cleanup()
            self._runner = None
        self._mark_disconnected()

    # -- sortant (gateway -> app) ------------------------------------------

    async def send(self, chat_id, content, reply_to=None, metadata=None):
        if content is None or str(content).strip() == "":
            return SendResult(success=False, message_id=None, error="empty message")
        clean_text, attachments = _collect_outgoing_attachments(str(content), metadata)
        bubbles = split_bubbles(clean_text) or [""]
        for index, bubble in enumerate(bubbles):
            item = self.store.append(
                str(chat_id),
                bubble,
                kind="text",
                reply_to=str(reply_to) if reply_to else None,
                attachments=(attachments or None) if index == len(bubbles) - 1 else None,
            )
        return SendResult(success=True, message_id=str(item["seq"]))

    # Le gateway rappelle send_typing toutes les quelques secondes pendant qu'il travaille.
    async def send_typing(self, chat_id, *args, **kwargs):
        self._typing[str(chat_id)] = time.time()

    async def stop_typing(self, chat_id, *args, **kwargs):
        self._typing.pop(str(chat_id), None)

    def _is_typing(self, chat_id: str) -> bool:
        return time.time() - self._typing.get(chat_id, 0.0) < _TYPING_TTL

    async def get_chat_info(self, chat_id):
        return {"name": "Orb", "type": "dm"}

    # -- HTTP ---------------------------------------------------------------

    def _authorized(self, request) -> bool:
        if not self.token:
            return False
        header = request.headers.get("Authorization", "")
        expected = f"Bearer {self.token}"
        return hmac.compare_digest(header, expected)

    def _check_auth(self, request):
        from aiohttp import web

        if self._authorized(request):
            return None
        return web.json_response({"error": "unauthorized"}, status=401)

    async def _handle_health(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        return web.json_response({"status": "ok", "platform": "orb"})

    async def _handle_post_message(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            body = await request.json()
        except Exception:
            return web.json_response({"error": "invalid json"}, status=400)
        text = str(body.get("text") or "").strip()
        try:
            saved = _save_attachments(body.get("attachments"))
        except ValueError as exc:
            return web.json_response({"error": str(exc)}, status=400)
        if not text and not saved:
            return web.json_response({"error": "text is required"}, status=400)
        if saved:
            paths = ", ".join(str(p) for p, _name, _mime in saved)
            text = f"{text}\n\n[Pièce(s) jointe(s) de Nathan : {paths}]".strip()
        chat_id = str(body.get("chat_id") or self.home_channel or _DEFAULT_CHAT_ID)
        user_id = str(body.get("user_id") or _DEFAULT_USER_ID)
        message_id = str(body.get("message_id") or hashlib.sha256(f"{time.time()}:{text}".encode()).hexdigest()[:16])

        source = self.build_source(
            chat_id=chat_id,
            chat_name="Orb",
            chat_type="dm",
            user_id=user_id,
            user_name="Nathan",
        )
        event_kwargs: dict[str, Any] = {
            "text": text,
            "message_type": MessageType.TEXT,
            "source": source,
            "message_id": message_id,
        }
        if saved:
            _attach_media_files(event_kwargs, saved)
        event = MessageEvent(**event_kwargs)
        await self.send_typing(chat_id)
        try:
            await self.handle_message(event)
        except Exception as exc:  # noqa: BLE001
            return web.json_response({"error": str(exc)}, status=503)
        return web.json_response({"accepted": True, "message_id": message_id}, status=202)

    async def _handle_poll_messages(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        chat_id = str(request.query.get("chat_id") or self.home_channel or _DEFAULT_CHAT_ID)
        try:
            after = int(request.query.get("after") or 0)
        except ValueError:
            after = 0
        try:
            wait = float(request.query.get("wait") or 0)
        except ValueError:
            wait = 0.0
        wait = max(0.0, min(wait, 25.0))

        known = request.query.get("typing")
        deadline = time.time() + wait
        while True:
            items, cursor = self.store.fetch(chat_id, after)
            typing = self._is_typing(chat_id)
            changed = known in ("0", "1") and typing != (known == "1")
            if items or changed or time.time() >= deadline:
                return web.json_response({"messages": items, "cursor": cursor, "typing": typing})
            await asyncio.sleep(0.5)

    async def _handle_ack(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            body = await request.json()
            after = int(body.get("after") or 0)
        except Exception:
            return web.json_response({"error": "invalid body"}, status=400)
        self.store.ack(after)
        return web.json_response({"ok": True})

    # -- planning ------------------------------------------------------------

    async def _handle_get_planning(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        return web.json_response(self.planning.get())

    async def _handle_put_planning(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            body = await request.json()
        except Exception:
            return web.json_response({"error": "invalid json"}, status=400)
        try:
            base = body.get("baseRevision", body.get("revision", 0))
            payload = {
                "events": body.get("events") or [],
                "scheduleBlocks": body.get("scheduleBlocks") or [],
                "tasks": body.get("tasks") or [],
            }
            saved = self.planning.replace(payload, int(base))
        except (ValueError, TypeError) as exc:
            return web.json_response({"error": str(exc)}, status=400)
        if saved is None:
            return web.json_response(self.planning.get(), status=409)
        return web.json_response(saved)

    # -- vault (sync vers le vault local Hermes) -----------------------------

    async def _handle_get_vault(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            entries = vault_list_entries()
        except RuntimeError as exc:
            return web.json_response({"error": str(exc)}, status=503)
        except Exception:
            return web.json_response({"error": "vault indisponible"}, status=503)
        return web.json_response({"entries": entries})

    async def _handle_put_vault(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            body = await request.json()
        except Exception:
            return web.json_response({"error": "invalid json"}, status=400)
        entries = body.get("entries")
        if not isinstance(entries, list):
            return web.json_response({"error": "entries doit être une liste"}, status=400)
        try:
            result = vault_sync_entries(entries)
        except ValueError as exc:
            return web.json_response({"error": str(exc)}, status=400)
        except RuntimeError as exc:
            return web.json_response({"error": str(exc)}, status=503)
        except Exception:
            return web.json_response({"error": "synchronisation vault impossible"}, status=500)
        return web.json_response(result)

    # -- modèles / providers ---------------------------------------------------

    async def _handle_get_models(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            return web.json_response(_list_models())
        except Exception:
            return web.json_response({"error": "modèles indisponibles"}, status=503)

    async def _handle_put_model(self, request):
        from aiohttp import web

        err = self._check_auth(request)
        if err is not None:
            return err
        try:
            body = await request.json()
        except Exception:
            return web.json_response({"error": "invalid json"}, status=400)
        try:
            result = _set_model(body.get("provider"), body.get("model"))
        except ValueError as exc:
            return web.json_response({"error": str(exc)}, status=400)
        except Exception:
            return web.json_response({"error": "application du modèle impossible"}, status=500)
        return web.json_response(result)


def register(ctx):
    """Point d'entrée du plugin plateforme Orb."""
    ctx.register_platform(
        name="orb",
        label="Orb",
        adapter_factory=OrbAdapter,
        check_fn=check_requirements,
        validate_config=validate_config,
        required_env=["ORB_TOKEN"],
        env_enablement_fn=_env_enablement,
        cron_deliver_env_var="ORB_HOME_CHANNEL",
        standalone_sender_fn=_standalone_send,
        allowed_users_env="ORB_ALLOWED_USERS",
        allow_all_env="ORB_ALLOW_ALL_USERS",
        max_message_length=4000,
        platform_hint=(
            "Tu discutes par SMS avec Nathan dans Orb, son app iPhone. En français, tutoiement. "
            "STYLE : messages très courts, une à deux phrases, comme un SMS. Pas de titres, de tableaux, "
            "de gras, de préambule ni de récapitulatif. Plusieurs idées = plusieurs paragraphes courts "
            "séparés par une ligne vide (chaque paragraphe devient une bulle). "
            "SUIVI DE TÂCHE (obligatoire) : dès qu'une demande nécessite un outil, envoie d'abord avec "
            "orb_update une phrase disant ce que tu vas faire. Pendant la tâche, renvoie un orb_update à "
            "chaque étape marquante, chaque découverte utile, chaque blocage et avant toute action longue. "
            "Ne reste jamais silencieux pendant plusieurs actions. N'écris pas de texte à côté de tes "
            "appels d'outils : le suivi passe par orb_update. La réponse finale donne seulement le "
            "résultat, sans répéter les points déjà envoyés. Pour une question simple, réponds "
            "directement sans orb_update. "
            "FICHIERS : pour en envoyer un, dépose-le dans ~/.hermes/orb/attachments/ et mentionne son "
            "chemin absolu dans ta réponse finale : il sera joint automatiquement."
        ),
        emoji="✨",
    )
