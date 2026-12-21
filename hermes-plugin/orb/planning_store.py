"""Stockage local du planning Orb sur le VPS (JSON atomique + verrou).

Schéma partagé avec l'app iOS :
{
  "revision": int,
  "updatedAt": float,
  "events": [{id,title,weekday,hour,minute,symbol,repeatDaily}],
  "scheduleBlocks": [{id,title,weekday,startHour,startMinute,endHour,endMinute,location,kind}],
  "tasks": [{id,title,subject,dueWeekday,dueLabel}]
}
"""

from __future__ import annotations

import json
import os
import time
import uuid
from pathlib import Path
from typing import Any

try:
    import fcntl
except ImportError:  # pragma: no cover
    fcntl = None  # type: ignore[assignment]

VALID_KINDS = ["Cours", "TD", "TP", "Devoir", "Examen", "Personnel"]
DEFAULT_SYMBOLS = ["calendar", "sun.max.fill", "brain.head.profile", "laptopcomputer", "cross.case.fill", "figure.run", "cart.fill", "phone.fill", "fork.knife", "house.fill", "cup.and.saucer.fill", "book.closed.fill"]


def _hermes_home() -> Path:
    try:
        from hermes_constants import get_hermes_home  # type: ignore
        return Path(get_hermes_home())
    except Exception:
        return Path(os.environ.get("HERMES_HOME", Path.home() / ".hermes"))


def _default_path() -> Path:
    raw = os.environ.get("ORB_PLANNING_PATH", "").strip()
    if raw:
        return Path(raw)
    return _hermes_home() / "orb" / "planning.json"


def _default_data() -> dict[str, Any]:
    return {
        "revision": 0,
        "updatedAt": time.time(),
        "events": [
            {"id": str(uuid.uuid4()), "title": "Réveil", "weekday": 0, "hour": 7, "minute": 30, "symbol": "sun.max.fill", "repeatDaily": True},
            {"id": str(uuid.uuid4()), "title": "Méditation", "weekday": 0, "hour": 9, "minute": 0, "symbol": "brain.head.profile", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Point projet", "weekday": 0, "hour": 14, "minute": 0, "symbol": "laptopcomputer", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Dentiste", "weekday": 1, "hour": 14, "minute": 30, "symbol": "cross.case.fill", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Sport", "weekday": 2, "hour": 8, "minute": 0, "symbol": "figure.run", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Courses", "weekday": 2, "hour": 18, "minute": 30, "symbol": "cart.fill", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Appel projet", "weekday": 3, "hour": 10, "minute": 0, "symbol": "phone.fill", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Déjeuner équipe", "weekday": 4, "hour": 12, "minute": 30, "symbol": "fork.knife", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Ménage", "weekday": 5, "hour": 10, "minute": 0, "symbol": "house.fill", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Brunch", "weekday": 6, "hour": 11, "minute": 0, "symbol": "cup.and.saucer.fill", "repeatDaily": False},
            {"id": str(uuid.uuid4()), "title": "Journal du soir", "weekday": 0, "hour": 21, "minute": 30, "symbol": "book.closed.fill", "repeatDaily": True},
        ],
        "scheduleBlocks": [
            {"id": str(uuid.uuid4()), "title": "Algorithmique", "weekday": 0, "startHour": 8, "startMinute": 0, "endHour": 10, "endMinute": 0, "location": "Amphi A", "kind": "Cours"},
            {"id": str(uuid.uuid4()), "title": "Mathématiques", "weekday": 0, "startHour": 10, "startMinute": 15, "endHour": 12, "endMinute": 15, "location": "Salle 204", "kind": "TD"},
            {"id": str(uuid.uuid4()), "title": "Atelier projet", "weekday": 1, "startHour": 14, "startMinute": 0, "endHour": 17, "endMinute": 0, "location": "Labo 3", "kind": "TP"},
            {"id": str(uuid.uuid4()), "title": "Bases de données", "weekday": 2, "startHour": 9, "startMinute": 0, "endHour": 11, "endMinute": 0, "location": "Salle B12", "kind": "Cours"},
            {"id": str(uuid.uuid4()), "title": "Anglais", "weekday": 3, "startHour": 13, "startMinute": 30, "endHour": 15, "endMinute": 30, "location": "Salle 108", "kind": "TD"},
            {"id": str(uuid.uuid4()), "title": "Physique", "weekday": 4, "startHour": 10, "startMinute": 0, "endHour": 12, "endMinute": 0, "location": "Amphi C", "kind": "Cours"},
            {"id": str(uuid.uuid4()), "title": "Travail personnel", "weekday": 6, "startHour": 9, "startMinute": 0, "endHour": 10, "endMinute": 30, "location": "Bibliothèque", "kind": "Personnel"},
            {"id": str(uuid.uuid4()), "title": "Révisions", "weekday": 6, "startHour": 10, "startMinute": 30, "endHour": 12, "endMinute": 0, "location": "Bibliothèque", "kind": "Personnel"},
            {"id": str(uuid.uuid4()), "title": "Projet personnel", "weekday": 6, "startHour": 14, "startMinute": 0, "endHour": 16, "endMinute": 0, "location": "Maison", "kind": "Personnel"},
            {"id": str(uuid.uuid4()), "title": "Sport", "weekday": 6, "startHour": 17, "startMinute": 0, "endHour": 18, "endMinute": 0, "location": "Gymnase", "kind": "Personnel"},
        ],
        "tasks": [
            {"id": str(uuid.uuid4()), "title": "Exercices chapitre 4", "subject": "Mathématiques", "dueWeekday": 3, "dueLabel": "Jeudi · 18:00"},
            {"id": str(uuid.uuid4()), "title": "Rapport de TP", "subject": "Algorithmique", "dueWeekday": 4, "dueLabel": "Vendredi · 18:00"},
            {"id": str(uuid.uuid4()), "title": "Lecture guidée", "subject": "Anglais", "dueWeekday": 0, "dueLabel": "Lundi · 09:00"},
            {"id": str(uuid.uuid4()), "title": "Révisions du contrôle", "subject": "Physique", "dueWeekday": 1, "dueLabel": "Mardi · 20:00"},
        ],
    }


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


