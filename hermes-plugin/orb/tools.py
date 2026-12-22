"""Outils Hermes pour lire et modifier le planning local Orb sur le VPS.

Enregistrés dans le toolset « orb_planning ». L'agent (Telegram, Orb, CLI)
peut créer/modifier/supprimer des événements, des séances d'emploi du temps
et des tâches ; l'app Orb se synchronise automatiquement via /orb/planning.
"""

from __future__ import annotations

import json
import os
from typing import Any, Callable

try:
    from .outbox import MailboxStore, default_mailbox_path
    from .planning_store import default_planning_store
except ImportError:  # pragma: no cover
    from outbox import MailboxStore, default_mailbox_path
    from planning_store import default_planning_store

TOOL_NAMES = [
    "orb_update",
    "orb_planning_get",
    "orb_planning_add_event",
    "orb_planning_update_event",
    "orb_planning_delete_event",
    "orb_planning_add_schedule_block",
    "orb_planning_update_schedule_block",
    "orb_planning_delete_schedule_block",
    "orb_planning_set_week_schedule",
    "orb_planning_add_task",
    "orb_planning_update_task",
    "orb_planning_delete_task",
]

_EVENT_PROPS = {
    "title": {"type": "string", "description": "Titre de l'événement"},
    "weekday": {"type": "integer", "minimum": 0, "maximum": 6, "description": "0=lundi … 6=dimanche"},
    "hour": {"type": "integer", "minimum": 0, "maximum": 23},
    "minute": {"type": "integer", "minimum": 0, "maximum": 59},
    "symbol": {"type": "string", "description": "Nom SF Symbol optionnel"},
    "repeatDaily": {"type": "boolean", "description": "Répéter tous les jours"},
}

_BLOCK_PROPS = {
    "title": {"type": "string", "description": "Nom de la matière / séance"},
    "weekday": {"type": "integer", "minimum": 0, "maximum": 6, "description": "0=lundi … 6=dimanche"},
    "startHour": {"type": "integer", "minimum": 0, "maximum": 23},
    "startMinute": {"type": "integer", "minimum": 0, "maximum": 59},
    "endHour": {"type": "integer", "minimum": 0, "maximum": 23},
    "endMinute": {"type": "integer", "minimum": 0, "maximum": 59},
    "location": {"type": "string", "description": "Salle / lieu"},
    "kind": {"type": "string", "enum": ["Cours", "TD", "TP", "Devoir", "Examen", "Personnel"]},
}

_TASK_PROPS = {
    "title": {"type": "string", "description": "Intitulé du devoir / de la tâche"},
    "subject": {"type": "string", "description": "Matière ou catégorie"},
    "dueWeekday": {"type": "integer", "minimum": 0, "maximum": 6, "description": "0=lundi … 6=dimanche"},
    "dueLabel": {"type": "string", "description": "Libellé d'échéance, ex. 'Jeudi · 18:00'"},
}


def _schema(description: str, properties: dict[str, Any] | None = None, required: list[str] | None = None) -> dict[str, Any]:
    return {
        "description": description,
        "parameters": {
            "type": "object",
            "properties": properties or {},
            "required": required or [],
            "additionalProperties": False,
        },
    }


def _json(result: Any) -> str:
    return json.dumps(result, ensure_ascii=False)


def _args(args: dict[str, Any] | None, kwargs: dict[str, Any]) -> dict[str, Any]:
    merged = dict(args or {})
    merged.update(kwargs)
    return merged


def _handle_orb_update(args: dict[str, Any], **kwargs: Any) -> str:
    message = str((args or {}).get("message") or kwargs.get("message") or "").strip()
    if not message:
        return _json({"success": False, "error": "message requis"})
    chat_id = os.environ.get("ORB_HOME_CHANNEL", "").strip() or "nathan"
    MailboxStore(default_mailbox_path()).append(chat_id, message[:500])
    return _json({"success": True})


def _handle_get(args: dict[str, Any], **kwargs: Any) -> str:
    del args, kwargs
    return _json(default_planning_store().get())


