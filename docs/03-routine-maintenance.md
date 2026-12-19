# 03 — Routine de maintenance (« permanence »)

**Objectif** : que TestPerso (et SideStore lui-même) ne dépasse jamais les 7 jours sans refresh,
et savoir exactement quoi faire quand quelque chose expire.

## Ce que « permanent » veut dire réellement

- Avec un Apple ID gratuit, chaque app installée par SideStore est signée pour **7 jours**.
- SideStore re-signe les apps **en arrière-plan** quand toutes ces conditions sont réunies :
  - **LocalDevVPN est connecté** (icône VPN dans la barre d'état) ;
  - l'iPhone est en **Wi-Fi** (pas de refresh en données mobiles) ;
  - l'**actualisation en arrière-plan** est activée pour SideStore ;
  - iOS décide du moment (c'est **opportuniste**, pas une heure fixe) et l'iPhone n'est pas
    en économie d'énergie prolongée.
- Conséquence : l'automatique fonctionne souvent, mais **rien ne le garantit à 100 %**. La
  routine ci-dessous (2 minutes, 2 fois par semaine) est ce qui rend le système fiable en pratique.
- Le VPN local **ne renouvelle rien** : il fournit seulement le chemin local
  (`10.7.0.0 ↔ 10.7.0.1`) grâce auquel SideStore parle aux services d'installation de l'iPhone.

## Les 3 réflexes

1. **LocalDevVPN toujours connecté.** Si tu utilises un autre VPN ou un bloqueur DNS, pense à
   revenir sur LocalDevVPN pour les refresh (un seul VPN actif à la fois).
2. **Wi-Fi activé** quand tu ouvres SideStore.
3. **SideStore 2 fois par semaine** (par exemple lundi et vendredi), même si tout va bien.

## La routine (5 minutes, lundi + vendredi)

1. Vérifier l'icône **VPN** et le **Wi-Fi**.
2. Ouvrir **SideStore** > **My Apps**.
3. Regarder les compteurs :
   - **SideStore** : ~7 JOURS ;
   - **TestPerso** : ~7 JOURS.
   - Si un compteur affiche **4 jours ou moins**, ou par simple sécurité : **Refresh All**
     (ou toucher le compteur de chaque app).
4. Attendre le retour à l'écran d'accueil + la notification, rouvrir SideStore et vérifier que
   les compteurs sont bien remontés à ~7 JOURS.
5. Ouvrir **TestPerso** : elle doit s'ouvrir, avec le compteur et la note intacts.

> Astuce : crée deux rappels récurrents sur l'iPhone (« Vérifier SideStore », lundi et vendredi
> en soirée). Tu peux aussi activer une notification de SideStore si l'app la propose.

## Suivi

| Date | Compteur SideStore | Compteur TestPerso | Action (Refresh All / rien) | Remarques |
|---|---|---|---|---|
| | | | | |
| | | | | |
| | | | | |

## À éviter

- **Désinstaller SideStore** : il faudrait repasser par iloader (Windows + USB).
- **Désinstaller TestPerso pour la « mettre à jour »** : perte de données et consommation inutile
  d'un App ID. Il suffit d'installer le nouvel IPA par-dessus via SideStore.
- Laisser LocalDevVPN déconnecté plusieurs jours **sans** ouvrir SideStore.
- Utiliser un autre VPN/DNS en permanence sans jamais faire de refresh manuel.
- Se déconnecter de l'Apple ID dans SideStore ou révoquer les certificats de développement dans
  les réglages Apple.
- Désactiver l'actualisation en arrière-plan de SideStore ou rester en mode économie d'énergie
  en continu.
- Dépasser **3 apps actives** (SideStore inclus) ou installer plus de **10 App IDs par semaine**.
- Saisir son Apple ID dans des outils ou serveurs Anisette publics non officiels (risque de
  verrouillage du compte).

## Si ça tourne mal

| Situation | Signe | Solution |
|---|---|---|
| TestPerso expirée | L'icône ne se lance plus / message « n'est plus disponible » | LocalDevVPN + Wi-Fi → ouvrir SideStore → My Apps → Refresh All (ou compteur de TestPerso). En général l'app revient **sans perte de données**. |
| SideStore expiré | SideStore ne s'ouvre plus | Réinstaller SideStore via **iloader** (Windows + USB + iTunes) avec le même Apple ID, puis LocalDevVPN + SideStore → refresh. Réinstaller ensuite TestPerso avec son IPA si elle a disparu. |
| Refresh en échec dans SideStore | Erreur de connexion, timeout, « Failed to refresh » | Vérifier LocalDevVPN connecté, Wi-Fi, absence d'autre VPN ; relancer LocalDevVPN puis SideStore ; réessayer plus tard ; accepter la création/révocation du certificat si proposée. |
| SideStore ne se connecte plus à l'Apple ID | Erreur d'authentification / Anisette | Vérifier le réseau, réessayer, mettre SideStore à jour ; dans SideStore > Réglages, changer l'*Anisette URL* en suivant la FAQ officielle. |
| Pairing file expiré | Erreurs de pairing, demande de réinitialiser le pairing | Suivre [Pairing file (SideStore)](https://docs.sidestore.io/docs/advanced/pairing-file) ou l'outil *Manage pairing file* d'iloader (USB). Cela arrive parfois après une mise à jour ou une restauration d'iOS. |
| iPhone mis à jour / restauré | Mode développeur désactivé, apps absentes | Réactiver le Mode développeur, refaire confiance au certificat, puis au besoin réinstaller via iloader et réimporter le pairing file. |
| TestPerso supprimée par erreur | Icône absente | Réinstaller `TestPerso.ipa` via SideStore ; les données locales de l'app sont perdues (compteur et note repartent de zéro). |
| Plus de place pour une app | 3 apps actives atteintes | SideStore + TestPerso = 2 places ; une seule autre app possible. Supprimer une app inutile dans SideStore. |

Liens :

- FAQ SideStore : <https://docs.sidestore.io/docs/faq>
- Problèmes courants : <https://docs.sidestore.io/docs/troubleshooting/common-issues>
- Pairing file : <https://docs.sidestore.io/docs/advanced/pairing-file>

## Quand envisager mieux

- **Compte développeur payant (99 $/an)** : certificat valable 1 an (au lieu de 7 jours), limite
  des 3 apps levée. La routine hebdomadaire devient inutile ; LocalDevVPN reste nécessaire pour
  installer/rafraîchir via SideStore.
- **Relais ordinateur toujours allumé** (type AltStore + AltServer sur le même Wi-Fi) : refresh
  automatique piloté par le PC/Mac, sans dépendre de l'arrière-plan iOS. On a un Mac (ou plus
  tard un petit outil maison sur Windows) si tu veux ce filet de sécurité.
- **Variantes communautaires** (LiveContainer + SideStore avec planification) : expérimentales,
  à réserver aux curieux ; pas nécessaires pour démarrer.

## Journal de maintenance

| Date | Action | Résultat | Notes |
|---|---|---|---|
| | | | |
