import AppKit

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let appDelegate = AppDelegate()
    application.delegate = appDelegate
    application.setActivationPolicy(.accessory)

    // NSApplication does not retain its delegate: keep it alive while the app runs.
    withExtendedLifetime(appDelegate) {
        application.run()
    }
}
