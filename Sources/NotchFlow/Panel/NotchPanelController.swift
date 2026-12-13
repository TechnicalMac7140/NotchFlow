@preconcurrency import AppKit
import Combine
import SwiftUI

/// One island per screen. The models are shared, but each screen keeps its own
/// page, size and hover area, so a MacBook and an external display can show
/// the island at the same time.
@MainActor
final class NotchPanelController {
    private let player = NowPlayingModel()
    private let system = SystemModel()
    private let volume = VolumeMonitor()
    private let power = PowerAlert()
    private let notifications = NotificationMonitor()
    private let lyrics = LyricsService()
    private let countdown = TimerModel()
    private let shelf = ShelfModel()
    private let settings = SettingsStore.shared

    private var islands: [Island] = []
    /// Screens where a full-screen window hides the island for now.
    private var hiddenDisplays: Set<CGDirectDisplayID> = []
    /// The island kept open by the menu item. Only one at a time.
    private var pinned: Island?

    private var timer: Timer?
    private var outsideSince: Date?
    private var ticks = 0
    private var subscriptions: Set<AnyCancellable> = []
    private var gestureMonitor: Any?
    private var lastPageStep = Date.distantPast
    private var pageLatch = false

    /// Just enough room for the shadow; the rest of the window would swallow clicks.
    private static let windowHeight = Theme.panelHeight + 12

    private var isLive: Bool {
        player.track != nil || volume.isVisible || power.isVisible
            || notifications.current != nil || countdown.alertVisible
    }

    var isPinned: Bool { pinned != nil }

    init() {
        volume.start()
        power.start()
        notifications.start()
        lyrics.update(player.track)

        rebuildIslands()
        observe()
        installSwipeMonitor()
    }

    func show() {
        bloom()

        // A full-screen space can swallow a panel ordered front at launch.
        // One more push once the space settles puts it back on top.
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self?.bloom()
        }

        let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Brings every island back to the front, on every space.
    private func bloom() {
        positionAll()
        for island in islands {
            island.panel.orderFrontRegardless()
        }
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
        if let current = pinned {
            pinned = nil
            if !current.frame.insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation) {
                collapse(current)
            }
            return
        }

