import Combine
import Foundation

@MainActor
final class PanelState: ObservableObject {
    /// Alcove-style pages: both, music alone, calendar alone, timer, file shelf.
    enum Mode: String, CaseIterable, Identifiable {
        case duo
        case music
        case calendar
        case timer
        case shelf

        var id: String { rawValue }

        var title: String {
            switch self {
            case .duo: return "Musique et agenda"
            case .music: return "Musique"
            case .calendar: return "Calendrier"
            case .timer: return "Minuteur"
            case .shelf: return "Dépôt de fichiers"
            }
        }
    }

    @Published var isExpanded = false
    @Published var mode: Mode = .duo
    /// Pages the user keeps in the dots row. At least one stays on.
    @Published var enabledModes: [Mode] = Mode.allCases
    @Published var islandScale: CGFloat = 1
    @Published var notchWidth: CGFloat = 180
    @Published var notchHeight: CGFloat = 32
    @Published var menuBarHeight: CGFloat = 24
    @Published var hasNotch = true

    /// Only the first opening picks a page. After that the panel comes back on
    /// the page the user left, like Alcove.
    func resetMode(hasTrack: Bool) {
        mode = hasTrack ? .duo : .calendar
    }

    /// Settings change: drop pages that are off, never leave the panel empty.
    func apply(pages: [Mode]) {
        enabledModes = pages.isEmpty ? [.duo] : pages
        if !enabledModes.contains(mode) {
            mode = enabledModes[0]
        }
    }

    /// Swipe or trackpad gesture: one enabled page forward or back, wrapping around.
    func step(_ direction: Int) {
        let pages = enabledModes
        guard !pages.isEmpty else { return }
        guard let index = pages.firstIndex(of: mode) else {
            mode = pages[0]
            return
        }
        mode = pages[(index + direction + pages.count) % pages.count]
    }
}
