# TestPerso — garder une app perso vivante sur iPhone (méthode SideStore)

Ce dépôt contient tout ce qu'il faut pour :

1. installer **SideStore** sur l'iPhone avec un Apple ID gratuit (une seule fois, depuis Windows) ;
2. construire une petite app SwiftUI de test, **TestPerso**, en `.ipa` non signé ;
3. l'installer puis la laisser se **re-signer automatiquement** avant l'expiration des 7 jours, grâce à **LocalDevVPN** (le « VPN local » de SideStore).

> **À retenir** : le VPN local ne renouvelle rien à lui seul. Il ouvre le tuyau local
> (`10.7.0.0 ↔ 10.7.0.1`) qui permet à SideStore de parler aux services d'installation de
> l'iPhone. C'est **SideStore** qui re-signe l'app en arrière-plan, quand **LocalDevVPN est
> connecté** et que l'iPhone est **en Wi-Fi**.

## Comment ça marche

```text
Windows + iloader ──(USB, une seule fois)──▶ SideStore installé sur l'iPhone
                                                    │
app/ (SwiftUI) ──▶ GitHub Actions (macOS) ──▶ dist/TestPerso.ipa (non signé)
                                                    │ Fichiers / AirDrop / serveur local
                                                    ▼
LocalDevVPN (loopback local) ◀──▶ SideStore : signe avec ton Apple ID,
                                   installe, puis re-signe avant les 7 jours
```

- **iloader** (Windows) : installe SideStore, crée le pairing file et le place dans SideStore.
- **LocalDevVPN** (App Store, gratuit) : crée la configuration VPN locale utilisée par SideStore.
  Aucun trafic ne part vers Internet ; il ne peut y avoir qu'un seul VPN actif à la fois.
- **SideStore** : se connecte à ton Apple ID, crée le certificat de développement et le profil
  de provisionnement (7 jours), re-signe l'IPA et l'installe via les services locaux d'iOS.
- **GitHub Actions** : compile le projet Xcode sur un runner macOS et publie `TestPerso.ipa`
  en artefact. Le projet peut aussi être compilé en local sur un Mac avec Xcode.

## Contenu du dépôt

```text
.
├─ README.md
├─ .gitattributes                 # fins de ligne LF (script compatible macOS)
├─ docs/
│  ├─ 01-installation-iphone.md   # iloader, SideStore, LocalDevVPN, premier refresh
│  ├─ 02-build-ipa.md             # build GitHub Actions ou Mac, transfert, installation
│  └─ 03-routine-maintenance.md   # routine 2x/semaine, dépannage, récupération
│  └─ 04-raccourcis-vpn-auto.md   # raccourci Refresh PersoStore + automatisation + VPN en veille
├─ app/
│  ├─ TestPerso.xcodeproj/        # projet Xcode (ouvrable sur Mac)
│  └─ TestPerso/                  # sources SwiftUI, Info.plist, Assets (icône « 7 JOURS »)
├─ scripts/
│  └─ build_ipa.sh                # xcodebuild non signé → Payload/ → dist/TestPerso.ipa
└─ .github/workflows/build-ipa.yml  # runner macOS → artefact TestPerso-ipa
```

## Démarrage rapide

- [ ] **1. Installer SideStore** — suivre [docs/01-installation-iphone.md](docs/01-installation-iphone.md)
      (Windows + iPhone, ~15 min, câble USB nécessaire).
- [ ] **2. Construire l'IPA** — suivre [docs/02-build-ipa.md](docs/02-build-ipa.md) :
      pousser le dépôt sur GitHub et télécharger l'artefact `TestPerso-ipa`, ou lancer
      `bash scripts/build_ipa.sh` sur le Mac.
- [ ] **3. Installer l'app** — LocalDevVPN connecté + Wi-Fi → SideStore > *My Apps* > **+** >
      choisir `TestPerso.ipa`.
- [ ] **4. Prendre la routine** — suivre [docs/03-routine-maintenance.md](docs/03-routine-maintenance.md) :
      LocalDevVPN toujours connecté, ouvrir SideStore 2 fois par semaine, vérifier les compteurs.

## L'app TestPerso

Petite app SwiftUI volontairement minimale (aucun entitlement, aucune dépendance) :

- un **compteur persistant** (`+` / `−` / réinitialiser), stocké dans `UserDefaults` ;
- une **note persistante** (champ texte) ;
- les **informations** : version, build, version d'iOS, date et heure en direct ;
- un rappel de la routine de signature en bas d'écran.

Elle sert à vérifier toute la chaîne : installation, lancement, **refresh** (le compteur et la
note doivent survivre) et **mise à jour** (même bundle ID, nouvelle version).

## Limites d'un compte Apple gratuit (à connaître)

| Limite | Conséquence |
|---|---|
| Signature valable **7 jours** | Il faut un refresh réussi au moins une fois par semaine. |
| **3 apps max** (SideStore compris) | SideStore + TestPerso = 2 places ; il en reste 1. |
| **10 App IDs par semaine** | Éviter de réinstaller 10 apps différentes en boucle. |
| Pas de push distant, iCloud, extensions réseau, etc. | L'app doit rester simple (c'est le cas de TestPerso). |
| LocalDevVPN doit être le **seul VPN actif** | Un VPN de confidentialité ou un bloqueur DNS empêche le refresh. |
| Refresh **en Wi-Fi uniquement** | Pas de refresh en données cellulaires. |
| L'arrière-plan est **opportuniste** | iOS décide du moment ; la routine 2×/semaine est la vraie garantie. |
| SideStore expiré (> 7 jours sans refresh) | Réinstallation via iloader (Windows + USB). |

## Liens utiles

- Documentation SideStore : <https://docs.sidestore.io/docs/installation/prerequisites>
- iloader (site officiel) : <https://iloader.app> — versions : <https://github.com/nab138/iloader/releases>
- LocalDevVPN (App Store) : <https://apps.apple.com/app/localdevvpn/id6755608044>
- FAQ SideStore : <https://docs.sidestore.io/docs/faq>
- Dépannage SideStore : <https://docs.sidestore.io/docs/troubleshooting/common-issues>
