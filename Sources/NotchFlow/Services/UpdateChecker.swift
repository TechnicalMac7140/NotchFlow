import AppKit

/// Looks for a newer release on GitHub. The repository is public, so the
/// releases API answers without a token. When GitHub cannot answer (no network),
/// the releases page opens in the browser instead.
@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    static let repository = "TechnicalMac7140/NotchFlow"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0"
    }

    private var isChecking = false

    func check() {
        guard !isChecking else { return }
        isChecking = true

        Task {
            defer { isChecking = false }
            let latest = await latestRelease()
            let current = Self.version

            if let latest, latest.tag != "v\(current)" {
                let alert = NSAlert()
                alert.messageText = "La version \(latest.name) est disponible"
                alert.informativeText = "Vous utilisez la version \(current). La nouvelle version est sur GitHub."
                alert.addButton(withTitle: "Ouvrir la page des versions")
                alert.addButton(withTitle: "Plus tard")
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn {
                    openReleases()
                }
            } else if latest != nil {
                let alert = NSAlert()
                alert.messageText = "NotchFlow est à jour"
                alert.informativeText = "Version \(current)."
                alert.addButton(withTitle: "OK")
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
            } else {
                // No network, or GitHub did not answer.
                let alert = NSAlert()
                alert.messageText = "Vérification impossible"
                alert.informativeText = "GitHub n'a pas répondu. Vérifiez la connexion, ou ouvrez la page des versions dans le navigateur."
                alert.addButton(withTitle: "Ouvrir la page")
                alert.addButton(withTitle: "Annuler")
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn {
                    openReleases()
                }
            }
        }
    }

    private func latestRelease() async -> (tag: String, name: String)? {
        guard let url = URL(string: "https://api.github.com/repos/\(Self.repository)/releases")
        else { return nil }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("NotchFlow/\(Self.version)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 8

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            let releases = try JSONDecoder().decode([Release].self, from: data)
            guard let release = releases.first(where: { !$0.draft }) else { return nil }
            return (release.tagName, release.name ?? release.tagName)
        } catch {
            return nil
        }
    }

    private func openReleases() {
        guard let url = URL(string: "https://github.com/\(Self.repository)/releases") else { return }
        NSWorkspace.shared.open(url)
    }

    private struct Release: Decodable {
        var tagName: String
        var name: String?
        var draft: Bool

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case name
            case draft
        }
    }
}
