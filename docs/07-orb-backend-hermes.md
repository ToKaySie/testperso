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
- Le Vault d'Orb reste **local** : aucun mot de passe n'est envoyé à Hermes sauf demande
  explicite dans la conversation.

## 5. Et ensuite

- **Synchronisation Tâches/Planification** : pousser les tâches et l'emploi du temps
  vers un stockage côté VPS pour que Hermes les connaisse aussi via Telegram.
- **Vault à la demande** : l'app ne transmet un secret que si tu le demandes
  explicitement, avec confirmation.
- **Notifications** : réponses longues en arrière-plan via le Runs API d'Hermes
  (`POST /v1/runs` + polling/SSE) si le streaming socket se coupe.
