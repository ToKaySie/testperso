"""Pont entre le Vault d'Orb et le vault local chiffré de Hermes.

Orb est l'éditeur : l'app pousse la liste complète de ses accès via
PUT /orb/vault. Ce module réconcilie uniquement les entrées créées par Orb
(mapping orbId -> handle Hermes dans ~/.hermes/orb/vault_map.json) dans le
vault officiel Hermes (agent/vault_store.py, chiffré au repos). Les autres
entrées du vault Hermes ne sont jamais touchées.

Aucun secret n'est écrit dans le mapping ni journalisé.
"""

from __future__ import annotations

import json
import os
import re
import time
import uuid
from pathlib import Path
from typing import Any

try:
    import fcntl
except ImportError:  # pragma: no cover
    fcntl = None  # type: ignore[assignment]


def _hermes_home() -> Path:
    try:
        from hermes_constants import get_hermes_home  # type: ignore
        return Path(get_hermes_home())
    except Exception:
        return Path(os.environ.get("HERMES_HOME", Path.home() / ".hermes"))


def _default_map_path() -> Path:
    raw = os.environ.get("ORB_VAULT_MAP_PATH", "").strip()
    if raw:
        return Path(raw)
    return _hermes_home() / "orb" / "vault_map.json"


class _FileLock:
    def __init__(self, path: Path):
        self._path = path.with_suffix(path.suffix + ".lock")
        self._handle = None

    def __enter__(self):
        if fcntl is not None:
            self._path.parent.mkdir(parents=True, exist_ok=True)
            self._handle = open(self._path, "a+")
            fcntl.flock(self._handle.fileno(), fcntl.LOCK_EX)
        return self

    def __exit__(self, *exc):
        if self._handle is not None:
            try:
                fcntl.flock(self._handle.fileno(), fcntl.LOCK_UN)
            finally:
                self._handle.close()
                self._handle = None
        return False


def _load_map() -> dict[str, dict[str, Any]]:
    path = _default_map_path()
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(data, dict):
            return data
    except (OSError, ValueError):
        pass
    return {}


def _save_map(mapping: dict[str, dict[str, Any]]) -> None:
    path = _default_map_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(mapping, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp.replace(path)


def _get_vault():
    try:
        from agent.vault_store import get_vault_store  # type: ignore
    except Exception as exc:  # pragma: no cover
        raise RuntimeError(f"vault Hermes indisponible: {exc}") from exc
    return get_vault_store()


def _slug(text: str, fallback: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", text.lower().encode("ascii", "ignore").decode("ascii")).strip("-")
    return slug or fallback


def _origin_for(entry: dict[str, Any]) -> str:
    site = str(entry.get("site") or "").strip()
    service = str(entry.get("service") or "").strip()
    if site:
        if "://" not in site:
            site = "https://" + site
        try:
            from agent.vault_store import normalize_origin  # type: ignore
            return normalize_origin(site)
        except Exception:
            pass
    entry_id = _slug(str(entry.get("id") or uuid.uuid4().hex), "acces")
    host = _slug(service, entry_id[:12])
    return f"https://{host}.orb.local"


def _identifier_type(username: str) -> str:
    u = username.strip()
    if "@" in u:
        return "email"
    if re.fullmatch(r"\+?[0-9 .()-]{6,}", u):
        return "phone"
    return "username"


def _clean_entry(raw: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(raw, dict):
        raise ValueError("entrée invalide")
    service = str(raw.get("service") or "").strip()
    username = str(raw.get("username") or "").strip()
    password = str(raw.get("password") or "")
    if not service or not username or not password:
        raise ValueError("chaque accès Orb doit avoir service, identifiant et mot de passe")
    entry_id = str(raw.get("id") or uuid.uuid4()).strip()
    return {
        "id": entry_id,
        "service": service,
        "username": username,
        "password": password,
        "symbol": str(raw.get("symbol") or "key.fill"),
        "category": str(raw.get("category") or "Général"),
        "site": str(raw.get("site") or "").strip(),
    }


def sync_entries(entries: list[dict[str, Any]]) -> dict[str, Any]:
    """Réconcilie les entrées Orb dans le vault local Hermes (kind=login)."""
    cleaned = [_clean_entry(e) for e in (entries or [])]

    # Import différé : permet au plugin de se charger même hors Hermes.
    try:
        from agent.vault_store import VaultError  # type: ignore
    except Exception:
        VaultError = Exception  # type: ignore

    store = _get_vault()
    with _FileLock(_default_map_path()):
        mapping = _load_map()
        snapshot = store.snapshot()
        kept_ids: set[str] = set()

        for entry in cleaned:
            orb_id = entry["id"]
            kept_ids.add(orb_id)
            secret = {
                "identifier_type": _identifier_type(entry["username"]),
                "identifier": entry["username"],
                "password": entry["password"],
            }
            origin = _origin_for(entry)
            current = mapping.get(orb_id)
            handle = current.get("handle") if isinstance(current, dict) else None
            if handle and handle in snapshot:
                try:
                    meta = store.update_item(
                        handle,
                        label=entry["service"],
                        origin=origin,
                        secret=secret,
                    )
                except VaultError as exc:
                    raise ValueError(f"vault Hermes a refusé {entry['service']}: {exc}") from exc
            else:
                try:
                    meta = store.add_item(
                        kind="login",
                        label=entry["service"],
                        secret=secret,
                        origin=origin,
                    )
                except VaultError as exc:
                    raise ValueError(f"vault Hermes a refusé {entry['service']}: {exc}") from exc
            mapping[orb_id] = {
                "handle": meta.id,
                "symbol": entry["symbol"],
                "category": entry["category"],
                "site": entry["site"],
            }

        # Supprime côté Hermes les entrées qui étaient gérées par Orb et ne le sont plus.
        for orb_id in list(mapping.keys()):
            if orb_id in kept_ids:
                continue
            handle = mapping[orb_id].get("handle")
            if handle and handle in snapshot:
                try:
                    store.remove_item(handle)
                except Exception:
                    pass
            del mapping[orb_id]

        _save_map(mapping)
        return {"ok": True, "count": len(cleaned)}


def list_entries() -> list[dict[str, Any]]:
    """Relit les entrées gérées par Orb depuis le vault local Hermes."""
    store = _get_vault()
    with _FileLock(_default_map_path()):
        mapping = _load_map()
    snapshot = store.snapshot()
    entries: list[dict[str, Any]] = []
    for orb_id, info in mapping.items():
        handle = info.get("handle")
        if not handle or handle not in snapshot:
            continue
        meta, secret = snapshot[handle]
        entries.append({
            "id": orb_id,
            "service": meta.label,
            "username": meta.identifier or "",
            "password": str(secret.get("password") or ""),
            "symbol": info.get("symbol") or "key.fill",
            "category": info.get("category") or "Général",
            "site": info.get("site") or "",
        })
    return entries
