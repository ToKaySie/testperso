# 04 — Raccourcis, VPN « à la demande » et rafraîchissement automatique

**Objectif** : le tunnel WireGuard « SideStore » reste **éteint la plupart du temps** et ne s'allume que
quelques dizaines de secondes, au moment du rafraîchissement. Proton VPN (ou tout autre VPN) reste
utilisable librement le reste du temps.

Principe : l'app **Raccourcis** d'iOS possède depuis iOS 16.4 l'action native **« Définir VPN »**
(Set VPN) qui pilote une configuration VPN enregistrée sur l'iPhone — dont le tunnel WireGuard
« SideStore » — avec les opérations *Connecter* / *Déconnecter*. PersoStore expose l'action
**« Refresh All Apps »** (intent `RefreshAllAppsIntent`). On enchaîne donc :

```text
Ouvrir l'app PersoStore
Définir VPN (SideStore) → Connecter
Attendre 45 s
Refresh All Apps (PersoStore)
Attendre 2 s
Définir VPN (SideStore) → Déconnecter
```

> L'étape *Ouvrir PersoStore* d'abord initialise l'endpoint du tunnel
> (`DeviceEndpointNotInitialized` sinon en automatisation verrouillée).
> En exécution manuelle au premier plan, *Refresh All Apps* affiche alors
> l'alerte « All apps have been refreshed » : toucher **OK** pour laisser
> le raccourci se terminer (déconnexion VPN).

Le VPN n'est actif que pendant ~20–40 s.

> Prérequis : WireGuard installé avec le tunnel **SideStore** déjà importé (config exportée depuis
> PersoStore > Réglages > User Customizations > Export WireGuard Config), visible dans
> *Réglages > Général > VPN et gestion de l'appareil*. PersoStore connecté à l'Apple ID, certificat
> « iloader » actif, et TestPerso présente dans « Mes apps ».

## 1. Raccourci manuel « Refresh PersoStore »

Le nom doit être **exactement** `Refresh PersoStore` (sans accent) : c'est celui qu'ouvre le gros
bouton de PersoStore quand le VPN est éteint (`shortcuts://run-shortcut?name=Refresh%20PersoStore`).

Dans l'app **Raccourcis** → onglet **Raccourcis** → **+** :

1. Renomme le raccourci en **`Refresh PersoStore`**.
2. Ajoute les actions dans l'ordre :
   - **Ouvrir l'app** → **PersoStore** (initialise l'endpoint du tunnel) ;
   - **Définir VPN** → champ *VPN* : **SideStore** → *Opération* : **Connecter** ;
   - **Attendre** : **45** secondes (5 s suffisent iPhone éveillé, mais pas après
     une nuit verrouillée : le tunnel met plus longtemps à monter) ;
   - **Refresh All Apps** (chercher « Refresh All Apps » ou « PersoStore » dans les actions) ;
   - **Attendre** : **2** secondes ;
   - **Définir VPN** → *VPN* : **SideStore** → *Opération* : **Déconnecter**.
3. **Important** : sur l'action **Refresh All Apps**, touche le chevron bleu **>** puis désactive
   **« Afficher lors de l'exécution »**. Sinon l'alerte « All apps have been refreshed. » attend un
   *OK* et bloque les actions suivantes (le VPN reste alors connecté).
4. Teste-le une fois avec le tunnel WireGuard éteint : il doit se connecter, rafraîchir, puis se
   déconnecter (l'icône VPN apparaît puis disparaît), sans aucune confirmation.

Déclenchements pratiques : **Siri** (« Dis Siri, Refresh PersoStore »), **icône sur l'écran
d'accueil**, ou **dos de l'iPhone** (*Réglages > Accessibilité > Toucher > Dos de l'iPhone* →
double/triple tap → raccourci).

## 2. Automatisation invisible (03:30 chaque jour)

Automatisation déjà configurée sur l'iPhone : **03:30, chaque jour → Refresh PersoStore**, avec
**Exécuter immédiatement** et **Me prévenir lors de l'exécution** désactivé. Le VPN s'allume ~10 s
puis s'éteint tout seul, sans notification.

Pour la recréer ou la modifier : **Raccourcis** → onglet **Automatisation** → **+** →
**Heure de la journée** :

1. Choisis une heure où l'iPhone est branché / en charge (ex. **03:30**).
2. Répétition : **Tous les jours** (ou **Toutes les semaines** pour 2×/semaine).
3. Choisis **Exécuter immédiatement** (sans confirmation) et laisse **Me prévenir lors de
   l'exécution** désactivé.
4. Sur l'écran des actions, choisis simplement le raccourci **Refresh PersoStore** (section
   *Mes raccourcis*) — ou ajoute les 5 mêmes actions que le raccourci manuel.
