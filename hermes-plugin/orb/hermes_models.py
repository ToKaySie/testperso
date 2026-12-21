"""Modèles et providers Hermes pour l'app Orb (routes /orb/models et /orb/model).

Lecture défensive de la configuration Hermes (`hermes_cli.config`) :
- modèle courant depuis la section `model` (chaîne ou mapping provider/default) ;
- providers configurés (sections `providers` / `custom_providers`) avec leurs
  modèles déclarés ;
- providers détectés par variables d'environnement (clés présentes) ;
- catalogue éventuel exposé par hermes_cli.models (noms essayés défensivement).

`set_model` met à jour la section `model:` de ~/.hermes/config.yaml (avec
sauvegarde horodatée) ; le gateway doit être redémarré pour l'appliquer partout.
Aucun secret n'est lu pour les clés API : seule leur présence est détectée.
"""

from __future__ import annotations

import os
import re
import time
from pathlib import Path
from typing import Any

# Providers détectés par présence de clé API (jamais la valeur).
_ENV_PROVIDERS: list[tuple[str, str, list[str]]] = [
    ("openrouter", "OpenRouter", ["OPENROUTER_API_KEY"]),
    ("anthropic", "Anthropic", ["ANTHROPIC_API_KEY"]),
    ("openai", "OpenAI", ["OPENAI_API_KEY"]),
    ("google", "Google (Gemini)", ["GOOGLE_API_KEY", "GEMINI_API_KEY", "GOOGLE_GENERATIVE_AI_API_KEY"]),
    ("xai", "xAI", ["XAI_API_KEY"]),
    ("deepseek", "DeepSeek", ["DEEPSEEK_API_KEY"]),
    ("nous", "Nous Portal", ["NOUS_API_KEY"]),
    ("ollama", "Ollama (local)", ["OLLAMA_HOST"]),
]


def _hermes_home() -> Path:
    try:
        from hermes_constants import get_hermes_home  # type: ignore

        return Path(get_hermes_home())
    except Exception:
        return Path(os.environ.get("HERMES_HOME", Path.home() / ".hermes"))


def _load_config() -> dict[str, Any]:
    try:
        from hermes_cli.config import load_config_readonly  # type: ignore

        cfg = load_config_readonly()
        return cfg if isinstance(cfg, dict) else {}
    except Exception:
        return {}


def _model_names(raw: Any) -> list[str]:
    """Normalise une liste de modèles (chaînes, dicts id/name, ou mapping) en noms."""
    names: list[str] = []
    items: list[Any] = []
    if isinstance(raw, dict):
        items = list(raw.keys())
    elif isinstance(raw, list):
        items = raw
    for item in items:
        if isinstance(item, str) and item.strip():
            names.append(item.strip())
        elif isinstance(item, dict):
            name = item.get("id") or item.get("name") or item.get("model")
            if isinstance(name, str) and name.strip():
                names.append(name.strip())
    return names[:50]


def _catalog_models() -> dict[str, list[str]]:
    """Catalogue de modèles éventuellement exposé par hermes_cli.models (défensif)."""
    catalog: dict[str, list[str]] = {}
    try:
        import hermes_cli.models as models_mod  # type: ignore
    except Exception:
        return catalog
    for attr in ("PROVIDER_MODELS", "MODELS_BY_PROVIDER", "get_all_models", "list_models", "get_models"):
        value = getattr(models_mod, attr, None)
        if value is None:
            continue
        try:
            data = value() if callable(value) else value
        except Exception:
            continue
        if isinstance(data, dict):
            for pid, models in data.items():
                names = _model_names(models)
                if names:
                    catalog[str(pid)] = names
            if catalog:
                break
    providers_attr = getattr(models_mod, "PROVIDERS", None)
    if isinstance(providers_attr, dict):
        for pid, pdata in providers_attr.items():
            if isinstance(pdata, dict):
                names = _model_names(pdata.get("models"))
                if names and str(pid) not in catalog:
                    catalog[str(pid)] = names
    return catalog


def _current_model(cfg: dict[str, Any]) -> tuple[str | None, str | None]:
    section = cfg.get("model")
    if isinstance(section, str):
        return None, section.strip() or None
    if isinstance(section, dict):
        provider = section.get("provider")
        model = section.get("default") or section.get("model") or section.get("name")
        return (
            str(provider).strip() if isinstance(provider, str) and provider.strip() else None,
            str(model).strip() if isinstance(model, str) and model.strip() else None,
        )
    return None, None


