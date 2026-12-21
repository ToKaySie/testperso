"""Plugin Hermes « orb » : adaptateur de plateforme + outils planning.

`register(ctx)` est appelé par Hermes au chargement du plugin :
- enregistre la plateforme Orb (gateway, mailbox, cron deliver=orb) ;
- enregistre les outils `orb_planning_*` (toolset `orb_planning`) qui
  permettent à l'agent de lire/modifier le planning synchronisé avec l'app.
"""

from __future__ import annotations

import logging

from .adapter import register as _register_platform
from .tools import register_tools as _register_tools

logger = logging.getLogger(__name__)


def register(ctx):
    _register_platform(ctx)
    try:
        _register_tools(ctx)
    except Exception as exc:  # le transport Orb doit rester disponible même si les outils échouent
        logger.warning("Outils planning Orb non enregistrés : %s", exc)


__all__ = ["register"]
