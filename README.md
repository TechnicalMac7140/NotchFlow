# NotchFlow

Une app macOS qui ajoute une île dynamique en haut de l'écran, dans l'esprit d'Alcove et de Canapé.

Sur un Mac avec encoche, l'île épouse l'encoche. Sur un écran sans encoche, elle prend sa place au centre du haut de l'écran. Pendant la musique, la pochette et une onde animée apparaissent. Passez la souris sur l'île : un panneau noir s'ouvre sous la barre de menus.

Le code est écrit de zéro : aucun code d'Alcove ni de Canapé n'est utilisé.

## Télécharger

Téléchargez `NotchFlow-1.0.dmg` dans la [dernière version](https://github.com/TechnicalMac7140/NotchFlow/releases/latest), ouvrez le fichier, puis glissez NotchFlow dans Applications. Xcode n'est pas nécessaire.

L'app n'est pas signée par un compte développeur Apple. Au premier lancement, macOS peut la bloquer. Ouvrez **Réglages Système → Confidentialité et sécurité**, puis cliquez sur **Ouvrir quand même**. Ou dans le Terminal :

```bash
xattr -dr com.apple.quarantine /Applications/NotchFlow.app
```

## Ce que fait l'app

### L'île fermée

- **Musique** : pochette à gauche, onde animée à droite.
- **Volume** : quand vous changez le son, un HUD apparaît dans l'île (haut-parleur, barre, pourcentage) comme dans Alcove. Il disparaît après 1,6 s.
- **Charge** : quand vous branchez le chargeur, l'île s'élargit et montre un éclair vert, une jauge et le niveau de batterie. L'alerte disparaît après 2 s.
- **Batterie faible ou pleine** : à 20 % puis à 10 %, la même alerte passe en orange. À 100 %, elle montre une batterie pleine en vert. Chaque seuil ne s'affiche qu'une fois par cycle de charge.
- **Notifications** : quand une bannière macOS arrive, l'île grandit vers le bas pendant 5 s et montre le titre et le texte. Si le panneau est ouvert, le même bandeau apparaît en bas du panneau. Il faut autoriser l'accès Accessibilité (voir plus bas).
- Au repos, une petite onde grise discrète.

### Le panneau ouvert

Trois pages, comme les widgets d'Alcove. Balayez à deux doigts sur le panneau, ou cliquez sur les points en bas, pour changer de page.

1. **Duo** : pochette, titre, artiste, progression, boutons et onde à gauche ; heure, date, prochain rendez-vous et batterie à droite. C'est la page d'ouverture quand la musique joue.
2. **Musique** (style Canapé) : grande pochette avec un halo de ses couleurs, titre en gras, contrôles ronds, onde large. La pochette respire doucement et ses couleurs bougent en fond du panneau. Sous le titre, les paroles synchronisées défilent. Faites glisser la barre pour avancer dans le morceau, cliquez sur le cœur pour aimer un titre de Musique, et choisissez la sortie audio (AirPods, écran) avec le bouton AirPlay.
3. **Calendrier** (style Alcove) : mois en cours avec aujourd'hui en blanc et un point sur les jours qui ont un rendez-vous ; la liste des rendez-vous du jour à droite. C'est la page d'ouverture quand rien ne joue.

Le panneau se ferme seul quand la souris le quitte.

## Configuration requise

- macOS 14 (Sonoma) ou plus récent.
- Un écran avec ou sans encoche. Sans encoche, l'app dessine une petite forme noire au centre du haut de l'écran.
- Xcode 15 ou plus récent, pour construire l'app. L'app téléchargée n'en a pas besoin. Les outils en ligne de commande seuls ne suffisent pas : les macros SwiftUI viennent d'Xcode.

## Construire et lancer

### Avec Xcode

1. Ouvrez `NotchFlow.xcodeproj`.
2. Choisissez le schéma **NotchFlow** (déjà sélectionné).
3. Appuyez sur **Cmd+R**.

Le projet compile les sources de `Sources/NotchFlow` et utilise `Resources/Info.plist`. La signature est « Sign to Run Locally » : aucun compte développeur n'est nécessaire.

### Avec le script

```bash
./Scripts/build-app.sh
open NotchFlow.app
```

Si le script n'est pas exécutable :

```bash
chmod +x Scripts/build-app.sh
```

Pour le développement, sans bundle :

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift run
```

La ligne `DEVELOPER_DIR` est nécessaire : les macros SwiftUI des vues viennent d'Xcode, pas des seuls outils en ligne de commande. Le script `build-app.sh` la pose tout seul.

Le calendrier reste alors désactivé (EventKit demande un vrai bundle).

## Autorisations

Au premier lancement, macOS demande :

1. **Automatisation** pour contrôler Spotify ou Musique. Acceptez.
2. **Calendrier** pour lire les rendez-vous.
3. **Accessibilité** pour lire les notifications affichées. Au premier lancement, macOS pose la question. Si vous refusez, ouvrez le menu de l'icône NotchFlow et cliquez sur **Notifications dans l'île**.

Si vous refusez, le reste de l'app continue de fonctionner. Le volume, la batterie et le calendrier ne dépendent pas de l'Accessibilité.

Après une recompilation, macOS peut redemander l'autorisation d'automatisation : la signature ad hoc change à chaque build.

Il arrive que l'Accessibilité reste cochée dans Réglages Système mais que l'app ne voie plus l'autorisation : l'entrée pointe vers l'ancienne signature. Dans ce cas, dans le Terminal :

```bash
tccutil reset Accessibility com.notchflow.app
```

Relancez ensuite NotchFlow et acceptez la nouvelle demande.

## Vérifications

Les contrôles de l'alerte batterie et du lecteur de paroles sont dans `Tests/NotchFlowTests` :

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
```

Dans Xcode, **Cmd+U** lance les mêmes 15 vérifications avec le schéma NotchFlow. L'app sert alors d'hôte de test et ne démarre pas l'île.

15 vérifications : 9 pour `PowerAlert` (charge, seuils de 20 % et 10 %, batterie pleine, silence au lancement) et 6 pour `LyricsParser` (horodatages, métadonnées, tri, lignes invalides).

## Structure

```
NotchFlow.xcodeproj           projet Xcode (Cmd+R)
Sources/NotchFlow/
  main.swift                  point d'entrée (app sans icône dans le Dock)
  AppDelegate.swift           icône de la barre de menus
  Panel/
    PanelState.swift          état partagé (ouvert / fermé, page, taille de l'encoche)
    NotchPanel.swift          panneau flottant au-dessus de la barre de menus
    NotchPanelController.swift  position, survol, gestes, ouverture et fermeture
  Views/
    NotchRootView.swift       île, alertes, pages Duo et Musique, paroles
    CalendarPage.swift        page calendrier (mois + rendez-vous du jour)
    PlayerCard.swift          pochette, progression, boutons, onde
    InfoColumn.swift          horloge, date, agenda, batterie
    ArtworkBackdrop.swift     fond animé avec les couleurs de la pochette
    IslandShape.swift         Forme noire arrondie en bas
    Theme.swift               couleurs et tailles
  Services/
    NowPlayingModel.swift     lecture via AppleScript
    SystemModel.swift         batterie (IOKit) et calendrier (EventKit)
    VolumeMonitor.swift       volume de sortie (CoreAudio) et HUD
    PowerAlert.swift          charge, batterie faible et batterie pleine
    NotificationMonitor.swift bannières macOS via l'API Accessibilité
    LyricsParser.swift        lecture du format LRC
    LyricsService.swift       paroles synchronisées (lrclib.net)
Resources/Info.plist          bundle de l'app
Resources/AppIcon.icns        icône de l'app
Scripts/build-app.sh          compilation + bundle .app
Tests/NotchFlowTests/         vérifications batterie et paroles
```

## Personnaliser

- Taille du panneau et rayon des coins : `Sources/NotchFlow/Views/Theme.swift`.
- Pages et gestes : `PanelState.Mode`, `NotchPanelController.handleGesture`.
- Cadence des mises à jour : `NowPlayingModel` (2 s), `SystemModel` (30 s), HUD de volume (1,6 s), alerte de charge (2 s).
- Largeur de l'île sans encoche : `Theme.notchlessIdleWidth` et `Theme.notchlessLiveWidth`.
- Seuils de batterie faible : `PowerAlert.lowThresholds` (20 et 10).
- Durée de l'alerte de notification : `NotificationMonitor.visibleSeconds` (5 s).

## Limites connues

- La pochette vient de Spotify (URL) ou de Musique (l'app exporte la pochette de la piste dans un fichier temporaire).
- Le cœur (favori) marche avec Musique seulement : Spotify expose son étoile en lecture seule, donc le cœur y reste grisé.
- Les notifications passent par l'API Accessibilité. Après une recompilation, macOS peut redemander l'autorisation. Une seule bannière est affichée à la fois.
- Les paroles viennent de lrclib.net : elles peuvent manquer ou être décalées. Sans réseau, le titre et l'album restent affichés.
- Le menu de sortie audio liste les périphériques du Mac. Il ne change pas le mode des AirPods (réduction de bruit).
- Pas de HUD de luminosité, pas de dépôt de fichiers (shelf).
- Le HUD de volume dépend du périphérique de sortie : certains écrans et cartes USB n'exposent pas de volume réglable.
- Avec un écran externe, le volume passe souvent par l'écran lui-même : le HUD peut alors ne rien afficher.

## Dépôt

Le code est sur GitHub : https://github.com/TechnicalMac7140/NotchFlow (dépôt privé).
