@preconcurrency import AppKit
import SwiftUI

/// The window, state and hover area of one screen.
@MainActor
final class Island {
    var screen: NSScreen
    let displayID: CGDirectDisplayID
    let state: PanelState
    let panel: NotchPanel
    var frame: NSRect = .zero
    var hoverRect: NSRect = .zero
    var hasOpenedOnce = false

    init(screen: NSScreen, displayID: CGDirectDisplayID, state: PanelState, panel: NotchPanel) {
        self.screen = screen
        self.displayID = displayID
        self.state = state
        self.panel = panel
    }
}

/// SwiftUI buttons receive the first click, even before the panel is key.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
