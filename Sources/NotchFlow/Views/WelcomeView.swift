import AppKit
import ApplicationServices
import SwiftUI

/// First launch: explains the three permissions, once. Every row says what the
/// permission is for, so a refusal is an informed choice.
struct WelcomeView: View {
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.topthird.inset.filled")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bienvenue dans NotchFlow")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Trois autorisations rendent l'île complète. Vous pouvez les changer plus tard dans Réglages Système.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            row(
                icon: "music.note",
                title: "Musique",
                text: "NotchFlow lit le morceau en cours. macOS demande l'autorisation au premier lancement."
            )
            row(
                icon: "calendar",
                title: "Calendrier",
                text: "Vos prochains rendez-vous. macOS demande l'accès au premier lancement."
            )
            row(
                icon: "bell.badge",
                title: "Bannières",
                text: "L'accessibilité laisse lire la notification affichée à l'écran. Rien n'est enregistré."
            )

            HStack {
                Spacer()
                Button("Plus tard") { onClose() }
                Button("Autoriser les bannières") {
                    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                    _ = AXIsProcessTrustedWithOptions(options)
                    onClose()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func row(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(text)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Ends the modal loop when the window closes, from the button or from the
/// red close button. Without it, closing the title bar would leave the app
/// stuck before the island starts.
private final class ModalCloser: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        MainActor.assumeIsolated { NSApp.stopModal(withCode: .OK) }
    }
}

/// One welcome window, on the first launch only. Modal, so the system
/// permission prompts cannot open on top of it.
@MainActor
enum WelcomeWindow {
    private static var window: NSWindow?
    private static var closer: ModalCloser?
    private static let seenKey = "welcome.seen"

    static func showIfNeeded() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        guard !UserDefaults.standard.bool(forKey: seenKey) else { return }
        UserDefaults.standard.set(true, forKey: seenKey)

        let panel = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 360),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        panel.title = "NotchFlow"
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(
            rootView: WelcomeView(onClose: { [weak panel] in panel?.close() })
        )
        let closer = ModalCloser()
        panel.delegate = closer
        self.closer = closer
        panel.center()
        // The mouse can sit on an external display: the welcome must open on
        // the screen with the menu bar, where macOS always shows it.
        if let main = NSScreen.screens.first(where: { screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == CGMainDisplayID()
        }) {
            panel.setFrameOrigin(NSPoint(
                x: main.frame.midX - panel.frame.width / 2,
                y: main.frame.midY - panel.frame.height / 2
            ))
        }
        window = panel

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.runModal(for: panel)
    }
}
