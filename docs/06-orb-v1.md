# 06 — Orb v1 (SwiftUI iOS 26+)

Orb est une messagerie personnelle avec son agent IA, un onglet Planification et un Vault
de mots de passe. Thème clair blanc/gris clair, thème sombre noir/gris foncé, interface
minimaliste, rendu iOS 26 (Liquid Glass).

## Dépôts et builds

- Projet local : `C:\Users\Windows\Desktop\orb`
- Branche : `orb` de `github.com/ToKaySie/testperso`
- Workflow : `.github/workflows/orb-ios.yml` (runner `macos-26`, Xcode 26.6,
  simulateur **iOS 26.5 / iPhone 17 Pro**)
- Release publique : `orb-latest`
  - IPA non signé : `https://github.com/ToKaySie/testperso/releases/download/orb-latest/Orb.ipa`
  - captures : `01-messages-clair.png` … `07-vault-sombre.png`,
    `08-emploi-temps-semaine-clair.png`, `09-emploi-temps-jour-clair.png`,
    `10-profil-agent-clair.png`, `11-emploi-temps-semaine-sombre.png`
  - `runtime-info.txt`

## Écrans

1. **Messages** (`ChatView.swift`)
   - Conversation directe avec Orb, sans liste de contacts, style SMS.
   - En-tête centré : grande photo de profil, nom en dessous, statut « en ligne » avec
     pastille verte. L'ensemble est cliquable et ouvre la **page de profil** de l'agent
     (`AgentProfileView.swift`) : nom, sous-titre/statut, description et icône
     personnalisables, enregistrés localement (`@AppStorage`).
   - Bulles agent gris clair / utilisateur gris foncé en thème clair, inversées en
     gris moyens en thème sombre — **aucun noir ni blanc absolu** dans l'app
     (`Theme.swift` : fonds, surfaces, bulles, textes, contrôles segmentés, pastilles).
   - Petits boutons « … », « + », « < », « > », œil/copier du Vault : **boutons natifs
     Liquid Glass iOS 26** (`.glassEffect(.regular.interactive(), in: .circle)` sur les
     boutons circulaires ; `.buttonStyle(.glass)` sur les boutons pleins larges).
   - Exemples de messages inclus (planning, ajout d'événement, Vault).
   - Champ de saisie + envoi ; réponses simulées selon le mot-clé (planning / vault / autre).

2. **Planification** (`PlanningView.swift`)
   - Sélecteur **Semaine / Jour** (contrôle gris, sans blanc absolu).
   - **Emploi du temps optionnel et généraliste** : bouton vitré « Emploi du temps »
     (activé/optionnel) sous le sélecteur. Quand il est activé :
     - types génériques de séances : **Cours, TD, TP, Devoir, Examen, Personnel**,
       avec horaire début–fin et lieu (exemples de démo modifiables/supprimables) ;
     - vue Semaine : carte « Emploi du temps » par jour + « Devoirs & travaux » ;
     - vue Jour : section « Emploi du temps » du jour sélectionné ;
     - bouton **Ajouter** : création d'une séance (titre, type, jour, horaires, lieu),
       suppression par appui long.
   - Vue Semaine : bande des 7 jours avec pastilles d'événements, planning compact des
     7 jours (tap sur un jour → vue Jour), liste **À venir**.
   - Vue Jour : navigation jour précédent/suivant (boutons vitrés « < » / « > »),
     **Routine quotidienne** (événements répétés chaque jour) et **Événements du jour**
     (appui long → supprimer).
   - Bouton **+** (vitré) : ajout d'un événement (titre, heure, jour, option « Chaque jour »).

3. **Vault** (`VaultView.swift`)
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
- **Backend VPS** : API REST/WebSocket vers ton agent (ou pont Telegram), jeton stocké
  dans le Keychain, streaming des réponses, indicateur « Orb écrit… », file d'attente hors
  ligne, reconnexion automatique.
- **Vault côté agent** : l'agent ne reçoit un secret que sur demande explicite et avec
  confirmation (Face ID ou alerte), journal d'audit des accès.
- **Planification** : notifications locales de rappel, événements récurrents plus fins
  (jours choisis), synchronisation avec le backend, widget écran d'accueil.
- **Chat** : suggestions rapides (« Mon planning », « Ajouter un événement », « Vault »),
  dictée vocale, pièces jointes, historique groupé par jour.
- **Sécurité** : verrouillage de l'app par Face ID, mode confidentialité pour masquer les
  aperçus dans le sélecteur d'apps.
