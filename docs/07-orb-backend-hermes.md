# 07 — Orb ⇄ Hermes sur ton VPS (backend)

Orb discute **en direct** avec ton agent Hermes hébergé sur ton VPS, comme Telegram.
La voie retenue est l'**adaptateur de plateforme `orb`** (plugin Hermes, voir plus bas) :
même gateway, mêmes outils, même mémoire, et **livraison des cron jobs dans Orb**
(`deliver=orb,telegram`). L'ancien client API server (OpenAI-compatible) reste
disponible en secours dans l'app (transport « API Hermes ») : il ne peut pas recevoir
les livraisons cron (`deliver=origin` y échoue silencieusement), mais il sert de
repli pour le chat simple.

```text
Orb (iPhone) ──HTTPS ou VPN──▶ Adaptateur orb (VPS, plugin Hermes, port 8650)
                                  │  POST /orb/messages (_envoi)
                                  │  GET  /orb/messages  (réponses + cron, mailbox)
                                  ▼
                             Hermes gateway ── Telegram (inchangé)
                                  └─ cron deliver=orb,telegram ─▶ Orb + Telegram
```

## Adaptateur plateforme « orb » (voie principale, cron inclus)

Code source (dans ce dépôt) : `orb/hermes-plugin/orb/` (`adapter.py`, `plugin.yaml`).

1. Copie le plugin dans le profil Hermes et active-le :

```bash
cp -R orb ~/.hermes/plugins/orb
hermes plugins enable orb
```

2. Variables dans `~/.hermes/.env` (jeton généré **sur le VPS**, jamais partagé) :

```bash
ORB_TOKEN=<openssl rand -hex 32>
ORB_HOME_CHANNEL=nathan
ORB_ALLOWED_USERS=nathan
ORB_HOST=127.0.0.1
ORB_PORT=8650
```

3. Redémarre le gateway, puis teste en local sur le VPS :

```bash
curl -s http://127.0.0.1:8650/orb/health -H "Authorization: Bearer $ORB_TOKEN"
```

4. Expose `/orb/*` via Caddy vers `127.0.0.1:8650` (HTTPS public), ou lie
   `ORB_HOST` sur l'IP WireGuard. L'ancien `/v1/*` et `/api/*` (API server,
   port 8642) peuvent coexister derrière le même reverse-proxy pour le transport de secours.
5. Dans Orb : profil → **Connexion Hermes** → transport **Adaptateur Orb**,
   URL du VPS + jeton `ORB_TOKEN` → *Enregistrer et tester*.
6. Cron, par exemple (« tous les matins à 8h ») ou en CLI :

```bash
hermes cron create "0 8 * * *" "Brief du matin : météo, emploi du temps du jour et tâches à venir" --name "Brief du matin" --deliver orb,telegram
```

Les résultats livrés hors ligne sont persistés dans la mailbox du plugin
(`orb/mailbox.json`) et apparaissent dans Orb à la prochaine ouverture/polling —
aucun résultat perdu. En v1, pas de push APNs quand l'app est fermée.

## Planning + Vault synchronisés (plugin `orb`)

Le plugin `orb` fournit aussi :

- **Planning** : `~/.hermes/orb/planning.json`, routes `GET/PUT /orb/planning`
  (révision + conflits), outils agent `orb_planning_*` (créer/modifier/supprimer
  événements, séances d'emploi du temps, tâches ; import d'emploi du temps hebdo).
  Orb récupère le planning au lancement + polling 15 s et pousse ses modifications.
- **Vault** : routes `GET/PUT /orb/vault` ; les accès créés/édités dans Orb sont
  réconciliés dans le vault local officiel Hermes (`~/.hermes/vault`, chiffré au
  repos) via `agent/vault_store.py` ; mapping `~/.hermes/orb/vault_map.json` pour
  ne jamais toucher aux autres entrées Hermes.
- **Adoption sans doublon (v1.2.0)** : une entrée poussée par Orb qui correspond à
  une entrée login Hermes existante non mappée (label ≈ service, identifiant, origin
  si site fourni) adopte son handle existant au lieu de créer un doublon (ambiguïté
  refusée) ; l'opérateur VPS peut aussi adopter explicitement un handle via
  `vault_bridge.adopt_existing(handle)` pour le faire apparaître dans Orb.

Après mise à jour du plugin dans `~/.hermes/plugins/orb` : redémarrer le gateway,
puis vérifier `hermes tools list` (activer `orb_planning` si nécessaire) et tester
`/orb/planning` + `/orb/vault` avec le jeton.

Fichiers du plugin v1.1.0 :
- `adapter.py` : ajout des routes `GET/PUT /orb/planning` et `GET/PUT /orb/vault` ;
- `planning_store.py` : stockage JSON atomique + verrou + validation + révision ;
- `vault_bridge.py` : réconciliation Orb → `agent/vault_store.py` (`VaultStore`),
  mapping `orbId → handle` dans `~/.hermes/orb/vault_map.json` ;
- `tools.py` : 11 outils `orb_planning_*` (toolset `orb_planning`) ;
- `__init__.py` : `register(ctx)` enregistre la plateforme **et** les outils ;
- `plugin.yaml` : `provides_tools` + version 1.1.0.

Variables optionnelles : `ORB_PLANNING_PATH` (défaut `~/.hermes/orb/planning.json`),
`ORB_VAULT_MAP_PATH` (défaut `~/.hermes/orb/vault_map.json`).