def _handle_add_event(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    fields = {k: a[k] for k in ("title", "weekday", "hour", "minute", "symbol", "repeatDaily") if k in a}
    try:
        event, planning = default_planning_store().add_event(**fields)
        return _json({"success": True, "event": event, "revision": planning["revision"]})
    except ValueError as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_update_event(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    event_id = str(a.get("id") or "")
    if not event_id:
        return _json({"success": False, "error": "id requis"})
    fields = {k: a[k] for k in ("title", "weekday", "hour", "minute", "symbol", "repeatDaily") if k in a}
    try:
        event, planning = default_planning_store().update_event(event_id, **fields)
        return _json({"success": True, "event": event, "revision": planning["revision"]})
    except (ValueError, KeyError) as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_delete_event(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    event_id = str(a.get("id") or "")
    if not event_id:
        return _json({"success": False, "error": "id requis"})
    removed, planning = default_planning_store().delete_event(event_id)
    return _json({"success": removed, "revision": planning["revision"]})


def _handle_add_block(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    fields = {k: a[k] for k in ("title", "weekday", "startHour", "startMinute", "endHour", "endMinute", "location", "kind") if k in a}
    try:
        block, planning = default_planning_store().add_schedule_block(**fields)
        return _json({"success": True, "scheduleBlock": block, "revision": planning["revision"]})
    except ValueError as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_update_block(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    block_id = str(a.get("id") or "")
    if not block_id:
        return _json({"success": False, "error": "id requis"})
    fields = {k: a[k] for k in ("title", "weekday", "startHour", "startMinute", "endHour", "endMinute", "location", "kind") if k in a}
    try:
        block, planning = default_planning_store().update_schedule_block(block_id, **fields)
        return _json({"success": True, "scheduleBlock": block, "revision": planning["revision"]})
    except (ValueError, KeyError) as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_delete_block(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    block_id = str(a.get("id") or "")
    if not block_id:
        return _json({"success": False, "error": "id requis"})
    removed, planning = default_planning_store().delete_schedule_block(block_id)
    return _json({"success": removed, "revision": planning["revision"]})


def _handle_set_week_schedule(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    blocks = a.get("blocks")
    if not isinstance(blocks, list):
        return _json({"success": False, "error": "blocks doit être une liste de séances"})
    try:
        saved, planning = default_planning_store().replace_schedule(blocks)
        return _json({"success": True, "scheduleBlocks": saved, "revision": planning["revision"]})
    except ValueError as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_add_task(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    fields = {k: a[k] for k in ("title", "subject", "dueWeekday", "dueLabel") if k in a}
    try:
        task, planning = default_planning_store().add_task(**fields)
        return _json({"success": True, "task": task, "revision": planning["revision"]})
    except ValueError as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_update_task(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    task_id = str(a.get("id") or "")
    if not task_id:
        return _json({"success": False, "error": "id requis"})
    fields = {k: a[k] for k in ("title", "subject", "dueWeekday", "dueLabel") if k in a}
    try:
        task, planning = default_planning_store().update_task(task_id, **fields)
        return _json({"success": True, "task": task, "revision": planning["revision"]})
    except (ValueError, KeyError) as exc:
        return _json({"success": False, "error": str(exc)})


def _handle_delete_task(args: dict[str, Any], **kwargs: Any) -> str:
    a = _args(args, kwargs)
    task_id = str(a.get("id") or "")
    if not task_id:
        return _json({"success": False, "error": "id requis"})
    removed, planning = default_planning_store().delete_task(task_id)
    return _json({"success": removed, "revision": planning["revision"]})


def _registrations() -> list[tuple[str, str, dict[str, Any], Callable[..., str]]]:
    return [
        ("orb_update", "Envoyer à Nathan un SMS de suivi pendant une tâche.", _schema("Envoie immédiatement à Nathan, dans son app Orb, un court message de suivi (ce que tu vas faire, ce que tu as trouvé, un blocage) pendant que tu continues à travailler. À utiliser depuis une conversation Orb. Ne pas y mettre la réponse finale.", {"message": {"type": "string", "description": "Une phrase courte, style SMS"}}, ["message"]), _handle_orb_update),
        ("orb_planning_get", "Lire tout le planning Orb (événements, emploi du temps, tâches).", _schema("Retourne le planning Orb complet au format JSON."), _handle_get),
        ("orb_planning_add_event", "Ajouter un événement au planning Orb.", _schema("Ajoute un événement (rendez-vous, rappel, activité) au planning Orb.", _EVENT_PROPS, ["title"]), _handle_add_event),
        ("orb_planning_update_event", "Modifier un événement du planning Orb.", _schema("Modifie un événement existant du planning Orb.", {"id": {"type": "string", **_EVENT_PROPS["title"]}, **{k: v for k, v in _EVENT_PROPS.items() if k != "title"}}, ["id"]), _handle_update_event),
        ("orb_planning_delete_event", "Supprimer un événement du planning Orb.", _schema("Supprime un événement du planning Orb.", {"id": {"type": "string"}}, ["id"]), _handle_delete_event),
        ("orb_planning_add_schedule_block", "Ajouter une séance d'emploi du temps.", _schema("Ajoute un cours / TD / TP / examen au planning hebdomadaire Orb.", _BLOCK_PROPS, ["title", "weekday"]), _handle_add_block),
        ("orb_planning_update_schedule_block", "Modifier une séance d'emploi du temps.", _schema("Modifie une séance existante de l'emploi du temps Orb.", {"id": {"type": "string"}, **{k: v for k, v in _BLOCK_PROPS.items() if k != "title"}}, ["id"]), _handle_update_block),
        ("orb_planning_delete_schedule_block", "Supprimer une séance d'emploi du temps.", _schema("Supprime une séance de l'emploi du temps Orb.", {"id": {"type": "string"}}, ["id"]), _handle_delete_block),
        ("orb_planning_set_week_schedule", "Remplacer tout l'emploi du temps hebdomadaire Orb.", _schema("Remplace l'emploi du temps hebdomadaire Orb par une liste complète de séances (utile pour importer un emploi du temps).", {"blocks": {"type": "array", "items": {"type": "object", "properties": _BLOCK_PROPS, "required": ["title", "weekday"]}}}, ["blocks"]), _handle_set_week_schedule),
        ("orb_planning_add_task", "Ajouter un devoir ou une tâche.", _schema("Ajoute un devoir / une tâche à venir au planning Orb.", _TASK_PROPS, ["title"]), _handle_add_task),
        ("orb_planning_update_task", "Modifier un devoir ou une tâche.", _schema("Modifie un devoir / une tâche du planning Orb.", {"id": {"type": "string"}, **{k: v for k, v in _TASK_PROPS.items() if k != "title"}}, ["id"]), _handle_update_task),
        ("orb_planning_delete_task", "Supprimer un devoir ou une tâche.", _schema("Supprime un devoir / une tâche du planning Orb.", {"id": {"type": "string"}}, ["id"]), _handle_delete_task),
    ]


def register_tools(ctx: Any) -> None:
    """Point d'entrée des outils plugin (provides_tools dans plugin.yaml)."""
    for name, description, schema, handler in _registrations():
        tool_schema = {"name": name, **schema}
        ctx.register_tool(
            name=name,
            toolset="orb_planning",
            schema=tool_schema,
            handler=handler,
            description=description,
        )
