import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var panelController: NotchPanelController?
    private var statusItem: NSStatusItem?
    private var pinItem: NSMenuItem?
    private var notificationsItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Cmd+U loads the tests inside this app: no island and no permissions then.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        // First launch only, before the models run: no permission alert can
        // open on top of the welcome window.
        WelcomeWindow.showIfNeeded()

        let controller = NotchPanelController()
        controller.show()
        panelController = controller
        installStatusItem()

        // Once a day, and silent when the app is up to date.
        UpdateChecker.shared.startAutomaticChecks()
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
            title: "NotchFlow \(UpdateChecker.version)",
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
        SettingsWindow.show()
    }

    @objc private func checkUpdates() {
        UpdateChecker.shared.check()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
