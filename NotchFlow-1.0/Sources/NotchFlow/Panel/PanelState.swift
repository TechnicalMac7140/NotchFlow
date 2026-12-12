import Combine
import Foundation

@MainActor
final class PanelState: ObservableObject {
    /// Alcove-style pages: both, music alone, calendar alone.
    enum Mode: String, CaseIterable, Identifiable {
        case duo
        case music
        case calendar

        var id: String { rawValue }
    }

    @Published var isExpanded = false
    @Published var mode: Mode = .duo
    @Published var notchWidth: CGFloat = 180
    @Published var notchHeight: CGFloat = 32
    @Published var menuBarHeight: CGFloat = 24
    @Published var hasNotch = true

    /// A panel with nothing playing opens on the calendar, like Alcove.
    func resetMode(hasTrack: Bool) {
        mode = hasTrack ? .duo : .calendar
    }

    /// Swipe or trackpad gesture: one page forward or back, wrapping around.
    func step(_ direction: Int) {
        let all = Mode.allCases
        guard let index = all.firstIndex(of: mode) else { return }
        mode = all[(index + direction + all.count) % all.count]
    }
}
