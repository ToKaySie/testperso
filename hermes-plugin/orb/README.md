# Adaptateur Hermes « orb »

Plateforme Hermes pour l'app iPhone **Orb** : même modèle que Telegram
(gateway natif, session `agent:main:orb:dm:nathan`, commandes et approbations
du gateway), avec en plus la **livraison des cron jobs dans Orb**
(`deliver=orb,telegram`).

## Transport

Le plugin écoute en HTTP **sur le VPS uniquement** (derrière Caddy en HTTPS
public, sur l'IP WireGuard, ou via un tunnel sortant) :

| Route | Rôle |
|---|---|
| `POST /orb/messages` | L'app envoie un message → dispatch vers le gateway Hermes |
| `GET /orb/messages?after=<seq>&wait=20` | Long-poll : réponses de l'agent + résultats de cron mis en file |
| `POST /orb/ack` | L'app accuse réception (nettoie la mailbox) |
| `GET /orb/health` | Contrôle de connexion (auth Bearer requise) |
| `GET /orb/planning` | Planning complet (événements, emploi du temps, tâches) + `revision` |
| `PUT /orb/planning` | Remplace le planning (`baseRevision` pour le contrôle de conflit, `409` sinon) |
| `GET /orb/vault` | Accès gérés par Orb relus depuis le vault Hermes local |
| `PUT /orb/vault` | Réconcilie les accès Orb dans le vault Hermes local |

**Style SMS et suivi (v1.5.0)** : l'agent répond en messages courts (les paragraphes
deviennent des bulles séparées) et tient Nathan au courant pendant une tâche avec
l'outil `orb_update` (toolset `orb_planning`). Le long-poll renvoie aussi `typing`
pour que l'app garde les points tant que l'agent travaille.

Authentification : `Authorization: Bearer <ORB_TOKEN>` sur toutes les routes.

La mailbox (`mailbox.json`, à côté de `adapter.py`, surchargeable via
`ORB_MAILBOX_PATH`) persiste les messages sortants : un cron livré pendant que
l'app est fermée apparaît dans Orb à la prochaine ouverture.

## Installation sur le VPS

1. Copie le dossier dans le profil Hermes (en mise à jour, préserve
   `~/.hermes/plugins/orb/mailbox.json` et ne copie pas les `__pycache__`) :

```bash
rsync -a --exclude '__pycache__' --exclude 'mailbox.json*' orb/ ~/.hermes/plugins/orb/
hermes plugins enable orb
```

`__init__.py` expose `register(ctx)` qui enregistre la plateforme Orb **et** les
outils `orb_planning_*` (toolset `orb_planning`, déclarés dans `provides_tools`).
Après la mise à jour : redémarre le gateway, puis vérifie `hermes tools` /
`hermes plugins list` (le toolset `orb_planning` doit être disponible).

2. Variables dans `~/.hermes/.env` (jeton généré **sur le VPS**, jamais partagé) :

```bash
ORB_TOKEN=<openssl rand -hex 32>
ORB_HOME_CHANNEL=nathan
ORB_ALLOWED_USERS=nathan
ORB_HOST=127.0.0.1
ORB_PORT=8650
```

3. Redémarre le gateway, puis teste depuis le VPS :

```bash
curl -s http://127.0.0.1:8650/orb/health -H "Authorization: Bearer $ORB_TOKEN"
```

4. Expose `/orb/*` via Caddy (HTTPS public) vers `127.0.0.1:8650`, ou lie
   `ORB_HOST` sur l'IP WireGuard du VPS.

## Cron jobs Orb + Telegram

```bash
hermes cron create "0 8 * * *" "Brief du matin : météo, emploi du temps du jour et tâches à venir" --name "Brief du matin" --deliver orb,telegram
```

- `deliver=orb,telegram` : le résultat arrive dans Orb (via la mailbox) **et** sur Telegram.
- Depuis Orb, l'agent : « Tous les matins à 8h, envoie-moi… » — Hermes crée le job
  avec `deliver=origin` (plateforme `orb`), résolu via `ORB_HOME_CHANNEL`.
- Le `standalone_sender_fn` couvre les jobs exécutés hors du processus gateway
  (`hermes cron run`) : le message est écrit directement dans la mailbox.

## Planification synchronisée (planning local + outils agent)

Le plugin expose maintenant un planning local sur le VPS et des outils Hermes :

- Stockage : `~/.hermes/orb/planning.json` (révision, événements, emploi du temps, tâches).
- Routes (Bearer `ORB_TOKEN`) :
  - `GET /orb/planning` → planning complet + `revision` ;
  - `PUT /orb/planning` (body `{baseRevision, events, scheduleBlocks, tasks}`) → incrémente la révision, `409` + état serveur en cas de conflit.
- Outils agent (toolset `orb_planning`, à activer si besoin avec `hermes tools enable orb_planning`) :
  `orb_planning_get`, `orb_planning_add_event`, `orb_planning_update_event`,
  `orb_planning_delete_event`, `orb_planning_add_schedule_block`,
  `orb_planning_update_schedule_block`, `orb_planning_delete_schedule_block`,
  `orb_planning_set_week_schedule`, `orb_planning_add_task`,
  `orb_planning_update_task`, `orb_planning_delete_task`.
- Orb récupère le planning au lancement, au retour au premier plan et toutes les 15 s,
  et pousse ses créations/modifications/suppressions (conflit de révision géré : la
  version Hermes fait foi et est réappliquée dans l'app).
- Fichier créé automatiquement au premier accès avec un planning d'exemple.
- Chemin surchargeable via `ORB_PLANNING_PATH`.

## Vault synchronisé avec le vault Hermes local

Orb est l'éditeur du Vault ; le plugin pousse les accès (login/mot de passe) dans le vault local
chiffré de Hermes (`~/.hermes/vault`, `agent/vault_store.py`) via :

- `PUT /orb/vault` (body `{entries:[{id,service,username,password,symbol,category,site}]}`) :
  réconcilie uniquement les entrées créées par Orb (mapping `~/.hermes/orb/vault_map.json`),
  sans jamais toucher aux autres entrées du vault Hermes ;
- `GET /orb/vault` : relit les entrées gérées par Orb depuis le vault Hermes.

Un champ « site web » optionnel dans Orb permet à Hermes de remplir le login sur le bon site
(sans site, un origin `https://<service>.orb.local` est généré). Mapping surchargeable via
`ORB_VAULT_MAP_PATH`. Aucun secret n'est écrit dans le mapping ni journalisé.

**Adoption sans doublon (v1.2.0)** : si une entrée poussée par Orb correspond à une
entrée login Hermes existante non mappée (label ≈ service, identifiant identique, et
origin si un site est fourni), le pont adopte son handle existant au lieu de créer un
doublon ; en cas d'ambiguïté, la sync est refusée. L'opérateur du VPS peut aussi adopter
explicitement un handle via `vault_bridge.adopt_existing(handle)` (hors HTTP) : l'entrée
apparaît alors dans Orb via `GET /orb/vault`, sans aucun doublon dans le vault Hermes.

## Notes

- L'app iOS ne reçoit les cron results que lorsqu'elle est ouverte/en polling
  (pas de push APNs en v1 avec compte gratuit) — la mailbox garantit qu'aucun
  résultat n'est perdu entre-temps.
- L'ancien client API server d'Orb reste disponible en secours (bascule dans
  le profil : transport « API Hermes »).
