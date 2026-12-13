import AppKit

/// Geometry and screen choice for the islands. Pure values, so the rules are
/// easy to read and to test.
enum IslandLayout {
    struct Metrics: Equatable {
        var notchWidth: CGFloat
        var notchHeight: CGFloat
        var menuBarHeight: CGFloat
        var hasNotch: Bool
    }

    /// A screen has a notch when macOS reserves space at the top and keeps both
    /// wings free. Heights are clamped: a strange display setting must never
    /// make the island huge.
    static func metrics(for screen: NSScreen) -> Metrics {
        let inset = screen.safeAreaInsets.top
        let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
        let menuBarHeight = min(max(menuBar, 24), 44)

        if inset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = screen.frame.width - left.width - right.width
            if width > 40 {
                return Metrics(
                    notchWidth: width,
                    notchHeight: min(max(inset, 24), 40),
                    menuBarHeight: menuBarHeight,
                    hasNotch: true
                )
            }
        }

        // No notch: the island stands in for one, so the notch size is unused.
        return Metrics(notchWidth: 0, notchHeight: 0, menuBarHeight: menuBarHeight, hasNotch: false)
    }

    /// The panel hangs from the top edge of its screen, centred.
    static func windowFrame(for screen: NSScreen, size: NSSize) -> NSRect {
        NSRect(
            x: (screen.frame.midX - size.width / 2).rounded(),
            y: screen.frame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }

    /// The compact pill plus a small margin, in screen coordinates.
    static func hoverRect(screen: NSScreen, compact: NSSize, gap: CGFloat) -> NSRect {
        NSRect(
            x: screen.frame.midX - compact.width / 2 - 8,
            y: screen.frame.maxY - gap - compact.height - 10,
            width: compact.width + 16,
            height: compact.height + 12
        )
    }

    /// A native full-screen window covers its display exactly: same origin,
    /// same size, menu bar included. A maximised window stops below the menu
    /// bar, so it does not match.
    static func isFullScreen(window: CGRect, display: CGRect) -> Bool {
        abs(window.minX - display.minX) <= 1
            && abs(window.minY - display.minY) <= 1
            && abs(window.width - display.width) <= 1
            && abs(window.height - display.height) <= 1
    }

    /// The displays that should carry an island.
    /// "Main" is the display with the menu bar, not the one under the mouse:
    /// the island must not jump when the user moves.
    static func targetIDs(
        all: [CGDirectDisplayID],
        main: CGDirectDisplayID,
        allScreens: Bool,
        chosen: CGDirectDisplayID?
    ) -> [CGDirectDisplayID] {
        if allScreens {
            return all
        }
        if let chosen, all.contains(chosen) {
            return [chosen]
        }
        if all.contains(main) {
            return [main]
        }
        return all.first.map { [$0] } ?? []
    }
}
