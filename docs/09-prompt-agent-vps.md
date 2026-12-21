# Prompt prêt à envoyer à l'agent gestionnaire du VPS — plugin Orb v1.1.0

Mets à jour le plugin Hermes « orb » sur le VPS pour déployer la v1.1.0 (planning
synchronisé + outils agent + pont Vault Orb → vault local Hermes), puis teste.

## Contraintes de sécurité absolues

- N'affiche, ne colle et ne loggue **jamais** `ORB_TOKEN`, les mots de passe du
  vault, `vault.key`, ni les variables secrètes de `~/.hermes/.env`. Ne les écris
  pas dans ta réponse finale.
- Ne touche **jamais** aux autres entrées du vault Hermes : seules les entrées
  gérées par Orb (mapping `~/.hermes/orb/vault_map.json`) peuvent être créées,
  modifiées ou supprimées.
- Ne supprime pas `mailbox.json` (messages Orb en attente), `planning.json`
  existant, ni le reste de `~/.hermes`. Sauvegarde le plugin actuel avant toute
  modification.
- Ne change pas nginx, les certificats ni le port 8650 sauf si un test montre que
  `/orb/planning` ou `/orb/vault` ne passent pas (le reverse-proxy `/orb/` existant
  doit déjà les couvrir).
- Ne redémarre le gateway qu'après avoir copié tous les fichiers.

## Contexte

- Dépôt public : `https://github.com/ToKaySie/testperso` branche `orb`, dossier
  `hermes-plugin/orb/` (commit `52eba6b` ou plus récent).
- VPS : Hermes tourne sous l'utilisateur `ubuntu`, home Hermes `/home/ubuntu/.hermes`,
  plugin déjà installé dans `/home/ubuntu/.hermes/plugins/orb/`.
- L'app iPhone Orb (mise à jour côté téléphone) appelle :
  - `GET/PUT /orb/planning` (Bearer `ORB_TOKEN`) ;
  - `GET/PUT /orb/vault` (Bearer `ORB_TOKEN`).

## Nouveautés à déployer

- `planning_store.py` : stockage JSON atomique + verrou dans
  `~/.hermes/orb/planning.json` (révision, événements, emploi du temps, tâches).
- `tools.py` : 11 outils agent `orb_planning_*` (toolset `orb_planning`) —
  lire, ajouter/modifier/supprimer événements, séances d'emploi du temps, tâches,
  et remplacer l'emploi du temps hebdomadaire.
- `vault_bridge.py` : réconciliation des accès Orb dans le vault local officiel
  Hermes (`~/.hermes/vault`, `agent/vault_store.py`, chiffré au repos), mapping
  séparé `~/.hermes/orb/vault_map.json` (aucun secret dans le mapping).
- `adapter.py` : nouvelles routes HTTP `/orb/planning` et `/orb/vault`.
- `__init__.py` : `register(ctx)` enregistre la plateforme **et** les outils
  (`ctx.register_tool`, schémas avec `name`, `provides_tools` dans `plugin.yaml`).
- `plugin.yaml` : version 1.1.0 + `provides_tools`.
- `README.md` : documentation mise à jour.

## Étapes

1. **Sauvegarde** (en tant qu'ubuntu) :
   ```bash
   cp -a ~/.hermes/plugins/orb ~/.hermes/plugins-backup/orb-$(date +%s)
   ```
2. **Récupérer la v1.1.0** :
   ```bash
   git clone --depth 1 --branch orb https://github.com/ToKaySie/testperso.git /tmp/orb-src
   ```
   (ou `curl -fsSL https://raw.githubusercontent.com/ToKaySie/testperso/orb/hermes-plugin/orb/<fichier>`).
   Copier dans `~/.hermes/plugins/orb/` : `adapter.py`, `__init__.py`,
   `plugin.yaml`, `planning_store.py`, `tools.py`, `vault_bridge.py`, `README.md`
   — **sans** écraser `mailbox.json` ni copier `__pycache__`.
3. Vérifier le propriétaire (`ubuntu`) et la syntaxe :
   `python -m py_compile ~/.hermes/plugins/orb/*.py`.
4. **Redémarrer le gateway Hermes** comme d'habitude, puis vérifier les logs :
   aucune erreur d'import ou de chargement du plugin `orb`.
5. **Outils agent** : vérifier que Hermes voit les outils
   (`hermes plugins list`, `hermes tools` / `hermes tools list` ou équivalent).
   Si la sélection des toolsets est explicite (`platform_toolsets` dans
   `~/.hermes/config.yaml` ou sélection sauvegardée via `hermes tools`), activer
   le toolset `orb_planning` pour qu'Orb et Telegram puissent utiliser les
   `orb_planning_*`. Si la version de Hermes installée utilise une autre API
   d'enregistrement des outils, adapter uniquement le câblage dans
   `__init__.py`/`tools.py` sans casser `register_platform`, et le signaler.
6. **Tests API** (charger `ORB_TOKEN` depuis `~/.hermes/.env` dans une variable
   sans l'afficher) :
   - Local : `curl -s http://127.0.0.1:8650/orb/health -H "Authorization: Bearer $ORB_TOKEN"` → OK.
   - `GET /orb/planning` → JSON avec `revision`, `events`, `scheduleBlocks`,
     `tasks` (le fichier `~/.hermes/orb/planning.json` est créé au premier accès
     avec un planning d'exemple).
   - `PUT /orb/planning` : récupérer l'état, ajouter un événement de test en
     conservant `baseRevision = revision` → 200 et `revision + 1` ; `GET` le
     retrouve. Vérifier qu'un `PUT` avec une mauvaise `baseRevision` renvoie 409.
     Ensuite supprimer l'événement de test.
   - Outils agent : vérifier que l'agent peut appeler `orb_planning_get` et
     `orb_planning_add_event` (session Hermes non interactive ou canal de test
     habituel), que l'événement ajouté apparaît dans `GET /orb/planning` avec
     révision incrémentée, puis le supprimer (`orb_planning_delete_event`).
   - Vault : commencer par `GET /orb/vault` (relever les entrées Orb existantes).
     `PUT /orb/vault` avec la liste **complète** = entrées existantes + un accès
     de test (`id: "test-orb-deploy"`, `service: "Test Orb Deploy"`,
     `username: "test@example.com"`, mot de passe aléatoire jetable,
     `symbol: "key.fill"`, `category: "Test"`, `site: "https://example.com"`).
     Vérifier que `hermes vault list` (métadonnées uniquement) montre l'entrée et
     que les autres entrées du vault Hermes sont intactes (comparer ids/compteurs
     avant/après, sans afficher de secret). Modifier le mot de passe via `PUT`
     (même id) et vérifier la mise à jour. Puis remettre la liste d'origine (sans
     l'entrée de test) et vérifier que l'entrée de test disparaît et que les
     autres entrées Hermes restent présentes. Vérifier aussi `GET /orb/vault`.
   - HTTPS public : depuis le VPS,
     `https://orb-tokaysie-nath13.duckdns.org/orb/planning` et `/orb/vault` (GET)
     avec le Bearer → 200 ; sans jeton → 401/403. Vérifier que `PUT` passe aussi
     via nginx.
7. **Non-régression chat Orb** : `/orb/health` OK, gateway stable,
   `mailbox.json` préservé. Ne pas envoyer de message de test dans l'app sauf
   besoin.
8. **Réponse attendue** : compte rendu court — fichiers installés, statut des
   tests planning (GET/PUT/409/outils), vault (création/mise à jour/suppression
   du test, autres entrées intactes), HTTPS, outils à activer manuellement, toute
   adaptation faite. **Aucun secret dans la réponse.**
