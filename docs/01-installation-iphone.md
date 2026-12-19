# 01 — Installer SideStore et LocalDevVPN sur l'iPhone

**Objectif à la fin de ce guide** : SideStore est installé sur l'iPhone, connecté à ton Apple ID,
LocalDevVPN est connecté, et le compteur de SideStore indique **7 JOURS** après un premier refresh
manuel.

Tout se fait **une seule fois**. Ensuite, seuls la routine (doc 03) et les mises à jour d'IPA
(doc 02) comptent.

> Références officielles : [Prérequis SideStore](https://docs.sidestore.io/docs/installation/prerequisites)
> et [Guide d'installation SideStore](https://docs.sidestore.io/docs/installation/install).
> Ce guide suit ces pages (vérifiées en décembre 2026) avec les précisions pour iOS 26/27.

## 0. À noter avant de commencer

| Information | Où la trouver | Ta valeur |
|---|---|---|
| Modèle d'iPhone | Réglages > Général > Informations | |
| Version exacte d'iOS | Réglages > Général > Informations | |
| Version d'iloader utilisée | iloader (écran d'accueil / À propos) | |
| Date de l'installation | — | |

- Au moment de la rédaction, la dernière version d'iloader est **v2.4.5** (13/12/2026).
  Prends toujours la dernière version disponible.
- **iOS 27** est récent : SideStore/iloader y fonctionnent dans de nombreux cas, mais moins
  stable qu'sur iOS 18/26. En cas d'échec, voir la section 7 (variante *Nightly*).

## 1. Prérequis

- Un **iPhone avec un code (passcode) actif**, sous iOS 15.0 ou plus (ici iOS 26/27).
- Un **câble USB de données** (pas un câble de charge seule).
- Un **PC Windows 10/11** avec **iTunes** installé (version Apple : <https://apple.co/ms>) :
  iTunes fournit le pilote `usbmuxd` dont iloader a besoin pour voir l'iPhone.
- Une **connexion Wi-Fi** stable sur l'iPhone (les données mobiles ne conviennent pas).
- Ton **Apple ID et son mot de passe** (avec 2FA). Un compte gratuit suffit.
- 15 à 30 minutes.

## 2. Installer LocalDevVPN sur l'iPhone

1. Sur l'iPhone, ouvrir l'App Store et chercher **LocalDevVPN** (éditeur : *Coxson Engineering LLC*),
   ou ouvrir directement : <https://apps.apple.com/app/localdevvpn/id6755608044>.
2. Installer l'app, l'ouvrir, appuyer sur **Connect**.
3. iOS demande « Allow VPN Configurations » → **Allow**, puis saisir le code / Face ID.
4. Laisser LocalDevVPN installé. Tu le reconnecteras à l'étape 5 (après le redémarrage du Mode
   développeur).

> Ce VPN est **entièrement local** : il ne fait que renvoyer le trafic `10.7.0.x` vers l'iPhone.
> Aucun serveur distant, aucune donnée envoyée sur Internet.

## 3. Installer SideStore avec iloader (Windows)

1. Télécharger iloader **uniquement depuis une source officielle** :
   <https://iloader.app> ou <https://github.com/nab138/iloader/releases>.
   Sur Windows, prendre `iloader-windows-x64.msi` (ou `.exe`).
2. Installer puis lancer iloader. Si SmartScreen s'affiche : *Plus d'informations* >
   *Exécuter quand même* (le fichier vient du dépôt officiel).
3. Brancher l'iPhone en USB, **déverrouiller l'écran**, puis sur l'iPhone accepter
   **Faire confiance à cet ordinateur** et saisir le code.
4. Dans iloader, se connecter avec l'**Apple ID** (attention : identifiant et mot de passe sont
   sensibles à la casse). Valider la 2FA si demandée.
5. Cliquer sur **Refresh** pour faire apparaître l'iPhone, puis le sélectionner.
6. Choisir **Install SideStore (Stable)** et attendre la fin. iloader crée le certificat, signe
   SideStore, l'installe, et place automatiquement le pairing file et le certificat dans SideStore.
7. Une fois terminé : **ne pas ouvrir SideStore tout de suite**, passer à l'étape 4.

En cas d'échec sur iOS 27 : d'abord mettre à jour iloader puis réessayer. Ensuite essayer la
variante **Nightly** (ou **LiveContainer + SideStore**) proposée par iloader. Noter le message
d'erreur exact (section 7).

## 4. Sur l'iPhone : confiance au certificat + Mode développeur

