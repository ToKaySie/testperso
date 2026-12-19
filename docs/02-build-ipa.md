# 02 — Construire TestPerso.ipa et l'installer via SideStore

**Objectif** : produire `dist/TestPerso.ipa` (non signé), puis l'installer sur l'iPhone avec
LocalDevVPN connecté et le Wi-Fi. SideStore le re-signera avec ton Apple ID.

Deux façons de compiler, au choix :

- **Option A — GitHub Actions (recommandée)** : rien à installer sur le PC ni sur le vieux Mac,
  le build tourne sur un runner macOS GitHub. Gratuit pour un dépôt public (les dépôts privés
  consomment le quota de minutes macOS inclus).
- **Option B — Mac local** : `xcodebuild` sur ton Mac Intel 2020 avec le Xcode le plus récent
  que son macOS supporte.

---

## Option A — GitHub Actions (recommandée)

### A.1 Créer le dépôt et pousser le code

1. Créer un dépôt **vide** sur GitHub (sans README, sans .gitignore), par exemple `testperso`.
   Un dépôt **public** est préférable pour bénéficier des minutes macOS gratuites.
2. Dans PowerShell, depuis `C:\Users\Windows\Desktop\ios` :

   ```powershell
   git remote add origin https://github.com/<TON_COMPTE>/testperso.git
   git push -u origin main
   ```

   Si Git demande de s'authentifier, utiliser Git Credential Manager (fenêtre de connexion
   GitHub) ou un Personal Access Token. Si `origin` existe déjà :
   `git remote set-url origin https://github.com/<TON_COMPTE>/testperso.git`.

### A.2 Lancer et récupérer le build

1. Sur GitHub → onglet **Actions** → workflow **Build TestPerso IPA**.
   Il se lance automatiquement à chaque `push` qui touche `app/`, `scripts/build_ipa.sh` ou le
   workflow ; il peut aussi être lancé à la main via **Run workflow**.
2. Ouvrir la dernière exécution → attendre le vert ✅ → section **Artifacts** →
   télécharger **TestPerso-ipa** (fichier ZIP) → le décompresser → `TestPerso.ipa`.
3. Sans interface, avec GitHub CLI :

   ```powershell
   gh run download -n TestPerso-ipa
   ```

### A.3 Publier une nouvelle version (mise à jour de l'app)

- Via l'interface : **Actions > Build TestPerso IPA > Run workflow**, renseigner `version`
  (ex. `1.0.1`) et `build_number` (ex. `2`), lancer, puis retélécharger l'artefact.
- Ou pousser une modification de `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` dans
  `app/TestPerso.xcodeproj/project.pbxproj`.

---

## Option B — Build sur le Mac local

### B.1 Prérequis

