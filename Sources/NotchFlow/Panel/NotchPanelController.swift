@preconcurrency import AppKit
import Combine
import SwiftUI

@MainActor
final class NotchPanelController {
    private let state = PanelState()
    private let player = NowPlayingModel()
    private let system = SystemModel()
    private let volume = VolumeMonitor()
    private let power = PowerAlert()
    private let notifications = NotificationMonitor()
    private let lyrics = LyricsService()
    private let countdown = TimerModel()
    private let shelf = ShelfModel()
    private let settings = SettingsStore.shared
    private let panel: NotchPanel

    private var panelFrame: NSRect = .zero
    private var hoverRect: NSRect = .zero
    private var timer: Timer?
    private var outsideSince: Date?
    private var ticks = 0
    private var subscriptions: Set<AnyCancellable> = []
    private var gestureMonitor: Any?
    private var lastPageStep = Date.distantPast
    private var pageLatch = false
    private var screenID: CGDirectDisplayID?
    private var hasOpenedOnce = false

    private(set) var isPinned = false

    /// Just enough room for the shadow; the rest of the window would swallow clicks.
    private static let windowHeight = Theme.panelHeight + 12

    private var isLive: Bool {
        player.track != nil || volume.isVisible || power.isVisible
            || notifications.current != nil || countdown.alertVisible
    }

