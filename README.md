# NotchTide

Une île dynamique en haut de l'écran du Mac, dans l'esprit d'Alcove et de Canapé.

Sur un Mac avec encoche, l'île épouse l'encoche. Sur un écran sans encoche, une pilule noire flottante prend sa place au centre du haut de l'écran. Pendant la musique, la pochette et une onde animée apparaissent. Passez la souris sur l'île : un panneau noir s'ouvre sous la barre de menus.

Le code est écrit de zéro : aucun code d'Alcove ni de Canapé n'est utilisé.

> **Nouveau nom.** Le projet s'appelle maintenant **NotchTide**. Le code, le bundle `com.notchflow.app`, l'app installée `NotchFlow.app` et les fichiers `.dmg` gardent encore l'ancien nom jusqu'à la prochaine version.

La version 3.0 est une pré-version : elle ajoute l'île par écran (expérimental), un décalage des paroles gardé par morceau et une recherche de paroles plus fiable pour Apple Music et Spotify. La 2.0 reste la version stable.

## Contact

Pour me contacter : **Technicalmac.Github.911@outlook.com**. Écrivez-moi pour demander une fonctionnalité ou signaler un bug.

## Télécharger

Téléchargez `NotchFlow-2.0.dmg` dans la [page des versions](https://github.com/TechnicalMac7140/NotchTide/releases) : c'est la version stable. La 3.0 est une pré-version (`NotchFlow-3.0.dmg`). Ouvrez le fichier, puis glissez l'app dans Applications. Xcode n'est pas nécessaire.

L'app n'est pas signée par un compte développeur Apple. Au premier lancement, macOS peut la bloquer. Ouvrez **Réglages Système → Confidentialité et sécurité**, puis cliquez sur **Ouvrir quand même**. Ou dans le Terminal :

```bash
xattr -dr com.apple.quarantine /Applications/NotchFlow.app
```

## Ce que fait l'app

### L'île fermée

- **Musique** : pochette à gauche, onde animée à droite.
- **Volume** : un HUD apparaît dans l'île quand vous changez le son (haut-parleur, barre, pourcentage). Il disparaît après 1,6 s.
- **Charge** : quand vous branchez le chargeur, l'île s'élargit et montre un éclair vert, une jauge et le niveau de batterie. L'alerte disparaît après 2 s.
- **Batterie faible ou pleine** : alerte orange à 20 % puis à 10 %. À 100 %, une batterie pleine en vert.
- **Notifications** : quand une bannière macOS arrive, l'île grandit vers le bas pendant 5 s et montre le titre et le texte. Il faut autoriser l'Accessibilité.
- Au repos, une petite onde grise discrète.

### Le panneau ouvert

Cinq pages. Balayez à deux doigts sur le panneau, ou cliquez sur les points en bas, pour changer de page.

1. **Duo** : pochette, titre, artiste, progression, boutons et onde à gauche ; heure, date, prochain rendez-vous et batterie à droite.
2. **Musique** : grande pochette, titre, contrôles, onde large, paroles synchronisées (Spotify et Musique), décalage des paroles avec − et +, sortie audio AirPlay. Le cœur (favori) marche avec Musique seulement.
3. **Calendrier** : mois en cours, aujourd'hui en blanc, un point sur les jours avec un rendez-vous, et la liste du jour.
4. **Minuteur** : 1, 5, 10 ou 25 minutes, avec départ, pause et remise à zéro. Le compte continue quand le panneau est fermé.
5. **Dépôt** : glissez des fichiers sur le panneau pour les garder sous la main.

Le panneau se ferme seul quand la souris le quitte, et revient sur la même page à la prochaine ouverture.

## Configuration requise

- macOS 14 (Sonoma) ou plus récent.
- Un ou plusieurs écrans. Avec ou sans encoche.
- Xcode 15 ou plus récent pour construire l'app. L'app téléchargée n'en a pas besoin.

## Construire et lancer

### Avec Xcode

1. Ouvrez `NotchFlow.xcodeproj`.
2. Choisissez le schéma **NotchFlow** (déjà sélectionné).
3. Appuyez sur **Cmd+R**.

La signature est « Sign to Run Locally » : aucun compte développeur n'est nécessaire.

### Avec le script

```bash
./Scripts/build-app.sh
open NotchFlow.app
```

Si le script n'est pas exécutable : `chmod +x Scripts/build-app.sh`.

Pour le développement, sans bundle :

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift run
```

Le calendrier reste alors désactivé (EventKit demande un vrai bundle).

## Autorisations

Au premier lancement, macOS demande :

1. **Automatisation** pour contrôler Spotify ou Musique.
2. **Calendrier** pour lire les rendez-vous.
3. **Accessibilité** pour lire les notifications affichées.

Si vous refusez, le reste de l'app continue de fonctionner. Après une recompilation, macOS peut redemander l'autorisation d'automatisation : la signature ad hoc change à chaque build.

Si l'Accessibilité reste cochée mais que l'app ne voit plus l'autorisation :

```bash
tccutil reset Accessibility com.notchflow.app
```

Relancez ensuite l'app et acceptez la nouvelle demande.

## Réglages

Menu de l'icône → **Réglages…** (ou Cmd+,), ou l'engrenage en bas à droite du panneau.

- **Lancer au démarrage** : l'app démarre avec la session.
- **Taille de l'île** : petite, normale ou grande.
- **Écrans** : « Un seul écran » (par défaut) ou « Tous les écrans » (expérimental).
- **Pages** : activez ou masquez chaque page.
- **Mises à jour** : vérifie la dernière version sur GitHub, au lancement (une fois par jour) ou à la demande.

## Lecteurs

Spotify et Musique passent par AppleScript : l'app garde le cœur, la sortie audio et la barre de progression. Safari (YouTube), Podcasts, VLC et les autres lecteurs passent par la session « Lecture en cours » de macOS : titre, artiste, pochette, lecture, pause, suivant et précédent. La progression reste en lecture seule.

## Vérifications

Les contrôles sont dans `Tests/NotchFlowTests` :

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
```

44 vérifications : batterie, paroles, pages, minuteur, écrans et décalage des paroles.

## Intégration continue

`.github/workflows/ci.yml` lance à chaque envoi, sur GitHub Actions : les 44 vérifications (`xcodebuild test`) et la compilation Release.

## Structure

```
NotchFlow.xcodeproj           projet Xcode (Cmd+R)
Sources/NotchFlow/            sources de l'app
  main.swift                  point d'entrée
  AppDelegate.swift           icône de la barre de menus
  Panel/                      état, panneau, position, gestes
  Views/                      île, pages, réglages
  Services/                   musique, batterie, calendrier, paroles, notifications
Resources/Info.plist          bundle de l'app
Resources/AppIcon.icns        icône de l'app
Scripts/build-app.sh          compilation + bundle .app
Tests/NotchFlowTests/         vérifications
```

## Personnaliser

- Taille du panneau et rayon des coins : `Sources/NotchFlow/Views/Theme.swift`.
- Pages et gestes : `PanelState.Mode`, `NotchPanelController.handleGesture`.
- Seuils de batterie faible : `PowerAlert.lowThresholds` (20 et 10).
- Durée de l'alerte de notification : `NotificationMonitor.visibleSeconds` (5 s).
- Durées du minuteur : `TimerModel.presets`.
- Décalage des paroles : boutons − et + sur la page Musique (0,25 s, ±10 s).

## Limites connues

- Le cœur (favori) marche avec Musique seulement.
- Les notifications passent par l'API Accessibilité. Une seule bannière est affichée à la fois.
- Les paroles viennent de lrclib.net : elles peuvent manquer ou être décalées.
- Apple Music ne donne pas ses paroles aux autres apps.
- La session « Lecture en cours » de macOS est une API non documentée : elle peut changer avec une mise à jour.
- L'app n'installe pas ses mises à jour elle-même. Les bêta comptent aussi, donc la 3.0 est proposée.
- Le minuteur ne joue pas de son : le panneau affiche « Terminé ».
- Le dépôt garde un lien vers le fichier. Si le fichier est déplacé ou supprimé, le lien ne marche plus.
- Pas de HUD de luminosité.

## Dépôt

Le code est sur GitHub : https://github.com/TechnicalMac7140/NotchTide (dépôt public).

Les versions : https://github.com/TechnicalMac7140/NotchTide/releases

Les fichiers `.dmg` gardent le nom NotchFlow jusqu'à la prochaine version.
