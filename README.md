# NotchFlow

Une app macOS qui ajoute une île dynamique en haut de l'écran, dans l'esprit d'Alcove et de Canapé.

Sur un Mac avec encoche, l'île épouse l'encoche. Sur un écran sans encoche, une pilule flottante prend sa place au centre du haut de l'écran. Par défaut, l'île apparaît sur l'écran avec encoche ; les Réglages permettent de l'afficher sur **tous les écrans** (expérimental). Pendant la musique, la pochette et une onde animée apparaissent. Passez la souris sur l'île : un panneau noir s'ouvre sous la barre de menus.

Le code est écrit de zéro : aucun code d'Alcove ni de Canapé n'est utilisé.

La version 3.0 est une **pré-version** : elle ajoute l'île par écran (expérimental), un décalage des paroles gardé par morceau et une recherche de paroles plus fiable pour Apple Music et Spotify. La 2.0 reste la version stable.

## Contact

Pour me contacter, écrivez à **Technicalmac.Github.911@outlook.com**.

Écrivez-moi pour demander une fonctionnalité ou pour signaler un bug.

## Télécharger

Téléchargez `NotchFlow-2.0.dmg` dans la [page des versions](https://github.com/TechnicalMac7140/NotchFlow/releases) : c'est la version stable. La 3.0 est une pré-version, marquée « Pre-release » sur la même page (`NotchFlow-3.0.dmg`). Ouvrez le fichier, puis glissez NotchFlow dans Applications. Xcode n'est pas nécessaire.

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

Cinq pages, comme les widgets d'Alcove. Balayez à deux doigts sur le panneau, ou cliquez sur les points en bas, pour changer de page.

1. **Duo** : pochette, titre, artiste, progression, boutons et onde à gauche ; heure, date, prochain rendez-vous et batterie à droite. C'est la page d'ouverture quand la musique joue.
2. **Musique** (style Canapé) : grande pochette avec un halo de ses couleurs, titre en gras, contrôles ronds, onde large. La pochette respire doucement et ses couleurs bougent en fond du panneau. Sous le titre, les paroles synchronisées défilent, pour Spotify comme pour Musique ; les boutons **−** et **+** les décalent de 0,25 s quand le fichier est en avance ou en retard. Les paroles restent disponibles hors ligne après une première écoute. Faites glisser la barre pour avancer dans le morceau, cliquez sur le cœur pour aimer un titre de Musique, et choisissez la sortie audio (AirPods, écran) avec le bouton AirPlay.
3. **Calendrier** (style Alcove) : mois en cours avec aujourd'hui en blanc et un point sur les jours qui ont un rendez-vous ; la liste des rendez-vous du jour à droite. C'est la page d'ouverture quand rien ne joue.
4. **Minuteur** : 1, 5, 10 ou 25 minutes, avec départ, pause et remise à zéro. Le compte à rebours continue quand le panneau est fermé.
5. **Dépôt** : glissez des fichiers sur le panneau pour les garder sous la main. Cliquez pour ouvrir, glissez pour les sortir. L'app garde un lien vers le fichier, sans le déplacer.

Le panneau se ferme seul quand la souris le quitte, et revient sur la **même page** à la prochaine ouverture.

## Configuration requise

- macOS 14 (Sonoma) ou plus récent.
- Un ou plusieurs écrans. Sans encoche, l'app dessine une pilule noire flottante au centre du haut de l'écran. Les Réglages choisissent « Un seul écran » (par défaut) ou « Tous les écrans » (expérimental).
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

## Réglages

Menu de l'icône → **Réglages…** (ou Cmd+,), ou l'engrenage en bas à droite du panneau ouvert.

- **Lancer au démarrage** : NotchFlow démarre avec la session.
- **Taille de l'île** : petite, normale ou grande.
- **Écrans** : « Un seul écran » (par défaut) ou « Tous les écrans » (expérimental), avec la liste des écrans disponibles. Sur un écran sans encoche, une pilule flottante remplace l'encoche.
- **Pages** : activez ou masquez chaque page. La dernière page ne peut pas être retirée.
- **Mises à jour** : vérifie la dernière version sur GitHub, au lancement (une fois par jour) ou à la demande. La vérification lit la page publique des versions.

## Lecteurs

Spotify et Musique passent par AppleScript : l'app garde le cœur, la sortie audio et la barre de progression. Safari (YouTube), Podcasts, VLC et les autres lecteurs passent par la session « Lecture en cours » de macOS : titre, artiste, pochette, lecture, pause, suivant et précédent. La progression reste alors en lecture seule.

## Vérifications

Les contrôles de l'alerte batterie et du lecteur de paroles sont dans `Tests/NotchFlowTests` :

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
```

Dans Xcode, **Cmd+U** lance les mêmes 44 vérifications avec le schéma NotchFlow. L'app sert alors d'hôte de test et ne démarre pas l'île.

44 vérifications : 9 pour `PowerAlert` (charge, seuils de 20 % et 10 %, batterie pleine, silence au lancement), 6 pour `LyricsParser` (horodatages, métadonnées, tri, lignes invalides), 6 pour `PanelState` (pages, navigation, mémoire), 5 pour `TimerModel`, 4 pour le décalage des paroles, 4 pour le nettoyage des titres avant la recherche de paroles et 10 pour le choix d'écran, la détection du plein écran et le pas du décalage.

## Intégration continue

`.github/workflows/ci.yml` lance à chaque envoi, sur GitHub Actions :

- les 44 vérifications (`xcodebuild test`) ;
- la compilation Release.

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
    IslandLayout.swift        métriques, cadre, survol, détection du plein écran
    IslandWindow.swift        fenêtre de l'île (clic au premier clic)
  Views/
    NotchRootView.swift       île, alertes, pages et paroles
    WelcomeView.swift         fenêtre de bienvenue du premier lancement
    CalendarPage.swift        page calendrier (mois + rendez-vous du jour)
    TimerPage.swift           page minuteur
    ShelfPage.swift           page dépôt de fichiers
    SettingsView.swift        fenêtre de réglages
    PlayerCard.swift          pochette, progression, boutons, onde
    InfoColumn.swift          horloge, date, agenda, batterie
    ArtworkBackdrop.swift     fond animé avec les couleurs de la pochette
    IslandShape.swift         Forme noire arrondie en bas
    Theme.swift               couleurs et tailles
  Services/
    NowPlayingModel.swift     Spotify/Musique (AppleScript) + session système
    MediaRemoteService.swift  lecture « en cours » et commandes système
    SettingsStore.swift       pages, taille, écran, lancement au démarrage
    TimerModel.swift          compte à rebours
    ShelfModel.swift          fichiers du dépôt
    UpdateChecker.swift       vérification des versions GitHub
    SystemModel.swift         batterie (IOKit) et calendrier (EventKit)
    VolumeMonitor.swift       volume de sortie (CoreAudio) et HUD
    PowerAlert.swift          charge, batterie faible et batterie pleine
    NotificationMonitor.swift bannières macOS via l'API Accessibilité
    LyricsParser.swift        lecture du format LRC
    LyricsService.swift       paroles synchronisées (lrclib.net), cache et décalage
Resources/Info.plist          bundle de l'app
Resources/AppIcon.icns        icône de l'app
Scripts/build-app.sh          compilation + bundle .app
Tests/NotchFlowTests/         vérifications batterie, paroles, pages, minuteur, écrans
```

## Personnaliser

- Taille du panneau et rayon des coins : `Sources/NotchFlow/Views/Theme.swift`.
- Pages et gestes : `PanelState.Mode`, `NotchPanelController.handleGesture`.
- Cadence des mises à jour : `NowPlayingModel` (2 s), `SystemModel` (30 s), HUD de volume (1,6 s), alerte de charge (2 s).
- Largeur de l'île sans encoche : `Theme.notchlessIdleWidth` et `Theme.notchlessLiveWidth`.
- Seuils de batterie faible : `PowerAlert.lowThresholds` (20 et 10).
- Durée de l'alerte de notification : `NotificationMonitor.visibleSeconds` (5 s).
- Pages activées, taille de l'île, écran et lancement : menu **Réglages…** (stockés dans UserDefaults).
- Décalage des paroles : boutons − et + sur la page Musique (0,25 s, ±10 s).
- Durées du minuteur : `TimerModel.presets`.

## Limites connues

- La pochette vient de Spotify (URL) ou de Musique (l'app exporte la pochette de la piste dans un fichier temporaire).
- Le cœur (favori) marche avec Musique seulement : Spotify expose son étoile en lecture seule, donc le cœur y reste grisé.
- Les notifications passent par l'API Accessibilité. Après une recompilation, macOS peut redemander l'autorisation. Une seule bannière est affichée à la fois.
- Les paroles viennent de lrclib.net : elles peuvent manquer ou être décalées. Sans réseau, le titre et l'album restent affichés.
- Apple Music ne donne pas ses paroles aux autres apps. NotchFlow ne peut donc pas recopier les paroles d'Apple Music : il cherche un fichier synchronisé sur lrclib.net et le suit avec la position de lecture.
- Sur un écran externe, macOS peut garder la pilule hors de l'espace visible quand cet écran utilise un espace différent. L'île reste alors visible sur l'écran avec encoche.
- Le menu de sortie audio liste les périphériques du Mac. Il ne change pas le mode des AirPods (réduction de bruit).
- La session « Lecture en cours » de macOS est une API système non documentée : elle peut changer avec une mise à jour de macOS. L'app se rabat alors sur Spotify et Musique.
- Les mises à jour : au lancement, au plus une fois par jour, NotchFlow lit la liste des versions sur GitHub. L'app n'installe pas la mise à jour elle-même ; les bêta (Pre-release) comptent aussi, donc la 3.0 est proposée.
- Le minuteur ne joue pas de son : le panneau affiche « Terminé ».
- Le dépôt de fichiers garde un lien vers le fichier. Si le fichier est déplacé ou supprimé, le lien ne marche plus.
- Pas de HUD de luminosité.
- Le HUD de volume dépend du périphérique de sortie : certains écrans et cartes USB n'exposent pas de volume réglable.
- Avec un écran externe, le volume passe souvent par l'écran lui-même : le HUD peut alors ne rien afficher.

## Dépôt

Le code est sur GitHub : https://github.com/TechnicalMac7140/NotchFlow (dépôt public).

Les versions : https://github.com/TechnicalMac7140/NotchFlow/releases
