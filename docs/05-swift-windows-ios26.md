# 05 — Coder en Swift / iOS depuis Windows (iOS 26+)

## Ce qui marche aujourd'hui (validé)

Le projet de démo **DemoPerso** (SwiftUI, Liquid Glass iOS 26) est dans un dépôt local
`C:\Users\Windows\Desktop\swiftui-demo` et sur la branche `swiftui-demo` de
`github.com/ToKaySie/testperso`.

- Workflow : `.github/workflows/demo-ios.yml`
- Runner : `macos-26` (Xcode 26.6), simulateur **iOS 26.5 / iPhone 17 Pro**
- Résultat publié dans la release `demo-latest` :
  - captures : `01-accueil.png`, `02-notes.png`, `03-reglages.png`, `04-accueil-sombre.png`
  - IPA non signé : `DemoPerso.ipa`
  - `runtime-info.txt`

Téléchargement public :

```text
https://github.com/ToKaySie/testperso/releases/download/demo-latest/DemoPerso.ipa
https://github.com/ToKaySie/testperso/releases/download/demo-latest/01-accueil.png
```

Le workflow fait tout sans Mac ni iPhone :

1. `xcodegen` génère `DemoPerso.xcodeproj` depuis `project.yml`.
2. `xcodebuild -sdk iphonesimulator` construit l'app.
3. Le runner démarre un vrai simulateur iOS 26.5 (Apple), installe l'app, lance chaque
   onglet via l'argument `-tab 0|1|2` et capture les écrans (clair + sombre).
4. `xcodebuild -sdk iphoneos` construit l'app device et l'empaquette en `.ipa` non signé
   (à signer/installer via PersoStore / `authlab`).

## Installation locale xtool + isim (en attente)

Objectif : coder et construire l'IPA localement sur Windows via WSL2, avec le visualiseur
**isim** dans une fenêtre WSLg, et **xtool** pour l'IPA.

État sur ce PC (20/12/2026) :

- Windows 11 Pro, virtualisation activée dans le BIOS (VT-x : oui).
- `VirtualMachinePlatform` et `Microsoft-Windows-Subsystem-Linux` sont activés.
- Mais le service hyperviseur ne démarre pas : `HypervisorPresent = False`,
  `wsl -d Ubuntu` renvoie `HCS_E_HYPERV_NOT_INSTALLED`.
- Pistes : redémarrer Windows (si la fonctionnalité vient d'être activée), puis en
  administrateur si besoin :
  `bcdedit /set hypervisorlaunchtype auto` ou activer `HypervisorPlatform` / `Hyper-V`.
- xtool nécessite aussi :
  - `Xcode.xip` téléchargé depuis developer.apple.com avec un Apple ID (plusieurs Go),
  - `xtool setup` (login Apple ID + 2FA ; Apple ID secondaire conseillé),
  - Swift 6.4 (xtool) et Swift 6.2.4 isolé pour isim,
  - dépendances isim : clang/lld 21+, SDL3, cairo, pango, librsvg, gdk-pixbuf, fontconfig,
    ImageMagick.

Une fois WSL2 opérationnel :

```bash
# dans WSL Ubuntu
curl -fL "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" -o ~/.local/bin/xtool
chmod +x ~/.local/bin/xtool
xtool setup

curl -fsSL https://raw.githubusercontent.com/kolabs-dev/isim/main/install.sh | bash -s -- --no-desktop
isim toolchain install
isim new DemoPerso
isim boot --os 26
```

## Notes

- isim est un simulateur iOS-compatible communautaire (implémentation partielle de
  SwiftUI/UIKit) ; pour une fidélité 100 % Apple et iOS 26+, le workflow GitHub Actions
  avec le vrai simulateur reste la référence.
- PersoStore (UIKit/CoreData/Rust/minimuxer) n'est pas compatible isim : garder iPhone/CI.
