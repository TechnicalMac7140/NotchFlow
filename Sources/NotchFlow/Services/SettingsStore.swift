import AppKit
import Combine
import ServiceManagement

/// User choices for the island, the pages, the screens and the login item.
/// One instance, shared by the menu, the settings window and the panels.
@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    /// Every screen, or the one the user picked.
    enum DisplayMode: String {
        case allScreens
        case singleScreen
    }

    private enum Keys {
        static let pages = "settings.pages"
        static let scale = "settings.islandScale"
        static let screen = "settings.screenID"
        static let displays = "settings.displays"
        static let hideInFullScreen = "settings.hideInFullScreen"
    }

    private let defaults = UserDefaults.standard

    @Published private(set) var pages: Set<PanelState.Mode>
    @Published private(set) var islandScale: Double
    @Published private(set) var screenID: CGDirectDisplayID?
    @Published private(set) var displayMode: DisplayMode
    @Published private(set) var hideInFullScreen: Bool
    @Published private(set) var launchAtLogin: Bool
    @Published var launchError: String?

    private init() {
        let savedPages = (defaults.array(forKey: Keys.pages) as? [String])?
            .compactMap(PanelState.Mode.init(rawValue:)) ?? []
        pages = savedPages.isEmpty ? Set(PanelState.Mode.allCases) : Set(savedPages)

        let savedScale = defaults.double(forKey: Keys.scale)
        islandScale = savedScale == 0 ? 1 : savedScale

        let savedScreen = (defaults.object(forKey: Keys.screen) as? NSNumber)?.uint32Value
        screenID = savedScreen

        // One screen by default: on some Macs the pill of an external display
        // stays invisible, so NotchFlow no longer promises it.
        if let raw = defaults.string(forKey: Keys.displays),
           let saved = DisplayMode(rawValue: raw) {
            displayMode = saved
        } else {
            displayMode = .singleScreen
        }

        hideInFullScreen = defaults.object(forKey: Keys.hideInFullScreen) as? Bool ?? true

        launchAtLogin = SMAppService.mainApp.status == .enabled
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

    func setDisplayMode(_ mode: DisplayMode) {
        displayMode = mode
        defaults.set(mode.rawValue, forKey: Keys.displays)
    }

    func setHideInFullScreen(_ enabled: Bool) {
        hideInFullScreen = enabled
        defaults.set(enabled, forKey: Keys.hideInFullScreen)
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
