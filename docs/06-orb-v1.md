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
  - captures : `01-messages-clair.png` … `07-vault-sombre.png`
  - `runtime-info.txt`

## Écrans

1. **Messages** (`ChatView.swift`)
   - Conversation directe avec Orb, sans liste de contacts, style SMS.
   - Bulles agent gris clair / utilisateur noir en thème clair, inversées en sombre.
   - Exemples de messages inclus (planning, ajout d'événement, Vault).
   - Champ de saisie + envoi ; réponses simulées selon le mot-clé (planning / vault / autre).

2. **Planification** (`PlanningView.swift`)
   - Sélecteur **Semaine / Jour**.
   - Vue Semaine : bande des 7 jours avec pastilles d'événements, planning compact des
     7 jours (tap sur un jour → vue Jour), liste **À venir**.
   - Vue Jour : navigation jour précédent/suivant, **Routine quotidienne** (événements
     répétés chaque jour) et **Événements du jour** (appui long → supprimer).
   - Bouton **+** : ajout d'un événement (titre, heure, jour, option « Chaque jour »).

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
