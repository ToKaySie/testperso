# authlab — labo PC (auth Apple ID + installation USB)

Outil Rust qui valide depuis le PC la **même mécanique d'authentification Apple** qu'iloader 2.4.5
(`isideload` 0.6.4 + `idevice`) : login Apple ID, 2FA, anisette v3 (identité moderne
`<MacBookPro17,1> <Mac OS X;27.2.1;26B131> …` / `akd/1.0 CFNetwork/3896.200.61 Darwin/27.2.0`),
puis signature et installation d'un IPA par USB.

Il sert à :
1. vérifier que le login Apple passe **depuis le PC** (réseau différent de l'iPhone) avant de
   toucher à l'iPhone ;
2. servir d'installeur / rafraîchisseur PC de secours.

## Sécurité

- Les identifiants sont lus dans `lab/authlab/.env`, **ignoré par git** (`.gitignore`).
- **Ne partagez jamais le contenu de `.env`** (ni dans le chat, ni dans une issue).
- `authlab` n'affiche que l'Apple ID masqué (`n***t@icloud.com`) ; le mot de passe et le code
  2FA ne sont jamais journalisés.
- Le code 2FA est saisi dans une fenêtre Windows locale ouverte par l'outil (ou, à défaut, dans
  `lab/authlab/2fa.txt` qui est supprimé dès sa lecture).
- L'état anisette d'authlab est stocké dans le gestionnaire d'identifiants Windows sous le
  service `persostore-authlab`. Pour la signature, `authlab` réutilise le stockage `iloader`
  (même clé privée et même certificat que ceux créés par iloader 2.4.5) : aucun nouveau
  certificat n'est demandé à Apple (compte gratuit limité à 2 certificats).

## Mise en place

1. Copier le modèle puis éditer **vous-même** le fichier `.env` :

   ```powershell
   cd C:\Users\Windows\Desktop\ios\lab\authlab
   Copy-Item .env.example .env
   notepad .env
   ```

   Renseigner `APPLE_ID` et `APPLE_PASSWORD`. Options : `ANISETTE_SERVER` (défaut
   `https://ani.iloader.app`), `AUTHLAB_2FA_FILE=1` pour éviter la fenêtre de saisie.

2. Compiler (Rust stable, toolchain MSVC) :

   ```powershell
   cargo build --release
   ```

## Utilisation

```powershell
# 1) Valider le login Apple ID + 2FA et lister l'équipe de développement
.\target\release\authlab.exe login

# 2) Signer et installer un IPA sur l'iPhone branché en USB
.\target\release\authlab.exe install ..\..\dist\TestPerso.ipa
```

- `login` : une seule tentative ; en cas de `503` côté Apple, ne pas boucler — attendre et
  réessayer plus tard (rate-limit).
- `install` : refait un login (comme iloader), puis crée/réutilise le certificat, enregistre
  l'appareil, signe l'IPA et l'installe par USB. `MaxCertsBehavior::Error` : ne révoque aucun
  certificat existant.

## Notes techniques

- `isideload` 0.6.4 (MIT) : <https://github.com/nab138/isideload> — même bibliothèque qu'iloader.
- `idevice` 0.1.68 (feature `usbmuxd`) : <https://github.com/jkcoxson/idevice>.
- Serveur anisette par défaut d'isideload : `https://ani.iloader.app`.
- Le stockage `persostore-authlab` est séparé de celui d'iloader (`iloader`) : aucun état partagé.