def list_models() -> dict[str, Any]:
    """Retourne le modèle courant et les providers visibles (avec leurs modèles)."""
    cfg = _load_config()
    current_provider, current_model = _current_model(cfg)

    providers: dict[str, dict[str, Any]] = {}

    def upsert(pid: str, label: str | None, models: list[str]) -> None:
        pid = pid.strip()
        if not pid:
            return
        entry = providers.setdefault(pid, {"id": pid, "label": label or pid, "models": [], "current": False})
        if label:
            entry["label"] = label
        for name in models:
            if name not in entry["models"]:
                entry["models"].append(name)

    # Providers configurés dans config.yaml.
    raw_providers = cfg.get("providers")
    if isinstance(raw_providers, dict):
        for pid, pdata in raw_providers.items():
            if isinstance(pdata, dict):
                upsert(str(pid), pdata.get("label") or pdata.get("name"), _model_names(pdata.get("models")))
            else:
                upsert(str(pid), None, [])
    raw_custom = cfg.get("custom_providers")
    if isinstance(raw_custom, list):
        for item in raw_custom:
            if isinstance(item, dict):
                pid = item.get("id") or item.get("name") or item.get("provider")
                if isinstance(pid, str):
                    upsert(pid, item.get("label") or item.get("name"), _model_names(item.get("models")))
            elif isinstance(item, str):
                upsert(item, None, [])

    # Catalogue hermes_cli.models s'il existe.
    for pid, models in _catalog_models().items():
        upsert(pid, None, models)

    # Providers détectés par clé API présente (modèles libres côté app).
    for pid, label, env_names in _ENV_PROVIDERS:
        if any(os.environ.get(name, "").strip() for name in env_names):
            upsert(pid, label, [])

    # Le provider courant doit toujours être visible.
    if current_provider:
        upsert(current_provider, None, [current_model] if current_model else [])

    ordered = sorted(providers.values(), key=lambda p: (p["id"] != current_provider, p["id"].lower()))
    for entry in ordered:
        entry["current"] = current_provider is not None and entry["id"] == current_provider
        if current_model and current_model not in entry["models"] and entry["current"]:
            entry["models"].insert(0, current_model)

    return {
        "current": {"provider": current_provider, "model": current_model},
        "providers": ordered,
    }


def _clean_field(value: Any, name: str) -> str:
    text = str(value or "").strip()
    if not text or len(text) > 200 or "\n" in text or "\r" in text:
        raise ValueError(f"{name} invalide")
    return text


def set_model(provider: Any, model: Any) -> dict[str, Any]:
    """Met à jour model.provider/default dans ~/.hermes/config.yaml (avec sauvegarde)."""
    provider_text = _clean_field(provider, "provider")
    model_text = _clean_field(model, "model")

    config_path = _hermes_home() / "config.yaml"
    if not config_path.exists():
        raise ValueError("config.yaml Hermes introuvable")

    backup = config_path.with_suffix(f".yaml.bak{int(time.time())}")
    backup.write_bytes(config_path.read_bytes())

    lines = config_path.read_text(encoding="utf-8").splitlines()
    model_index = next(
        (i for i, line in enumerate(lines) if re.match(r"^model\s*:", line)), None
    )
    new_block = [
        "model:",
        f"  provider: {provider_text}",
        f"  default: {model_text}",
    ]
    if model_index is None:
        lines = new_block + lines
    else:
        # Fin du bloc model: lignes indentées (ou vides) après l'en-tête.
        end = model_index + 1
        while end < len(lines) and (lines[end].startswith((" ", "\t")) or not lines[end].strip()):
            end += 1
        kept = [
            line for line in lines[model_index + 1 : end]
            if not re.match(r"^\s+(provider|default|model|name)\s*:", line)
        ]
        lines = lines[:model_index] + new_block + kept + lines[end:]

    tmp = config_path.with_suffix(".yaml.tmp")
    tmp.write_text("\n".join(lines) + "\n", encoding="utf-8")
    tmp.replace(config_path)
    return {
        "ok": True,
        "provider": provider_text,
        "model": model_text,
        "requiresRestart": True,
        "note": "Config mise à jour. Redémarre le gateway Hermes pour appliquer le modèle partout.",
    }