def _to_int(value: Any, name: str, lo: int, hi: int) -> int:
    try:
        v = int(value)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"{name} doit être un entier") from exc
    if not lo <= v <= hi:
        raise ValueError(f"{name} doit être entre {lo} et {hi}")
    return v


def _validate_event(raw: dict[str, Any]) -> dict[str, Any]:
    title = str(raw.get("title") or "").strip()
    if not title:
        raise ValueError("title requis pour un événement")
    return {
        "id": str(raw.get("id") or uuid.uuid4()),
        "title": title,
        "weekday": _to_int(raw.get("weekday", 0), "weekday", 0, 6),
        "hour": _to_int(raw.get("hour", 9), "hour", 0, 23),
        "minute": _to_int(raw.get("minute", 0), "minute", 0, 59),
        "symbol": str(raw.get("symbol") or "calendar"),
        "repeatDaily": bool(raw.get("repeatDaily", False)),
    }


def _validate_block(raw: dict[str, Any]) -> dict[str, Any]:
    title = str(raw.get("title") or "").strip()
    if not title:
        raise ValueError("title requis pour une séance")
    kind = str(raw.get("kind") or "Cours")
    if kind not in VALID_KINDS:
        raise ValueError(f"kind doit être parmi {VALID_KINDS}")
    return {
        "id": str(raw.get("id") or uuid.uuid4()),
        "title": title,
        "weekday": _to_int(raw.get("weekday", 0), "weekday", 0, 6),
        "startHour": _to_int(raw.get("startHour", 8), "startHour", 0, 23),
        "startMinute": _to_int(raw.get("startMinute", 0), "startMinute", 0, 59),
        "endHour": _to_int(raw.get("endHour", 10), "endHour", 0, 23),
        "endMinute": _to_int(raw.get("endMinute", 0), "endMinute", 0, 59),
        "location": str(raw.get("location") or "À définir"),
        "kind": kind,
    }


def _validate_task(raw: dict[str, Any]) -> dict[str, Any]:
    title = str(raw.get("title") or "").strip()
    if not title:
        raise ValueError("title requis pour une tâche")
    return {
        "id": str(raw.get("id") or uuid.uuid4()),
        "title": title,
        "subject": str(raw.get("subject") or "Général"),
        "dueWeekday": _to_int(raw.get("dueWeekday", 0), "dueWeekday", 0, 6),
        "dueLabel": str(raw.get("dueLabel") or "À venir"),
    }


def _validate_payload(payload: dict[str, Any]) -> dict[str, Any]:
    events = [_validate_event(e) for e in (payload.get("events") or [])]
    blocks = [_validate_block(b) for b in (payload.get("scheduleBlocks") or [])]
    tasks = [_validate_task(t) for t in (payload.get("tasks") or [])]
    return {"events": events, "scheduleBlocks": blocks, "tasks": tasks}


