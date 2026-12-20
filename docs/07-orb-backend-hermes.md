# 07 — Orb ⇄ Hermes sur ton VPS (backend)

Orb discute **en direct** avec ton agent Hermes hébergé sur ton VPS, comme Telegram :
même gateway, mêmes outils, même mémoire. Hermes expose pour ça un **API server
compatible OpenAI** (streaming SSE, clé Bearer, port 8642 par défaut) — c'est lui que
l'app utilise (`POST /v1/chat/completions`, `stream: true`).

```text
Orb (iPhone) ──HTTPS ou VPN──▶ Hermes gateway (VPS, 127.0.0.1:8642)
                                  ├─ Telegram (inchangé)
                                  └─ API server ─▶ modèle + outils + mémoire
```

## 1. Activer l'API server Hermes (sur le VPS, en SSH)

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
   - **URL du serveur** : `https://hermes.ton-domaine.fr` (voie A/C) ou `http://10.8.0.1:8642` (voie B) ;
   - **Clé API** : colle la clé générée à l'étape 1 (stockée dans le **trousseau iOS**, jamais dans le code) ;
   - **Enregistrer et tester** : l'app vérifie `/health` puis `/v1/models` avec la clé.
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