## 1. Activer l'API server Hermes (sur le VPS, en SSH) — transport de secours uniquement

Dans `~/.hermes/.env` (ou `config.yaml` → `gateway.api_server`) :

```bash
API_SERVER_ENABLED=true
API_SERVER_HOST=127.0.0.1
API_SERVER_PORT=8642
API_SERVER_KEY=<clé longue>
```

- Génère la clé **sur le VPS** et ne la colle jamais dans un chat/commit :
  `openssl rand -hex 32`
- `127.0.0.1` = Hermes n'écoute que localement ; l'accès distant passe par le
  reverse-proxy HTTPS ou le VPN ci-dessous. **N'expose jamais le 8642 en clair sur Internet.**
- Redémarre le gateway comme tu le fais habituellement (service systemd / compose / tmux),
  puis vérifie localement :

```bash
curl -s http://127.0.0.1:8642/health
curl -s http://127.0.0.1:8642/v1/models -H "Authorization: Bearer $API_SERVER_KEY"
```

## 2. Rendre Hermes joignable depuis l'iPhone (choisis UNE voie)

### A. HTTPS public via reverse-proxy (recommandé)

1. Pointe un domaine (ex. `hermes.ton-domaine.fr`) en DNS `A` vers l'IP du VPS.
2. Installe **Caddy** sur le VPS et ajoute un `Caddyfile` :

```caddy
hermes.ton-domaine.fr {
    reverse_proxy 127.0.0.1:8642
}
```

3. Firewall : autorise `80/tcp` et `443/tcp`, laisse `8642` fermé depuis l'extérieur.
4. Caddy obtient le certificat Let's Encrypt automatiquement.

### B. VPN WireGuard privé

1. Dans `~/.hermes/.env`, mets `API_SERVER_HOST=<IP tunnel du VPS>` (ex. `10.8.0.1`).
2. Firewall : autorise le port `8642` **uniquement** depuis le sous-réseau WireGuard.
3. Sur l'iPhone : importe le profil WireGuard du VPS (peer Hermes) et active ce tunnel
   avant de discuter dans Orb. L'app ne peut pas l'activer seule (compte gratuit) —
   un raccourci Raccourcis « Définir VPN » peut le faire, comme pour le refresh PersoStore.
4. URL à saisir dans Orb : `http://10.8.0.1:8642` (IP tunnel du VPS).

### C. Tunnel sortant type Cloudflare (proche de Telegram : aucun port entrant)

`cloudflared` sur le VPS crée un tunnel **sortant** vers un hostname HTTPS public qui
pointe sur `http://127.0.0.1:8642`. Aucun port ouvert sur le VPS, certificat géré par
Cloudflare. Nécessite un domaine chez Cloudflare.

## 3. Configurer Orb (iPhone)

1. Ouvre Messages, tape le profil centré (glyphe + « Orb »).
2. Section **Connexion Hermes** :
   - **Transport** : choisis « Adaptateur Orb » (voie principale, cron inclus) ou
     « API Hermes » (secours chat uniquement) ;
   - **URL du serveur** : `https://hermes.ton-domaine.fr` (voie A/C) ou `http://10.8.0.1:8650` (voie B adaptateur) ;
   - **Jeton/clé** : colle le jeton généré à l'étape adaptateur (ou la clé API en mode secours), stocké dans le **trousseau iOS** ;
   - **Enregistrer et tester** : l'app vérifie `/orb/health` (adaptateur) ou `/health` + `/v1/models` (API).
3. Envoie un message dans Messages : la bulle de frappe s'affiche pendant que Hermes
   répond, puis la réponse arrive en streaming, mot par mot, dans la conversation.

Sans URL/clé configurées, Orb reste en **mode démo** (réponses simulées locales).

## 4. Sécurité (important)

- L'API server donne accès à **tout l'agent, outils et terminal inclus** : la clé est
  un mot de passe maître. Clé longue aléatoire, jamais commitée, jamais envoyée dans un chat.
- Toujours **HTTPS** sur Internet, jamais de `http://IP:8642` public.
- Révoque/regenère la clé (`API_SERVER_KEY`) si elle a fuité.
- Le Vault d'Orb est stocké dans le **trousseau iOS** et synchronisé vers le **vault
  local chiffré Hermes** du VPS (`~/.hermes/vault`, protégé par `ORB_TOKEN` en HTTPS,
  chiffré au repos). L'agent Hermes ne voit que les métadonnées (service, identifiant,
  origin) ; les mots de passe ne sont jamais renvoyés dans les réponses de l'API
  (`GET /orb/vault` n'est utilisé que par l'app Orb, authentifiée par `ORB_TOKEN`).
  Les autres entrées du vault Hermes ne sont jamais modifiées (mapping séparé
  `~/.hermes/orb/vault_map.json`).

## 5. Et ensuite

- **Synchronisation Tâches/Planification** : faite (v1.1.0 du plugin `orb`) —
  stockage `~/.hermes/orb/planning.json`, routes `GET/PUT /orb/planning`, outils
  `orb_planning_*` ; l'app Orb est mise à jour automatiquement.
- **Vault synchronisé** : fait — Orb pousse ses accès dans le vault Hermes local
  chiffré (`PUT /orb/vault`) et relit `GET /orb/vault` à l'installation.
- **Notifications** : réponses longues en arrière-plan via le Runs API d'Hermes
  (`POST /v1/runs` + polling/SSE) si le streaming socket se coupe.