1. **Réglages > Général > VPN et gestion de l'appareil**.
2. Dans la section « App de développeur », toucher l'entrée au nom de ton Apple ID, puis
   **Faire confiance à « … »** → **Autoriser et redémarrer** (ou confirmation équivalente) →
   saisir le code.
3. **Réglages > Confidentialité et sécurité** → tout en bas → **Mode développeur** → activer →
   **Redémarrer** → confirmer après le redémarrage (code).
4. Après redémarrage, vérifier que le Mode développeur est bien activé.

## 5. Sur l'iPhone : LocalDevVPN + SideStore

1. Ouvrir **LocalDevVPN** → **Connect** (si demandé : *Allow* + code). L'icône **VPN** apparaît
   dans la barre d'état.
2. Ouvrir **SideStore** → se connecter avec **le même Apple ID** que dans iloader (2FA).
3. Aller dans **My Apps** : SideStore apparaît avec un compteur **7 DAYS**.
4. Toucher le compteur **7 DAYS** à droite de SideStore pour lancer le premier refresh manuel.
   Si une alerte propose de révoquer ou créer un certificat : accepter (**Yes** / **Refresh Now**).
5. Résultat attendu : l'app revient à l'écran d'accueil avec une notification, puis SideStore est
   de nouveau utilisable en quelques secondes. Le compteur indique **7 JOURS**.

> **Ne rien installer d'autre avant ce premier refresh.** SideStore change son App Group lors de
> ce refresh ; les apps installées avec un autre group ID peuvent disparaître de la liste.

## 6. Vérifications après installation

- [ ] LocalDevVPN est connecté (icône VPN dans la barre d'état). Si LocalDevVPN propose une
      option de connexion automatique, l'activer.
- [ ] L'iPhone est en Wi-Fi.
- [ ] **Réglages > Général > Actualisation en arrière-plan** : activée, et SideStore autorisé
      (si un réglage par app est présent).
- [ ] SideStore s'ouvre, il est connecté à l'Apple ID, et *My Apps* affiche SideStore avec
      environ **7 JOURS**.
- [ ] Aucun autre VPN ni profil DNS bloquant n'est actif en même temps (un seul VPN possible).
- [ ] Le mode économie d'énergie n'est pas laissé actif en permanence.

## 7. En cas de problème

| Symptôme | Pistes |
|---|---|
| iloader ne voit pas l'iPhone | Câble de données, déverrouiller l'écran + « Faire confiance », vérifier qu'iTunes est installé, redémarrer iloader, essayer un autre port USB. |
| Connexion Apple ID refusée dans iloader | Vérifier identifiant / mot de passe (casse), valider la 2FA, mettre iloader à jour, réessayer. Ne pas utiliser de serveurs Anisette publics tiers (risque de verrouillage du compte). |
| « Failed to select device » / erreur de pairing | Cliquer sur Refresh dans iloader, rebrancher l'iPhone, redémarrer iPhone et PC ; gérer le pairing file depuis iloader. |
| SideStore s'installe mais ne s'ouvre pas | Certificat pas encore approuvé (étape 4), Mode développeur désactivé, ou première ouverture avant l'étape 5. |
| Alerte « Untrusted Developer » | Réglages > Général > VPN et gestion de l'appareil → faire confiance à l'app développeur. |
| Le refresh échoue dans SideStore | Vérifier LocalDevVPN connecté + Wi-Fi. Si le serveur Anisette de SideStore est indisponible : SideStore > Réglages > *Anisette URL* (voir la FAQ SideStore), ou réessayer plus tard. |
| Échec de l'installation *Stable* sur iOS 27 | Mettre iloader à jour, puis essayer la variante **Nightly** / **LiveContainer + SideStore** dans iloader. Si ça bloque encore : noter le message d'erreur exact. Plan B : AltStore + Mac en relais (à étudier ensemble). |
| « Connection error » / timeout | Relancer LocalDevVPN puis SideStore, vérifier le Wi-Fi, désactiver tout autre VPN. |

Liens de dépannage :

- SideStore — problèmes courants : <https://docs.sidestore.io/docs/troubleshooting/common-issues>
- SideStore — pairing file : <https://docs.sidestore.io/docs/advanced/pairing-file>
- iloader — releases et logs : <https://github.com/nab138/iloader> (logs Windows :
  `%APPDATA%\me.nabdev.iloader\logs`)

## 8. Journal d'installation

| Date | Modèle / iOS | Version iloader | Variante SideStore | Résultat | Notes |
|---|---|---|---|---|---|
| | | | Stable / Nightly / LiveContainer | | |