- Xcode installé (App Store ou <https://developer.apple.com/download/all/>), lancé au moins une
  fois pour accepter la licence et installer les composants.
- Vérifier dans Terminal :

  ```bash
  xcodebuild -version
  xcodebuild -showsdks | grep iphoneos
  ```

- **Mac Intel 2020** : installer le Xcode le plus récent compatible avec son macOS.
  Xcode 26.0 à 26.3 demandent macOS Sequoia 15.6+ ; Xcode 26.4+ demandent macOS Tahoe 26.2+ ;
  Xcode 27 est réservé aux Mac Apple silicon (macOS Tahoe 26.6+). Le projet utilise un format
  compatible Xcode 14+ et une cible iOS 15.0, donc un Xcode 26.x convient parfaitement.
- Si aucun Xcode compatible ne peut être installé sur ce Mac → utiliser l'option A.

### B.2 Compiler

Depuis le dossier du dépôt :

```bash
bash scripts/build_ipa.sh
# ou, pour une nouvelle version :
VERSION=1.0.1 BUILD_NUMBER=2 bash scripts/build_ipa.sh
```

Le script :

1. lance `xcodebuild` en `Release`, SDK `iphoneos`, avec signature désactivée
   (`CODE_SIGNING_ALLOWED=NO`) ;
2. vérifie le binaire (`lipo -info`) et l'`Info.plist` ;
3. emballe `Payload/TestPerso.app` dans un ZIP renommé `TestPerso.ipa` ;
4. affiche le chemin, le bundle ID, la version et la taille.

Résultat : `dist/TestPerso.ipa`.

### B.3 Aperçu dans le simulateur (optionnel)

```bash
open app/TestPerso.xcodeproj
```

Choisir un simulateur iPhone puis ⌘R. Pour lancer sur un appareil réel depuis Xcode, il faudrait
sélectionner ton équipe personnelle dans *Signing & Capabilities* ; ce n'est pas nécessaire ici
puisque c'est SideStore qui signe l'IPA.

---

## 3. Transférer l'IPA sur l'iPhone

Au choix :

- **Serveur local** (Mac ou PC sur le même Wi-Fi que l'iPhone) :

  ```bash
  cd dist
  python3 -m http.server 8000
  ```

  Puis dans Safari sur l'iPhone : `http://<IP-de-l-ordinateur>:8000/TestPerso.ipa` →
  télécharger (le fichier arrive dans Fichiers > Téléchargements). Sur Windows :
  `python -m http.server 8000` et autoriser Python dans le pare-feu.
- **AirDrop** depuis le Mac vers l'iPhone (enregistrer dans Fichiers).
- **iCloud Drive** : déposer `TestPerso.ipa` dans iCloud Drive depuis le PC/Mac, puis
  l'ouvrir dans Fichiers sur l'iPhone.

## 4. Installer l'IPA dans SideStore

1. Sur l'iPhone : **LocalDevVPN connecté** + **Wi-Fi**.
2. Ouvrir **SideStore** > **My Apps** > **+** (ou bouton d'ajout) > choisir `TestPerso.ipa`
   dans Fichiers.
   - Alternative : dans Fichiers, appui long sur `TestPerso.ipa` > **Partager** > **SideStore**.
3. Attendre la signature et l'installation (quelques dizaines de secondes). SideStore peut
   demander de confirmer l'ajout / le remplacement.
4. Sur l'écran d'accueil, l'icône **7 JOURS** de TestPerso apparaît. Si l'ouverture affiche
   « Untrusted Developer » : Réglages > Général > VPN et gestion de l'appareil → faire confiance
   au certificat développeur (souvent déjà approuvé pour SideStore).
5. Ouvrir **TestPerso** : elle doit afficher le compteur, la note, la version (1.0.0 (1)) et
   la version d'iOS.

## 5. Valider la chaîne complète

- [ ] **Lancement** : TestPerso s'ouvre sur l'iPhone.
- [ ] **Refresh** : dans SideStore > My Apps, le compteur de TestPerso indique **7 DAYS**.
      Toucher le compteur (ou **Refresh All**) → animation puis retour à 7 jours.
      Le compteur et la note de l'app n'ont pas été perdus.
- [ ] **Mise à jour** : publier une nouvelle version (ex. `1.0.1` / build `2`), récupérer le
      nouvel IPA, l'installer **sans désinstaller** l'ancienne via SideStore > **+**.
      L'app affiche la nouvelle version et a conservé compteur + note.
- [ ] **Limite des 3 apps** : SideStore + TestPerso = 2 places utilisées sur 3.

## 6. Si SideStore refuse l'IPA non signé

L'IPA produit par `scripts/build_ipa.sh` n'a volontairement aucune signature : c'est SideStore
qui signe. Si malgré tout l'installation échoue, vérifier dans l'ordre :

1. Le message d'erreur exact dans SideStore (et les logs iloader si besoin).
2. Que l'IPA contient bien `Payload/TestPerso.app/TestPerso` (binaire arm64) et
   `Payload/TestPerso.app/Info.plist` :

   ```bash
   unzip -l dist/TestPerso.ipa
   ```

3. Que l'IPA n'a pas été re-zippé avec un dossier `Payload` imbriqué (ex. `Payload/Payload/...`).
4. Solutions de repli, par ordre de préférence :
   - signer l'app en **ad-hoc** avant de la zipper :

     ```bash
     APP=build/DerivedData/Build/Products/Release-iphoneos/TestPerso.app
     codesign --force --sign - "$APP"
     rm -rf build/ipa-staging && mkdir -p build/ipa-staging/Payload
     cp -R "$APP" build/ipa-staging/Payload/
     (cd build/ipa-staging && zip -qry ../../dist/TestPerso.ipa Payload)
     ```

   - exporter un IPA signé en **Development** depuis Xcode (avec ton équipe personnelle), puis
     l'installer via SideStore qui le re-signera de toute façon.

Noter le message exact pour ajuster le script.

## 7. Modifier l'app plus tard

- Sources : `app/TestPerso/ContentView.swift` et `TestPersoApp.swift`.
- Nom affiché : `CFBundleDisplayName` dans `app/TestPerso/Info.plist`.
- Bundle ID : `PRODUCT_BUNDLE_IDENTIFIER` dans `app/TestPerso.xcodeproj/project.pbxproj`
  (et `PRODUCT_NAME` / noms de fichiers si tu renommes le projet).
- Chaque `push` sur GitHub relance le build ; chaque nouvel IPA s'installe par-dessus l'ancien
  via SideStore (même bundle ID).
- Ne pas ajouter d'entitlements (push, iCloud, App Groups, HealthKit, etc.) tant que tu restes
  sur un compte Apple gratuit.
