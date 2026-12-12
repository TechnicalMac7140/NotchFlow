import AppKit
import ApplicationServices
import Combine
import Dispatch

/// A notification caught while it shows on screen. Nothing is stored on disk.
struct IslandNotification: Equatable, Identifiable {
    var id = UUID()
    var title: String
    var body: String
    var receivedAt: Date
}

/// Reads the banners that macOS shows at the top right, through Accessibility,
/// and hands them to the island. Alcove-style instant notifications.
///
/// The app never reads the notification database: only the banner that is on
/// screen right now. If the permission is refused, the rest of the app works.
@MainActor
final class NotificationMonitor: ObservableObject {
    @Published private(set) var current: IslandNotification?
    @Published private(set) var isAuthorized = false

    private var hideTask: Task<Void, Never>?
    private var seen: [String: Date] = [:]
    private var pending: [IslandNotification] = []
    private var isPaused = false
    private var ticks = 0
    private var seeded = false
    private var started = false
    private var isScanning = false

    /// AX calls can wait on another process: keep them off the main thread.
    private let scanQueue = DispatchQueue(label: "com.notchflow.notifications.ax", qos: .utility)

    private static let promptKey = "NotchFlowAskedForAccessibility"
    private static let visibleSeconds: Double = 5
    private static let repeatWindow: TimeInterval = 30

    private struct Banner: Equatable {
        var title: String
        var body: String
    }

    func start() {
        guard !started else { return }
        started = true

        isAuthorized = AXIsProcessTrusted()
        if !isAuthorized {
            askOnce()
        }

        let timer = Timer(timeInterval: 0.8, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.poll()
            }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
    }

    /// A power or volume HUD is on screen: keep the banner for later instead
    /// of losing it under the shorter alert.
    func setPaused(_ paused: Bool) {
        guard paused != isPaused else { return }
        isPaused = paused

        if paused {
            hideTask?.cancel()
            hideTask = nil
        } else if current != nil {
            scheduleHide()
        }
    }

    /// Called by the menu item: shows the system prompt and lets the user
    /// switch the permission on in System Settings.
    func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        isAuthorized = AXIsProcessTrustedWithOptions(options)
        if isAuthorized {
            seen.removeAll()
            seeded = false
        }
    }

    private func askOnce() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        guard !UserDefaults.standard.bool(forKey: Self.promptKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.promptKey)
        requestAccess()
    }

    // MARK: - Polling

    private func poll() {
        ticks += 1

        // A permission can be granted while the app runs; check now and then.
        if ticks % 10 == 0 {
            updatePermission()
        }
        guard isAuthorized, !isScanning else { return }
        guard let center = notificationCenterApp() else { return }

        isScanning = true
        let pid = center.processIdentifier
        scanQueue.async { [weak self] in
            let banners = Self.scan(pid: pid)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isScanning = false
                self.consume(banners)
            }
        }
    }

    private func updatePermission() {
        let trusted = AXIsProcessTrusted()
        guard trusted != isAuthorized else { return }
        isAuthorized = trusted
        if trusted {
            seen.removeAll()
            seeded = false
        }
    }

    private func notificationCenterApp() -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first { app in
            app.bundleIdentifier == BannerAX.centerBundleID
                || app.executableURL?.lastPathComponent == "NotificationCenter"
        }
    }

    private func consume(_ banners: [Banner]) {
        let now = Date()

        // The first pass only notes what is already on screen, so old banners
        // do not pop up at launch. After that, a banner that shows up is new.
        guard seeded else {
            seeded = true
            for banner in banners {
                seen[key(for: banner)] = now
            }
            return
        }

        var added = false
        for banner in banners {
            let key = key(for: banner)
            if let last = seen[key], now.timeIntervalSince(last) < Self.repeatWindow { continue }
            seen[key] = now
            pending.append(IslandNotification(title: banner.title, body: banner.body, receivedAt: now))
            added = true
        }

        guard added else { return }
        // A burst of banners must not hide the island for a whole minute.
        if pending.count > 3 {
            pending.removeFirst(pending.count - 3)
        }
        seen = seen.filter { now.timeIntervalSince($0.value) < 60 }
        presentNext()
    }

    private func presentNext() {
        guard current == nil, !pending.isEmpty else { return }
        current = pending.removeFirst()
        scheduleHide()
    }

    private func scheduleHide() {
        guard !isPaused, current != nil else { return }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.visibleSeconds))
            guard !Task.isCancelled else { return }
            self?.current = nil
            self?.hideTask = nil
            self?.presentNext()
        }
    }

    private func key(for banner: Banner) -> String {
        banner.title + "\u{1}" + banner.body
    }

    // MARK: - Accessibility scan

    /// Runs on `scanQueue`. Reads only plain strings, so nothing AX-related
    /// crosses an actor boundary.
    nonisolated private static func scan(pid: pid_t) -> [Banner] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.1)

        // An open Notification Center has a focused window. Its list holds old
        // banners: reading them would replay history.
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focused) == .success,
           focused != nil {
            return []
        }

        var windowsValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windowsValue) == .success,
              let windows = windowsValue as? [AXUIElement]
        else { return [] }

        var banners: [Banner] = []
        var budget = 600
        for window in windows {
            collectBanners(in: window, depth: 0, budget: &budget, into: &banners)
            if budget <= 0 || banners.count >= 4 { break }
        }
        return banners
    }

    nonisolated private static func collectBanners(
        in element: AXUIElement,
        depth: Int,
        budget: inout Int,
        into banners: inout [Banner]
    ) {
        guard depth <= 8, budget > 0 else { return }
        budget -= 1

        // Skip the history list entirely, even if it holds banner-like groups.
        if string(element, kAXIdentifierAttribute) == BannerAX.historyIdentifier { return }

        if string(element, kAXSubroleAttribute) == BannerAX.bannerSubrole {
            var title = ""
            var body = ""
            var textBudget = 40
            collectTexts(in: element, depth: 0, budget: &textBudget, title: &title, body: &body)
            if title.isEmpty {
                title = string(element, kAXDescriptionAttribute) ?? ""
            }
            if !title.isEmpty {
                banners.append(Banner(title: title, body: body))
            }
            return
        }

        for child in children(of: element) ?? [] {
            collectBanners(in: child, depth: depth + 1, budget: &budget, into: &banners)
            if budget <= 0 || banners.count >= 4 { return }
        }
    }

    nonisolated private static func collectTexts(
        in element: AXUIElement,
        depth: Int,
        budget: inout Int,
        title: inout String,
        body: inout String
    ) {
        guard depth <= 6, budget > 0 else { return }
        budget -= 1

        let identifier = string(element, kAXIdentifierAttribute) ?? ""
        if identifier == "title" || identifier == "body" {
            let value = string(element, kAXValueAttribute) ?? string(element, kAXDescriptionAttribute)
            if let value, !value.isEmpty {
                if identifier == "title" {
                    title = value
                } else {
                    body = value
                }
            }
        }

        for child in children(of: element) ?? [] {
            collectTexts(in: child, depth: depth + 1, budget: &budget, title: &title, body: &body)
        }
    }

    nonisolated private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    nonisolated private static func children(of element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success else {
            return nil
        }
        return value as? [AXUIElement]
    }
}

/// Strings used by the background AX scan. File scope keeps them out of the
/// main actor, so the scan needs no hop.
private enum BannerAX {
    static let centerBundleID = "com.apple.notificationcenterui"
    static let bannerSubrole = "AXNotificationCenterBanner"
    static let historyIdentifier = "AXNotificationListItems"
}