5. Termine.

L'automatisation tourne ensuite toute seule, sans intervention, et coupe le VPN à la fin.

## 3. Comportement du gros bouton PersoStore

- **Tunnel WireGuard actif** → rafraîchissement direct dans l'app (bouton « ACTIVÉ »).
- **Tunnel éteint** (cas normal) → le bouton ouvre le raccourci **« Refresh PersoStore »** via
  `shortcuts://run-shortcut?name=Refresh%20PersoStore` ; au retour dans PersoStore, les dates de
  signature sont rechargées et le statut affiche « Rafraîchissement terminé ✅ ».
- **« Mettre en pause »** (petit lien sous le bouton) : passe l'app en veille (les apps restent
  installées jusqu'à leur expiration).
- Tant que le tunnel est éteint, l'écran affiche « VPN local en veille (normal) » et rappelle les
  5 actions du raccourci.

## 4. Dépannage

| Symptôme | Cause / solution |
|---|---|
| « Impossible d'ouvrir le raccourci Refresh PersoStore » | Le raccourci n'existe pas (ou nom différent) : le créer avec le nom exact ci-dessus. |
| Installation via URL/Files dans PersoStore qui s'arrête sans erreur visible | Log PersoStore : `noConnection(reason: "No wifi interface satisfied")` — l'installateur exige une **interface Wi-Fi associée** (pas seulement le tunnel VPN) : connecter l'iPhone à un réseau Wi-Fi (ex. Livebox) et activer le tunnel SideStore, puis relancer l'installation. |
| Le raccourci échoue à « Refresh All Apps » | Session Apple expirée / 2FA demandée / rate-limit 503. Ouvrir PersoStore et appuyer sur le bouton après une pause ; reconnecter l'Apple ID si demandé. |
| Le raccourci échoue à « Refresh All Apps » avec `ProfileInstall:` | Corrigé dans le build `0d9c6cd` (re-amorçage du handshake WireGuard/EMProxy quand l'app est réveillée en arrière-plan). Mettre à jour PersoStore si l'erreur réapparaît. |
| L'alerte « All apps have been refreshed. » reste affichée et le VPN ne se coupe pas | Désactiver **Afficher lors de l'exécution** sur l'action *Refresh All Apps* (chevron bleu **>**). |
| Le VPN reste connecté après l'automatisation | L'action *Déconnecter* n'a pas été atteinte (erreur avant, ou alerte bloquante). Couper le tunnel dans WireGuard ou via *Réglages > VPN*. |
| « No utun interface detected — LocalDevVPN is not connected » à 03:30 | Le tunnel WireGuard n'était pas encore monté quand *Refresh All Apps* a démarré (5 s trop courtes, iPhone verrouillé). Passer l'attente après *Connecter* à **45 secondes** (corrigé dans le raccourci le 21/12/2026). LocalDevVPN n'apparaît pas dans le sélecteur *Définir VPN* : rien à ajouter de ce côté. |
| « DeviceEndpointNotInitialized … tunnel peer IP is not yet reachable » | Interface tunnel montée mais endpoint PersoStore pas encore joignable (15 s, puis 45 s d'attente ne suffisaient pas en verrouillé : l'app PersoStore doit démarrer pour initialiser son endpoint). Correctif du 21/12/2026 : 1ʳᵉ action **Ouvrir l'app PersoStore**, puis attente 45 s. Vérifié en *Play* (Bibliothèque) : PersoStore s'ouvre, refresh OK (expiration repoussée) ; l'alerte « All apps have been refreshed » attend un **OK** en mode manuel. Reste à confirmer au run de 03:30. |
| Proton VPN actif à l'heure de l'automatisation | « Connecter SideStore » remplace Proton VPN, puis « Déconnecter » laisse sans VPN. Choisir une heure sans Proton VPN actif. |
| L'automatisation ne tourne pas iPhone verrouillé | Vérifier *Exécuter immédiatement* ; tester avec un créneau à +2 min. Si l'intent dépasse 27 s, iOS peut demander le premier plan : garder l'heure où l'iPhone est en charge et déverrouillé si possible. |
| « Délai dépassé » dans l'app | Le pipeline n'a pas répondu en 180 s (souvent Apple 503). Attendre 10–30 min avant de réessayer. |
| Le VPN local est resté bloqué / logs anormalement gros | Le build PersoStore plafonne chaque fichier de log à 5 Mo et ne démarre EMProxy qu'une fois ; mettre à jour vers le dernier build. |
