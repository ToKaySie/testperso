"""Mailbox persistée des messages sortants vers l'app Orb.

Partagée entre l'adaptateur (réponses, cron) et l'outil `orb_update`, qui doit
pouvoir écrire sans importer le gateway.
"""

from __future__ import annotations

import json
import os
import re
import time
from pathlib import Path
from typing import Any

try:
    import fcntl
except ImportError:  # pragma: no cover - Windows/dev only
    fcntl = None  # type: ignore[assignment]

_MAX_QUEUED = 500
_LOCK_SUFFIX = ".lock"
_MAX_BUBBLES = 5


def default_mailbox_path() -> Path:
    raw = os.environ.get("ORB_MAILBOX_PATH", "").strip()
    if raw:
        return Path(raw)
    return Path(__file__).resolve().parent / "mailbox.json"


def split_bubbles(text: str, limit: int = _MAX_BUBBLES) -> list[str]:
    """Découpe une réponse en bulles SMS sur les lignes vides, sans couper les blocs de code."""
    bubbles: list[str] = []
    current: list[str] = []
    in_code = False
    for line in text.strip().split("\n"):
        if line.lstrip().startswith("```"):
            in_code = not in_code
        if not line.strip() and not in_code:
            if current:
                bubbles.append("\n".join(current))
                current = []
            continue
        current.append(line)
    if current:
        bubbles.append("\n".join(current))
    # Un titre seul (« Voici : ») reste avec la liste qu'il annonce.
    merged: list[str] = []
    for bubble in bubbles:
        if merged and merged[-1].rstrip().endswith(":") and re.match(r"\s*([-•*]|\d+[.)])\s", bubble):
            merged[-1] = f"{merged[-1]}\n{bubble}"
        else:
            merged.append(bubble)
    if len(merged) > limit:
        merged[limit - 1:] = ["\n\n".join(merged[limit - 1:])]
    return merged


class _FileLock:
    def __init__(self, path: Path):
        self._lock_path = path.with_suffix(path.suffix + _LOCK_SUFFIX)
        self._handle = None

    def __enter__(self):
        if fcntl is not None:
            self._lock_path.parent.mkdir(parents=True, exist_ok=True)
            self._handle = open(self._lock_path, "a+")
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


class MailboxStore:
    """File persistée des messages sortants (réponses agent + livraisons cron)."""

    def __init__(self, path: Path):
        self.path = path

    def _read_unlocked(self) -> dict[str, Any]:
        try:
            data = json.loads(self.path.read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("messages"), list):
                data.setdefault("next_seq", 1)
                return data
        except (OSError, ValueError):
            pass
        return {"next_seq": 1, "messages": []}

    def _write_unlocked(self, data: dict[str, Any]) -> None:
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        tmp.replace(self.path)

    def append(
        self,
        chat_id: str,
        text: str,
        kind: str = "text",
        reply_to: str | None = None,
        attachments: list[dict[str, Any]] | None = None,
    ) -> dict[str, Any]:
        with _FileLock(self.path):
            data = self._read_unlocked()
            seq = int(data.get("next_seq", 1))
            item = {
                "seq": seq,
                "id": seq,
                "chat_id": chat_id,
                "text": text,
                "kind": kind,
                "reply_to": reply_to,
                "created_at": time.time(),
            }
            if attachments:
                item["attachments"] = attachments
            messages = list(data["messages"]) + [item]
            data["messages"] = messages[-_MAX_QUEUED:]
            data["next_seq"] = seq + 1
            self._write_unlocked(data)
            return item

    def fetch(self, chat_id: str, after: int = 0) -> tuple[list[dict[str, Any]], int]:
        with _FileLock(self.path):
            data = self._read_unlocked()
        items = [
            m for m in data["messages"]
            if int(m.get("seq", 0)) > after and str(m.get("chat_id", "")) == chat_id
        ]
        cursor = int(items[-1]["seq"]) if items else after
        return items, cursor

    def ack(self, after: int) -> None:
        with _FileLock(self.path):
            data = self._read_unlocked()
            data["messages"] = [m for m in data["messages"] if int(m.get("seq", 0)) > after]
            self._write_unlocked(data)
