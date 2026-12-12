import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var panelController: NotchPanelController?
    private var statusItem: NSStatusItem?
    private var pinItem: NSMenuItem?
    private var notificationsItem: NSMenuItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Cmd+U loads the tests inside this app: no island and no permissions then.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        let controller = NotchPanelController()
        controller.show()
        panelController = controller
        installStatusItem()
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "rectangle.topthird.inset.filled",
            accessibilityDescription: "NotchFlow"
        ) ?? NSImage(systemSymbolName: "music.note", accessibilityDescription: "NotchFlow")

        let menu = NSMenu()
        menu.delegate = self

        let version = NSMenuItem(
            title: "NotchFlow \(UpdateChecker.version) bêta",
            action: nil,
            keyEquivalent: ""
        )
        version.isEnabled = false
        menu.addItem(version)
        menu.addItem(.separator())

        let notifications = NSMenuItem(
            title: "Notifications dans l'île",
            action: #selector(enableNotifications),
            keyEquivalent: ""
        )
        notifications.target = self
        menu.addItem(notifications)
        notificationsItem = notifications

        menu.addItem(.separator())

        let pin = NSMenuItem(title: "Garder ouvert", action: #selector(togglePin), keyEquivalent: "")
        pin.target = self
        menu.addItem(pin)
        pinItem = pin

        menu.addItem(.separator())

        let settings = NSMenuItem(title: "Réglages…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let updates = NSMenuItem(
            title: "Vérifier les mises à jour…",
            action: #selector(checkUpdates),
            keyEquivalent: ""
        )
        updates.target = self
        menu.addItem(updates)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quitter NotchFlow", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        notificationsItem?.state = panelController?.notificationsAuthorized == true ? .on : .off
        pinItem?.state = (panelController?.isPinned ?? false) ? .on : .off
    }

    @objc private func enableNotifications() {
        panelController?.requestNotificationAccess()
    }

    @objc private func togglePin() {
        panelController?.togglePin()
        pinItem?.state = (panelController?.isPinned ?? false) ? .on : .off
    }

    @objc private func openSettings() {
        showSettings()
    }

    @objc private func checkUpdates() {
        UpdateChecker.shared.check()
    }

    private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 470),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Réglages NotchFlow"
            window.contentView = NSHostingView(rootView: SettingsView())
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
