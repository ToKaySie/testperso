# 06 — Orb v1 (SwiftUI iOS 26+)

Orb est une messagerie personnelle avec son agent IA, un onglet Planification à deux
sous-onglets (« Aujourd'hui » : emploi du temps quotidien + tâches du jour ;
« Tâches » : tâches globales à venir) et un Vault de mots de passe. Interface
minimaliste en nuances de gris (aucun noir ni blanc absolu), rendu iOS 26 (Liquid Glass).

## Dépôts et builds

- Projet local : `C:\Users\Windows\Desktop\orb`
- Branche : `orb` de `github.com/ToKaySie/testperso`
- Workflow : `.github/workflows/orb-ios.yml` (runner `macos-26`, Xcode 26.6,
  simulateur **iOS 26.5 / iPhone 17 Pro**)
- Release publique : `orb-latest`
  - IPA non signé : `https://github.com/ToKaySie/testperso/releases/download/orb-latest/Orb.ipa`
  - captures : `01-messages-clair.png`, `02-planification-aujourdhui-clair.png`,
    `03-planification-taches-clair.png`, `04-vault-clair.png`, `05-messages-sombre.png`,
    `06-planification-taches-sombre.png`, `07-vault-sombre.png`,
    `08-planification-sans-emploi-temps.png`, `09-profil-agent-clair.png`,
    `10-agent-en-train-decrire.png`, `11-planification-aujourdhui-sombre.png`,
    `12-conversation-longue-haut.png`
  - `runtime-info.txt`

## Écrans

1. **Messages** (`ChatView.swift`)
   - Conversation directe avec Orb, sans liste de contacts, style SMS.
   - Pas de barre d'en-tête ni de fond derrière le profil : uniquement le glyphe de
     l'agent, le nom « Orb » et le sous-titre fixe « en ligne » (pastille verte), en
     en-tête compact collé à la conversation, comme iMessage. Le sous-titre
     **n'est pas éditable**.
   - Tap sur le profil → **page de profil** de l'agent (`AgentProfileView.swift`) :
     nom, description et icône personnalisables, enregistrés localement (`@AppStorage`).
   - Bouton vitré « … » (haut droite) → **Réglages** (`SettingsView.swift`) contenant
     uniquement le choix du **thème Clair / Sombre**, appliqué immédiatement à toute l'app
     (`@AppStorage("orbTheme")` + `preferredColorScheme`).
   - Bulles agent gris clair / utilisateur gris foncé en thème clair, inversées en
     gris moyens en thème sombre — **aucun noir ni blanc absolu** dans l'app
     (`Theme.swift` : fonds, surfaces, bulles, textes, contrôles, pastilles).
   - Petits boutons « … », « + », « < », « > », œil/copier du Vault : **boutons natifs
     Liquid Glass iOS 26** (`.glassEffect(.regular.interactive(), in: .circle)` sur les
     boutons circulaires ; `.buttonStyle(.glass)` sur les boutons pleins larges).
   - **Bulle de frappe** style iMessage quand l'agent écrit : petite étiquette agent avec
     3 points animés (rebond décalé) et ombre plus marquée que celle des messages.
   - Longue conversation de démonstration (27 messages) incluse pour vérifier le
     défilement : le profil reste en haut, sans fond ni rectangle derrière, et les
     messages défilent juste en dessous.
   - Exemples de messages inclus (planning, ajout d'événement, Vault).
   - Champ de saisie + envoi ; pendant la réponse simulée, la bulle de frappe s'affiche
     avant la réponse de l'agent.

2. **Planification** (`PlanningView.swift`) — 2ᵉ onglet, avec sous-onglets
   **« Aujourd'hui »** (défaut) et **« Tâches »**, sans bouton « + »
   - Sous-onglet **Aujourd'hui** (quotidien uniquement) :
     - navigation jour précédent/suivant (boutons vitrés « < » / « > ») avec date du jour ;
     - **Emploi du temps du jour concerné** (optionnel, bouton vitré « Emploi du temps »
       activé/optionnel) : exemple fourni avec plusieurs séances dans la journée
       (travail personnel, révisions, projet, sport…), types génériques **Cours, TD, TP,
       Devoir, Examen, Personnel**, horaire début–fin et lieu ; suppression par appui long ;
     - **Tâches du jour** en liste (événements du jour + tâches quotidiennes, sans section
       séparée) ;
     - **Devoirs à rendre** ce jour-là uniquement.
   - Sous-onglet **Tâches** : liste **globale de toutes les tâches à venir**, triée
     chronologiquement à partir d'aujourd'hui (routine quotidienne, événements, séances
     d'emploi du temps et devoirs/travaux).

4. **Vault** (`VaultView.swift`)
   - Bandeau « Accès agent IA » : Orb peut consulter/utiliser les accès sur demande.
   - Recherche, cartes d'accès avec identifiant, mot de passe masqué, bouton œil
     (afficher/masquer) et bouton copier (presse-papiers).
   - Bouton **+** : ajout d'un accès (service, identifiant, mot de passe, catégorie, icône).
   - 4 exemples : Wi‑Fi Maison, Netflix, Banque, Boîte mail pro.

## Limites v1 (données de démo en mémoire)

- Les messages, événements et accès sont **en mémoire** : ils reviennent aux exemples à
  chaque relance. Pas encore de persistance ni de backend.
- Vault : les mots de passe sont des exemples en clair dans le code. Pour du réel :
  **Keychain** + chiffrement, verrouillage Face ID, et jamais de secret en clair dans
  l'historique de chat.
- Pas encore de notifications, ni de vrai appel réseau vers l'agent.

## Pistes v1.1 / backend VPS

- **Persistance locale** : SwiftData pour messages/planning, Keychain pour le Vault.
- **Backend VPS** : client Hermes intégré (voir `docs/07-orb-backend-hermes.md`) —
  API REST/WebSocket vers ton agent (ou pont Telegram), jeton stocké dans le Keychain,
  streaming des réponses avec la bulle de frappe, file d'attente hors ligne, reconnexion automatique.
- **Vault côté agent** : l'agent ne reçoit un secret que sur demande explicite et avec
  confirmation (Face ID ou alerte), journal d'audit des accès.
- **Planification** : notifications locales de rappel, événements récurrents plus fins
  (jours choisis), synchronisation avec le backend, widget écran d'accueil.
- **Chat** : suggestions rapides (« Mon planning », « Ajouter un événement », « Vault »),
  dictée vocale, pièces jointes, historique groupé par jour.
- **Sécurité** : verrouillage de l'app par Face ID, mode confidentialité pour masquer les
  aperçus dans le sélecteur d'apps.
