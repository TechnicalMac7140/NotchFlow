import AppKit
import SwiftUI

/// Settings window: login item, island size, screen, pages and updates.
struct SettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared

    private var scaleBinding: Binding<Double> {
        Binding(
            get: { settings.islandScale },
            set: { settings.setScale($0) }
        )
    }

    private var screenBinding: Binding<CGDirectDisplayID?> {
        Binding(
            get: { settings.screenID },
            set: { settings.setScreen($0) }
        )
    }

    private var displayModeBinding: Binding<SettingsStore.DisplayMode> {
        Binding(
            get: { settings.displayMode },
            set: { settings.setDisplayMode($0) }
        )
    }

    private var launchBinding: Binding<Bool> {
        Binding(
            get: { settings.launchAtLogin },
            set: { settings.setLaunchAtLogin($0) }
        )
    }

    var body: some View {
        Form {
            Section("Général") {
                Toggle("Lancer NotchTide au démarrage", isOn: launchBinding)

                Picker("Taille de l'île", selection: scaleBinding) {
                    Text("Petite").tag(0.85)
                    Text("Normale").tag(1.0)
                    Text("Grande").tag(1.15)
                }

                Picker("Écrans", selection: displayModeBinding) {
                    Text("Un seul écran").tag(SettingsStore.DisplayMode.singleScreen)
                    Text("Tous les écrans (expérimental)").tag(SettingsStore.DisplayMode.allScreens)
                }

                if settings.displayMode == .singleScreen {
                    Picker("Écran", selection: screenBinding) {
                        Text("Écran principal").tag(nil as CGDirectDisplayID?)
                        ForEach(Displays.all) { display in
                            Text(display.name).tag(Optional(display.id))
                        }
                    }
                }

                Text("Tous les écrans est expérimental : sur certains Mac, la pilule d'un écran externe reste invisible. L'île de l'écran principal fonctionne toujours.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)

                Toggle("Masquer en plein écran", isOn: Binding(
                    get: { settings.hideInFullScreen },
                    set: { settings.setHideInFullScreen($0) }
                ))

                Text("Une fenêtre plein écran cache l'île de cet écran, comme la barre des menus.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)

                if let error = settings.launchError {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.warning)
                }
            }

            Section("Pages") {
                ForEach(PanelState.Mode.allCases) { mode in
                    Toggle(mode.title, isOn: Binding(
                        get: { settings.isEnabled(mode) },
                        set: { settings.setPage(mode, enabled: $0) }
                    ))
                }

                Text("Glissez à deux doigts sur le panneau pour changer de page. La dernière page ne peut pas être retirée.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }

            Section("Mises à jour") {
                LabeledContent("Version", value: UpdateChecker.version)
                Button("Vérifier les mises à jour…") {
                    UpdateChecker.shared.check()
                }
                Text("NotchTide vérifie au lancement, au plus une fois par jour. La vérification lit la page publique des versions. L'app ne s'installe pas seule : ouvrez la page pour télécharger la nouvelle version.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 470, height: 560)
    }
}

/// One settings window, opened from the menu or from the panel gear.
@MainActor
enum SettingsWindow {
    private static var window: NSWindow?

    static func show() {
        if window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 470, height: 560),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Réglages NotchTide"
            window.contentView = NSHostingView(rootView: SettingsView())
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }

        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

private struct ScreenChoice: Identifiable {
    var id: CGDirectDisplayID
    var name: String
}

private enum Displays {
    static var all: [ScreenChoice] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { return nil }
            return ScreenChoice(id: number.uint32Value, name: screen.localizedName)
        }
    }
}
