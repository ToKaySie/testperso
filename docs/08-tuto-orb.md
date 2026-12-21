# 08 — Tuto Orb (iPhone)

Orb est installée sur l'iPhone (`com.perso.orb.UD8V4236J5`, signée avec le certificat
de l'équipe gratuite). Comme toute app gratuite, la signature dure **7 jours** :
rafraîchis-la via le gros bouton de PersoStore / le raccourci « Refresh PersoStore »,
ou réinstalle-la par USB depuis le PC (`authlab install`).

## 1. Messages (onglet 1)

- Tu arrives directement dans la conversation avec Orb — pas de liste de contacts.
- Le profil de l'agent flotte au-dessus de la conversation en overlay Liquid Glass
  (rond pour l'icône, capsule pour le nom et « en ligne ») : aucun fond de barre,
  les messages défilent dessous et restent visibles autour du profil.
- La barre d'envoi flotte de la même façon en bas : champ capsule et bouton
  rond en Liquid Glass, aucun bandeau derrière — les messages passent dessous.
- Écris dans « Message à Orb… » puis bouton ↑ : la bulle de frappe animée
  apparaît pendant la réponse.
- **Sans connexion configurée, Orb est en mode démo** (réponses simulées locales).
- Tape le profil centré → personnalise le nom, la description et l'icône de l'agent,
  et branche Hermes (étape 3 ci-dessous).
- Bouton vitré **« … »** (haut droite) → Réglages : uniquement le thème **Clair / Sombre**.

## 2. Planification (onglet 2) — sous-onglets « Aujourd'hui » / « Tâches »

- **Aujourd'hui** :
  - flèches `<` / `>` pour changer de jour ;
  - bouton vitré « Emploi du temps » (optionnel) : affiche les séances du jour
    sélectionné (Cours, TD, TP, Devoir, Examen, Personnel) avec horaires et lieu ;
  - « Tâches du jour » en liste, puis « Devoirs à rendre » du jour.
- **Tâches** : toutes les tâches à venir, triées chronologiquement
  (aujourd'hui → demain → semaine), emploi du temps et devoirs inclus.

## 3. Vault (onglet 3)

- Liste tes accès (service, identifiant, mot de passe masqué).
- Œil = afficher/masquer, copier = presse-papiers, `+` = ajouter un accès.
- Les entrées actuelles sont des **exemples de démonstration** : remplace-les par tes
  vrais accès via `+`, puis supprime les exemples (appui long n'est pas prévu en v1 :
  dis-le-moi si tu veux la suppression dans l'app).
- Règle de sécurité Orb : un mot de passe ne doit jamais être envoyé à Hermes
  sans que tu le demandes explicitement dans la conversation.

## 4. Brancher ton Hermes (VPS) — mode « Adaptateur Orb »

État au 21/12/2026 : **branché et testé sur le téléphone** — l'adaptateur est
déployé sur le VPS, exposé en HTTPS public (DuckDNS + nginx + Let's Encrypt,
renouvellement automatique), et un message envoyé depuis Orb reçoit bien une
réponse du vrai Hermes via la mailbox.

Mises à jour de l'app sans rien reconfigurer : le fichier local
`C:\Users\Windows\Desktop\orb\.env` (ignoré par git, URL pré-remplie, jeton à
remplir par toi) est injecté dans l'IPA par `scripts/install-orb.ps1` à chaque
installation depuis le PC. Édite le `.env`, relance le script, lance l'app :
URL, jeton (Keychain), transport, thème et profil sont réappliqués automatiquement.

Détail complet : `docs/07-orb-backend-hermes.md`. En résumé :

1. Sur le VPS (SSH) : copie le plugin `orb/hermes-plugin/orb/` dans
   `~/.hermes/plugins/orb`, active-le (`hermes plugins enable orb`).
2. Dans `~/.hermes/.env` : `ORB_TOKEN` (généré sur le VPS, ex. `openssl rand -hex 32`),
   `ORB_HOME_CHANNEL=nathan`, `ORB_ALLOWED_USERS=nathan`, `ORB_HOST=127.0.0.1`, `ORB_PORT=8650`.
3. Redémarre le gateway Hermes.
4. Expose `/orb/*` en HTTPS via Caddy (`reverse_proxy 127.0.0.1:8650`) **ou**
   lie `ORB_HOST` sur l'IP WireGuard du VPS (tunnel à activer à la main sur l'iPhone).
5. Dans Orb : tape le profil → **Connexion Hermes** → transport « Adaptateur Orb »,
   colle l'URL du VPS et le jeton, puis **Enregistrer et tester** → « Connexion OK ✅ ».
6. Discute normalement dans Messages : tu parles au même Hermes que sur Telegram.

## 5. Cron jobs (tâches planifiées) Orb + Telegram

- Depuis Orb/aillagent : « Tous les matins à 8h, envoie-moi la météo et mon planning »
  — Hermes crée le job avec livraison vers Orb.
- Ou en CLI sur le VPS :

```bash
hermes cron create "0 8 * * *" "Brief du matin : météo, emploi du temps du jour et tâches à venir" --name "Brief du matin" --deliver orb,telegram
```

- Les résultats arrivent dans Orb à la prochaine ouverture (mailbox persistée sur
  le VPS, aucun résultat perdu) **et** sur Telegram en parallèle.
- Le transport « API Hermes » (ancien client) reste disponible en secours dans le
  profil, mais ne reçoit pas les livraisons cron.

## Dépannage rapide

| Problème | Vérifie |
|---|---|
| Orb répond toujours en mode démo | Profil → Connexion Hermes : URL + jeton remplis, test « Connexion OK » |
| « Je n'arrive pas à joindre Hermes » | VPN actif si voie WireGuard ; URL/jeton ; plugin activé et gateway redémarré sur le VPS |
| Un résultat de cron n'apparaît pas dans Orb | Ouvre Messages (la mailbox se relève à l'ouverture) ; vérifie `deliver=orb,telegram` sur le job |
| L'app a expiré (icône grisée) | Rafraîchis-la via PersoStore (bouton « Refresh PersoStore ») ou réinstalle par USB |
