import AppKit
import Combine
import ServiceManagement

/// User choices for the island, the pages, the screen and the login item.
/// One instance, shared by the menu, the settings window and the panel.
@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    private enum Keys {
        static let pages = "settings.pages"
        static let scale = "settings.islandScale"
        static let screen = "settings.screenID"
    }

    private let defaults = UserDefaults.standard

    @Published private(set) var pages: Set<PanelState.Mode>
    @Published private(set) var islandScale: Double
    @Published private(set) var screenID: CGDirectDisplayID?
    @Published private(set) var launchAtLogin: Bool
    @Published var launchError: String?

    private init() {
        let savedPages = (defaults.array(forKey: Keys.pages) as? [String])?
            .compactMap(PanelState.Mode.init(rawValue:)) ?? []
        pages = savedPages.isEmpty ? Set(PanelState.Mode.allCases) : Set(savedPages)

        let savedScale = defaults.double(forKey: Keys.scale)
        islandScale = savedScale == 0 ? 1 : savedScale

        screenID = (defaults.object(forKey: Keys.screen) as? NSNumber)?.uint32Value

        if #available(macOS 13.0, *) {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } else {
            launchAtLogin = false
        }
    }

    /// Pages in the dots row, always in the panel order.
    var enabledModes: [PanelState.Mode] {
        PanelState.Mode.allCases.filter { pages.contains($0) }
    }

    func isEnabled(_ mode: PanelState.Mode) -> Bool {
        pages.contains(mode)
    }

    /// The last page cannot be turned off.
    func setPage(_ mode: PanelState.Mode, enabled: Bool) {
        if enabled {
            pages.insert(mode)
        } else if pages.count > 1 {
            pages.remove(mode)
        }
        defaults.set(pages.map(\.rawValue), forKey: Keys.pages)
    }

    func setScale(_ value: Double) {
        islandScale = min(max(value, 0.8), 1.2)
        defaults.set(islandScale, forKey: Keys.scale)
    }

    func setScreen(_ id: CGDirectDisplayID?) {
        screenID = id
        if let id {
            defaults.set(NSNumber(value: id), forKey: Keys.screen)
        } else {
            defaults.removeObject(forKey: Keys.screen)
        }
    }

    /// Login item through the system service: no helper app, no launch agent.
    func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else {
            launchError = "macOS 14 ou plus récent est nécessaire."
            return
        }

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchError = nil
        } catch {
            launchError = "Lancement automatique : \(error.localizedDescription)"
        }

        launchAtLogin = SMAppService.mainApp.status == .enabled
        if enabled, SMAppService.mainApp.status == .requiresApproval {
            launchError = "Autorisez NotchFlow dans Réglages Système → Général → Ouverture."
        }
    }
}
