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
- Écris dans « Message à Orb… » puis bouton ↑ (ou la touche Envoyer du clavier) :
  la bulle de frappe animée apparaît (3 points qui rebondissent l'un après l'autre),
  le sous-titre du profil passe de « en ligne » à « écrit… » pendant la réponse.
- La conversation est **enregistrée sur l'iPhone** et survit aux relances.
- **Sans connexion configurée, Orb est en mode démo** (réponses simulées locales).
- Tape le profil centré → personnalise le nom, la description et l'icône de l'agent,
  et branche Hermes (étape 3 ci-dessous).
- Bouton vitré **« … »** (haut droite) → **Rafraîchir les apps** (lance le raccourci
  « Refresh PersoStore » : VPN → refresh → VPN off, sans ouvrir PersoStore soi-même ;
  toucher **OK** sur l’alerte de fin en mode manuel), **Vider la conversation**
  (confirmation, efface aussi les messages en attente de la mailbox) et **Réglages**
  (thème **Clair / Sombre**).
- L'icône de l'app est une étincelle unique et minimaliste sur fond gris clair
  (visible sur l'écran d'accueil).

## 2. Planification (onglet 2) — sous-onglets « Aujourd'hui » / « Tâches »

- **Aujourd'hui** :
  - flèches `<` / `>` pour changer de jour ;
  - bouton vitré « Emploi du temps » (optionnel) : affiche les séances du jour
    sélectionné (Cours, TD, TP, Devoir, Examen, Personnel) avec horaires et lieu ;
  - « Tâches du jour » en liste, puis « Devoirs à rendre » du jour.
- **Tâches** : toutes les tâches à venir, triées chronologiquement
  (aujourd'hui → demain → semaine), emploi du temps et devoirs inclus.
- Bouton **`+`** en haut à droite : ajouter un **événement**, une **séance**
  d'emploi du temps ou un **devoir**.
- **Appui long** sur une ligne : **Modifier** ou **Supprimer**.
- Synchronisation automatique avec le VPS : ce que l'agent Hermes ajoute ou
  modifie (via Telegram ou Orb) apparaît dans l'app au lancement, au retour au
  premier plan et toutes les 15 s ; tes modifications locales sont poussées au VPS.

## 3. Vault (onglet 3)

- Liste tes accès (service, identifiant, site éventuel, mot de passe masqué).
- Œil = afficher/masquer, copier = presse-papiers, crayon = modifier, `+` = ajouter.
- **Appui long** sur un accès : Modifier / Supprimer.
- Les accès sont stockés localement dans le **trousseau iOS** (Keychain) et
  synchronisés automatiquement avec le **vault local chiffré Hermes** du VPS
  (`~/.hermes/vault`) : créer/modifier/supprimer dans Orb met à jour le vault
  Hermes, sans toucher aux autres entrées du vault Hermes.
- Champ **Site web (optionnel)** : permet à Hermes de savoir sur quel site utiliser
  l'identifiant (origin du vault). Sans site, Orb génère un origin `*.orb.local`.
- Sécurité : les accès transitent en HTTPS avec le jeton `ORB_TOKEN` et sont
  chiffrés au repos dans le vault Hermes ; l'agent ne voit que les métadonnées
  (service, identifiant, origin), jamais les mots de passe, sauf remplissage
  navigateur côté Hermes.

## 4. Brancher ton Hermes (VPS) — mode « Adaptateur Orb »

État au 21/12/2026 : **branché et testé sur le téléphone** — l'adaptateur est
déployé sur le VPS, exposé en HTTPS public (DuckDNS + nginx + Let's Encrypt,
renouvellement automatique), et un message envoyé depuis Orb reçoit bien une
réponse du vrai Hermes via la mailbox.

Fonctions synchronisées avec le plugin `orb` :
- **Planification** : le VPS tient `planning.json` (événements, emploi du temps,
  tâches) ; l'agent Hermes le modifie via les outils `orb_planning_*` ; Orb se
  synchronise automatiquement (lancement + polling + push des suppressions).
- **Vault** : Orb est l'éditeur (ajouter/modifier/supprimer, champ site web
  optionnel) et pousse les accès dans le vault local chiffré Hermes du VPS.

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
| Planning / Vault « non synchronisé » (404) | Le plugin `orb` du VPS n'est pas encore à jour : déploie la version 1.1.0 (`planning_store.py`, `vault_bridge.py`, `tools.py`, `adapter.py`, `__init__.py`, `plugin.yaml`) et redémarre le gateway |
| Un ajout fait par Telegram n'apparaît pas dans Planification | Vérifie que l'outil `orb_planning_*` est activé côté Hermes (`hermes tools`) et que le gateway a été redémarré après la mise à jour du plugin |
| L'app a expiré (icône grisée) | Rafraîchis-la via PersoStore (bouton « Refresh PersoStore ») ou réinstalle par USB |