class PlanningStore:
    def __init__(self, path: Path | None = None):
        self.path = path or _default_path()

    def _read_unlocked(self) -> dict[str, Any]:
        if not self.path.exists():
            data = _default_data()
            self._write_unlocked(data)
            return data
        try:
            data = json.loads(self.path.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                data.setdefault("revision", 0)
                data.setdefault("updatedAt", time.time())
                data.setdefault("events", [])
                data.setdefault("scheduleBlocks", [])
                data.setdefault("tasks", [])
                return data
        except (OSError, ValueError):
            pass
        data = _default_data()
        self._write_unlocked(data)
        return data

    def _write_unlocked(self, data: dict[str, Any]) -> None:
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
        tmp.replace(self.path)

    def get(self) -> dict[str, Any]:
        with _FileLock(self.path):
            return self._read_unlocked()

    def replace(self, payload: dict[str, Any], base_revision: int | None) -> dict[str, Any] | None:
        validated = _validate_payload(payload)
        with _FileLock(self.path):
            current = self._read_unlocked()
            if base_revision is not None and int(base_revision) != int(current.get("revision", 0)):
                return None
            current.update(validated)
            current["revision"] = int(current.get("revision", 0)) + 1
            current["updatedAt"] = time.time()
            self._write_unlocked(current)
            return current

    def _mutate(self, fn):
        with _FileLock(self.path):
            current = self._read_unlocked()
            result = fn(current)
            current["revision"] = int(current.get("revision", 0)) + 1
            current["updatedAt"] = time.time()
            self._write_unlocked(current)
            return result, current

    # -- événements --------------------------------------------------------
    def add_event(self, **kwargs) -> tuple[dict[str, Any], dict[str, Any]]:
        def fn(data):
            event = _validate_event(kwargs)
            data["events"].append(event)
            return event
        return self._mutate(fn)

    def update_event(self, event_id: str, **changes) -> tuple[dict[str, Any], dict[str, Any]]:
        def fn(data):
            for i, e in enumerate(data["events"]):
                if e.get("id") == event_id:
                    merged = {**e, **{k: v for k, v in changes.items() if v is not None}}
                    merged["id"] = event_id
                    data["events"][i] = _validate_event(merged)
                    return data["events"][i]
            raise KeyError(f"événement introuvable: {event_id}")
        return self._mutate(fn)

    def delete_event(self, event_id: str) -> tuple[bool, dict[str, Any]]:
        def fn(data):
            before = len(data["events"])
            data["events"] = [e for e in data["events"] if e.get("id") != event_id]
            return len(data["events"]) < before
        return self._mutate(fn)

    # -- emploi du temps ---------------------------------------------------
    def add_schedule_block(self, **kwargs) -> tuple[dict[str, Any], dict[str, Any]]:
        def fn(data):
            block = _validate_block(kwargs)
            data["scheduleBlocks"].append(block)
            return block
        return self._mutate(fn)

    def update_schedule_block(self, block_id: str, **changes) -> tuple[dict[str, Any], dict[str, Any]]:
        def fn(data):
            for i, b in enumerate(data["scheduleBlocks"]):
                if b.get("id") == block_id:
                    merged = {**b, **{k: v for k, v in changes.items() if v is not None}}
                    merged["id"] = block_id
                    data["scheduleBlocks"][i] = _validate_block(merged)
                    return data["scheduleBlocks"][i]
            raise KeyError(f"séance introuvable: {block_id}")
        return self._mutate(fn)

    def delete_schedule_block(self, block_id: str) -> tuple[bool, dict[str, Any]]:
        def fn(data):
            before = len(data["scheduleBlocks"])
            data["scheduleBlocks"] = [b for b in data["scheduleBlocks"] if b.get("id") != block_id]
            return len(data["scheduleBlocks"]) < before
        return self._mutate(fn)

    def replace_schedule(self, blocks: list[dict[str, Any]]) -> tuple[list[dict[str, Any]], dict[str, Any]]:
        validated = [_validate_block(b) for b in blocks]
        def fn(data):
            data["scheduleBlocks"] = validated
            return validated
        return self._mutate(fn)

    # -- tâches / devoirs --------------------------------------------------
    def add_task(self, **kwargs) -> tuple[dict[str, Any], dict[str, Any]]:
        def fn(data):
            task = _validate_task(kwargs)
            data["tasks"].append(task)
            return task
        return self._mutate(fn)

    def update_task(self, task_id: str, **changes) -> tuple[dict[str, Any], dict[str, Any]]:
        def fn(data):
            for i, t in enumerate(data["tasks"]):
                if t.get("id") == task_id:
                    merged = {**t, **{k: v for k, v in changes.items() if v is not None}}
                    merged["id"] = task_id
                    data["tasks"][i] = _validate_task(merged)
                    return data["tasks"][i]
            raise KeyError(f"tâche introuvable: {task_id}")
        return self._mutate(fn)

    def delete_task(self, task_id: str) -> tuple[bool, dict[str, Any]]:
        def fn(data):
            before = len(data["tasks"])
            data["tasks"] = [t for t in data["tasks"] if t.get("id") != task_id]
            return len(data["tasks"]) < before
        return self._mutate(fn)


def default_planning_store() -> PlanningStore:
    return PlanningStore()