        guard let target = islands.first(where: {
            !hiddenDisplays.contains($0.displayID) && $0.state.isExpanded
        }) ?? islands.first(where: {
            !hiddenDisplays.contains($0.displayID)
        }) else { return }
        pinned = target
        expand(target)
    }

    // MARK: - Models

    private func observe() {
        settings.$pages
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    for island in self.islands {
                        island.state.apply(pages: self.settings.enabledModes)
                    }
                    self.positionAll()
                }
            }
            .store(in: &subscriptions)

        settings.$islandScale
            .sink { [weak self] value in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    for island in self.islands {
                        island.state.islandScale = CGFloat(value)
                    }
                    self.positionAll()
                }
            }
            .store(in: &subscriptions)

        Publishers.CombineLatest(settings.$screenID, settings.$displayMode)
            .dropFirst()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.rebuildIslands()
                }
            }
            .store(in: &subscriptions)

        countdown.$alertVisible
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionAll()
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
                    self?.positionAll()
                }
            }
            .store(in: &subscriptions)

        volume.$isVisible
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionAll()
                }
            }
            .store(in: &subscriptions)

        power.$isVisible
            .removeDuplicates()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.positionAll()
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
                    self?.positionAll()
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

        // Plugging a screen in or out adds or removes an island.
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.rebuildIslands()
                }
            }
            .store(in: &subscriptions)

        settings.$hideInFullScreen
            .dropFirst()
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.updateFullScreenHiding()
                }
            }
            .store(in: &subscriptions)
    }

    // MARK: - Screens

    private func rebuildIslands() {
        let screens = targetScreens()
        let ids = Set(screens.compactMap(displayID(of:)))

        for island in islands where !ids.contains(island.displayID) {
            island.panel.orderOut(nil)
            island.panel.contentView = nil
            if pinned === island {
                pinned = nil
            }
        }
        islands.removeAll { !ids.contains($0.displayID) }
        hiddenDisplays.formIntersection(ids)

        for screen in screens {
            guard let id = displayID(of: screen) else { continue }
            if let existing = islands.first(where: { $0.displayID == id }) {
                existing.screen = screen
            } else {
                islands.append(makeIsland(for: screen))
            }
        }

        positionAll()

        if timer != nil {
            for island in islands where !hiddenDisplays.contains(island.displayID) {
                island.panel.orderFrontRegardless()
            }
        }
    }

    private func makeIsland(for screen: NSScreen) -> Island {
        let size = NSSize(width: Theme.panelWidth, height: Self.windowHeight)

        // Create the window on its own screen: a panel moved to another
        // display keeps the Spaces of the screen it was born on.
        let panel = NotchPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        panel.isFloatingPanel = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        // transient keeps the panel in the active space of its own display,
        // including another app's full-screen space.
        panel.collectionBehavior = [
            .canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle, .stationary
        ]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true

        let state = PanelState()
        state.apply(pages: settings.enabledModes)
        state.islandScale = CGFloat(settings.islandScale)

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

        let island = Island(
            screen: screen,
            displayID: displayID(of: screen) ?? 0,
            state: state,
            panel: panel
        )
        position(island)
        return island
    }

    /// Stays on the screens the user chose; one screen by default.
    private func targetScreens() -> [NSScreen] {
        let ids = IslandLayout.targetIDs(
            all: NSScreen.screens.compactMap(displayID(of:)),
            main: CGMainDisplayID(),
            allScreens: settings.displayMode == .allScreens,
            chosen: settings.screenID
        )
        let wanted = Set(ids)
        return NSScreen.screens.filter { screen in
            guard let id = displayID(of: screen) else { return false }
            return wanted.contains(id)
        }
    }

    // MARK: - Tick

    private func tick() {
        ticks += 1
        if ticks % 20 == 0 {
            positionAll()
        }
        if ticks % 15 == 0 {
            updateFullScreenHiding()
        }

        let mouse = NSEvent.mouseLocation

        if let expanded = islands.first(where: { $0.state.isExpanded }) {
            guard pinned !== expanded else { return }
            if expanded.frame.insetBy(dx: -4, dy: -4).contains(mouse) {
                outsideSince = nil
            } else if let since = outsideSince {
                if Date().timeIntervalSince(since) > 0.18 {
                    collapse(expanded)
                }
            } else {
                outsideSince = Date()
            }
            return
        }

        outsideSince = nil
        if let hovered = islands.first(where: {
            !hiddenDisplays.contains($0.displayID) && $0.hoverRect.contains(mouse)
        }) {
            expand(hovered)
        }
    }

    private func expand(_ island: Island) {
        guard !hiddenDisplays.contains(island.displayID) else { return }

        for other in islands where other !== island && other.state.isExpanded {
            other.state.isExpanded = false
            other.panel.ignoresMouseEvents = true
        }

        // The first opening picks a page; after that the panel comes back on
        // the page the user left, so music alone stays music alone.
        if !island.hasOpenedOnce {
            island.state.resetMode(hasTrack: player.track != nil)
            island.hasOpenedOnce = true
        }

        island.state.isExpanded = true
        island.panel.ignoresMouseEvents = false
        outsideSince = nil
        island.panel.orderFrontRegardless()
    }

    private func collapse(_ island: Island) {
        guard island.state.isExpanded else { return }
        island.state.isExpanded = false
        island.panel.ignoresMouseEvents = true
        outsideSince = nil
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
                guard let island = self.islands.first(where: { $0.state.isExpanded }) else { return false }
                return self.handleGesture(
                    state: island.state,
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
        state: PanelState,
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

    private func positionAll() {
        for island in islands {
            position(island)
        }
    }

    private func position(_ island: Island) {
        let metrics = IslandLayout.metrics(for: island.screen)
        let state = island.state

        // Write only on change: a full re-layout every 1.6 s is wasted work.
        if state.notchWidth != metrics.notchWidth { state.notchWidth = metrics.notchWidth }
        if state.notchHeight != metrics.notchHeight { state.notchHeight = metrics.notchHeight }
        if state.menuBarHeight != metrics.menuBarHeight { state.menuBarHeight = metrics.menuBarHeight }
        if state.hasNotch != metrics.hasNotch { state.hasNotch = metrics.hasNotch }

        let size = NSSize(width: Theme.panelWidth, height: Self.windowHeight)
        let frame = IslandLayout.windowFrame(for: island.screen, size: size)
        if frame != island.frame {
            island.panel.setFrame(frame, display: true)
            island.frame = frame
        }

        let compact = IslandMetrics.compactSize(
            hasNotch: metrics.hasNotch,
            notchWidth: metrics.notchWidth,
            notchHeight: metrics.notchHeight,
            isLive: isLive,
            hasNotification: notifications.current != nil,
            scale: state.islandScale
        )

        // A screen without a notch shows a floating pill: the hover area
        // starts below the top gap.
        let gap = metrics.hasNotch ? 0 : Theme.pillTopGap

        island.hoverRect = IslandLayout.hoverRect(screen: island.screen, compact: compact, gap: gap)
    }

    private func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    // MARK: - Full screen

    /// Hides the island on a display that shows a native full-screen window:
    /// the menu bar is gone there, so an island would sit over the content.
    private func updateFullScreenHiding() {
        let hidden = settings.hideInFullScreen ? displaysWithFullScreenWindow() : []
        for island in islands {
            if hidden.contains(island.displayID) {
                guard !hiddenDisplays.contains(island.displayID) else { continue }
                if island.state.isExpanded {
                    collapse(island)
                }
                if pinned === island {
                    pinned = nil
                }
                island.panel.orderOut(nil)
                hiddenDisplays.insert(island.displayID)
            } else if hiddenDisplays.remove(island.displayID) != nil, timer != nil {
                island.panel.orderFrontRegardless()
            }
        }
    }

    /// A native full-screen window covers the whole display, menu bar included.
    /// A maximised window stops below the menu bar, so it does not count.
    private func displaysWithFullScreenWindow() -> Set<CGDirectDisplayID> {
        guard let windows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return [] }

        let ownPID = Int(ProcessInfo.processInfo.processIdentifier)
        var displays: Set<CGDirectDisplayID> = []

        for window in windows {
            guard (window[kCGWindowLayer as String] as? Int) == 0,
                  (window[kCGWindowOwnerPID as String] as? Int) != ownPID,
                  let bounds = window[kCGWindowBounds as String] as? [String: NSNumber],
                  let x = bounds["X"]?.doubleValue,
                  let y = bounds["Y"]?.doubleValue,
                  let width = bounds["Width"]?.doubleValue,
                  let height = bounds["Height"]?.doubleValue
            else { continue }

            let frame = CGRect(x: x, y: y, width: width, height: height)
            for screen in NSScreen.screens {
                guard let id = displayID(of: screen),
                      IslandLayout.isFullScreen(window: frame, display: CGDisplayBounds(id))
                else { continue }
                displays.insert(id)
            }
        }

        return displays
    }
}