    init() {
        let size = NSSize(width: Theme.panelWidth, height: Self.windowHeight)

        panel = NotchPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true

        let hosting = FirstMouseHostingView(
            rootView: NotchRootView(
                state: state,
                player: player,
                system: system,
                volume: volume,
                power: power,
                notifications: notifications,
                lyrics: lyrics,
                timer: countdown,
                shelf: shelf
            )
        )
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        volume.start()
        power.start()
        notifications.start()
        lyrics.update(player.track)

        state.apply(pages: settings.enabledModes)
        state.islandScale = CGFloat(settings.islandScale)

        settings.$pages
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.state.apply(pages: self.settings.enabledModes)
                    self.positionPanel()
                }
            }
            .store(in: &subscriptions)

        settings.$islandScale
            .sink { [weak self] value in
                MainActor.assumeIsolated {
                    self?.state.islandScale = CGFloat(value)
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        settings.$screenID
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        countdown.$alertVisible
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        // The compact island grows when a track appears or the volume HUD shows:
        // widen the hover area at once.
        player.$track
            .map { $0 != nil }
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        volume.$isVisible
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        power.$isVisible
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        // The charge and volume alerts are short; hold a banner instead of
        // letting it expire under them.
        Publishers.CombineLatest(power.$isVisible, volume.$isVisible)
            .map { $0 || $1 }
            .removeDuplicates()
            .sink { [weak self] paused in
                MainActor.assumeIsolated {
                    self?.notifications.setPaused(paused)
                }
            }
            .store(in: &subscriptions)

        notifications.$current
            .map { $0 != nil }
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionPanel()
                }
            }
            .store(in: &subscriptions)

        // Lyrics follow the track, not the playhead: one fetch per song.
        player.$track
            .sink { [weak self] track in
                MainActor.assumeIsolated {
                    self?.lyrics.update(track)
                }
            }
            .store(in: &subscriptions)

        installSwipeMonitor()
        positionPanel()
    }

    func show() {
        positionPanel()
        panel.orderFrontRegardless()

        let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    var notificationsAuthorized: Bool { notifications.isAuthorized }

    /// Lets the user grant Accessibility, then opens the right settings pane.
    func requestNotificationAccess() {
        notifications.requestAccess()
        // macOS 13 and later use the Settings app pane identifier. The old
        // com.apple.preference.security link lands on the top-level list.
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func togglePin() {
        isPinned.toggle()
        if isPinned {
            setExpanded(true)
        } else if !panelFrame.insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation) {
            setExpanded(false)
        }
    }

    private func tick() {
        ticks += 1
        if ticks % 20 == 0 {
            positionPanel()
        }

        let mouse = NSEvent.mouseLocation

        if state.isExpanded {
            guard !isPinned else { return }
            if panelFrame.insetBy(dx: -4, dy: -4).contains(mouse) {
                outsideSince = nil
            } else if let since = outsideSince {
                if Date().timeIntervalSince(since) > 0.18 {
                    setExpanded(false)
                }
            } else {
                outsideSince = Date()
            }
        } else if !isPinned, hoverRect.contains(mouse) {
            setExpanded(true)
        }
    }

    private func setExpanded(_ expanded: Bool) {
        guard state.isExpanded != expanded else { return }
        // The first opening picks a page; after that the panel comes back on
        // the page the user left, so music alone stays music alone.
        if expanded, !hasOpenedOnce {
            state.resetMode(hasTrack: player.track != nil)
            hasOpenedOnce = true
        }
        state.isExpanded = expanded
        panel.ignoresMouseEvents = !expanded
        outsideSince = nil
        if expanded {
            panel.orderFrontRegardless()
        }
    }

    // MARK: - Pages

    /// Two-finger swipe on the open panel changes page, like Alcove.
    private func installSwipeMonitor() {
        // Only plain values cross into the main actor: NSEvent is not Sendable.
        gestureMonitor = NSEvent.addLocalMonitorForEvents(matching: [.swipe, .scrollWheel]) { [weak self] event in
            let isSwipe = event.type == .swipe
            let isScroll = event.type == .scrollWheel
            let deltaX = isSwipe ? event.deltaX : event.scrollingDeltaX
            let deltaY = event.scrollingDeltaY
            let isMomentum = !event.momentumPhase.isEmpty
            let isBegin = event.phase == .began
            let isEnded = event.phase == .ended || event.phase == .cancelled

            guard let self else { return event }
            let consumed = MainActor.assumeIsolated {
                self.handleGesture(
                    isSwipe: isSwipe,
                    isScroll: isScroll,
                    isMomentum: isMomentum,
                    isBegin: isBegin,
                    isEnded: isEnded,
                    deltaX: deltaX,
                    deltaY: deltaY
                )
            }
            return consumed ? nil : event
        }
    }

    /// True when the gesture changed page, so the event is swallowed.
    private func handleGesture(
        isSwipe: Bool,
        isScroll: Bool,
        isMomentum: Bool,
        isBegin: Bool,
        isEnded: Bool,
        deltaX: CGFloat,
        deltaY: CGFloat
    ) -> Bool {
        guard state.isExpanded else { return false }
        guard isSwipe || isScroll else { return false }

        let now = Date()
        if isScroll {
            // One page per flick: momentum and the rest of the same scroll are ignored.
            if isMomentum { return false }
            // A horizontal two-finger scroll only. Vertical scroll stays with the app below.
            guard abs(deltaX) > abs(deltaY) * 1.3, abs(deltaX) > 7 else { return false }

            if isBegin || now.timeIntervalSince(lastPageStep) > 0.6 {
                pageLatch = false
            }
            if pageLatch { return true }
        } else {
            guard abs(deltaX) > 0.3 else { return false }
            if now.timeIntervalSince(lastPageStep) > 0.6 {
                pageLatch = false
            }
            if pageLatch { return false }
        }

        lastPageStep = now
        if isEnded { pageLatch = false } else { pageLatch = true }
        state.step(deltaX < 0 ? 1 : -1)
        return true
    }

    // MARK: - Placement

    private func positionPanel() {
        guard let screen = targetScreen() else { return }

        let metrics = notchMetrics(for: screen)
        // Write only on change: a full re-layout every 1.6 s is wasted work.
        if state.notchWidth != metrics.notchWidth { state.notchWidth = metrics.notchWidth }
        if state.notchHeight != metrics.notchHeight { state.notchHeight = metrics.notchHeight }
        if state.menuBarHeight != metrics.menuBarHeight { state.menuBarHeight = metrics.menuBarHeight }
        if state.hasNotch != metrics.hasNotch { state.hasNotch = metrics.hasNotch }

        let size = NSSize(width: Theme.panelWidth, height: Self.windowHeight)
        let origin = NSPoint(
            x: (screen.frame.midX - size.width / 2).rounded(),
            y: screen.frame.maxY - size.height
        )
        let frame = NSRect(origin: origin, size: size)
        if frame != panelFrame {
            panel.setFrame(frame, display: true)
            panelFrame = frame
        }

        let compact = IslandMetrics.compactSize(
            hasNotch: metrics.hasNotch,
            notchWidth: metrics.notchWidth,
            notchHeight: metrics.notchHeight,
            isLive: isLive,
            hasNotification: notifications.current != nil,
            scale: state.islandScale
        )

        hoverRect = NSRect(
            x: screen.frame.midX - compact.width / 2 - 8,
            y: screen.frame.maxY - compact.height - 10,
            width: compact.width + 16,
            height: compact.height + 12
        )
    }

    /// Stays on the screen it started on, so the island does not jump between displays.
    private func targetScreen() -> NSScreen? {
        if let chosen = settings.screenID,
           let screen = NSScreen.screens.first(where: { displayID(of: $0) == chosen }) {
            return screen
        }

        if let id = screenID,
           let screen = NSScreen.screens.first(where: { displayID(of: $0) == id }) {
            return screen
        }

        let screen = NSScreen.main ?? NSScreen.screens.first
        screenID = screen.flatMap(displayID(of:))
        return screen
    }

    private func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    private struct ScreenMetrics {
        var notchWidth: CGFloat
        var notchHeight: CGFloat
        var menuBarHeight: CGFloat
        var hasNotch: Bool
    }

    /// A screen has a notch when macOS reserves space at the top and keeps both wings free.
    /// Heights are clamped: a strange display setting must never make the island huge.
    private func notchMetrics(for screen: NSScreen) -> ScreenMetrics {
        let inset = screen.safeAreaInsets.top
        let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
        let menuBarHeight = min(max(menuBar, 24), 44)

        if inset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = screen.frame.width - left.width - right.width
            if width > 40 {
                return ScreenMetrics(
                    notchWidth: width,
                    notchHeight: min(max(inset, 24), 40),
                    menuBarHeight: menuBarHeight,
                    hasNotch: true
                )
            }
        }

        // No notch: the island stands in for one, so the notch size is unused.
        return ScreenMetrics(notchWidth: 0, notchHeight: 0, menuBarHeight: menuBarHeight, hasNotch: false)
    }
}

/// SwiftUI buttons receive the first click, even before the panel is key.
private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
