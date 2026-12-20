#!/usr/bin/env python3
"""Injecte la configuration locale (.env) dans l'IPA Orb, juste avant installation.

- Lit le .env du PC (jamais commité, jamais imprimé : seuls les noms de clés
  injectées sont affichés).
- S'assure que l'IPA a bien la structure Payload/Orb.app/
  (repackage si l'app est à la racine).
- Ajoute Payload/Orb.app/orb-config.json avec une version horodatée :
  l'app l'applique au lancement si elle est plus récente que la précédente.
Usage : python inject_orb_config.py <Orb.ipa> <.env> <Orb-configured.ipa>
"""

import json
import sys
import time
import zipfile
from pathlib import Path

MAPPING = {
    "ORB_BASE_URL": "baseURL",
    "ORB_TOKEN": "token",
    "ORB_TRANSPORT": "transport",
    "ORB_THEME": "theme",
    "AGENT_NAME": "agentName",
    "AGENT_DESCRIPTION": "agentDescription",
    "AGENT_SYMBOL": "agentSymbol",
}

PLACEHOLDERS = {"", "CHANGE_ME"}


def parse_env(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or "=" not in stripped:
            continue
        key, value = stripped.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key in MAPPING and value not in PLACEHOLDERS:
            values[MAPPING[key]] = value
    return values


def main() -> int:
    if len(sys.argv) != 4:
        print("usage: inject_orb_config.py <Orb.ipa> <.env> <sortie.ipa>", file=sys.stderr)
        return 2
    source, env_path, dest = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    if not source.exists():
        print(f"IPA introuvable : {source}", file=sys.stderr)
        return 1
    if not env_path.exists():
        print(f".env introuvable : {env_path} (copie .env.example en .env)", file=sys.stderr)
        return 1

    config: dict[str, object] = {"version": int(time.time())}
    config.update(parse_env(env_path))

    dest.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(source) as zin, zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            if item.is_dir():
                continue
            name = item.filename
            if name.startswith("./"):
                name = name[2:]
            if name.endswith("/orb-config.json"):
                continue  # ancienne config injectée éventuelle
            if not name.startswith("Payload/"):
                name = "Payload/" + name
            zout.writestr(name, zin.read(item.filename))
        zout.writestr(
            "Payload/Orb.app/orb-config.json",
            json.dumps(config, ensure_ascii=False, indent=2).encode("utf-8"),
        )

    print(f"config injectee (version {config['version']}, cles: {', '.join(sorted(config.keys()))}) -> {dest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
