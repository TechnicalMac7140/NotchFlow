import AppKit
import Combine

struct ShelfItem: Identifiable, Equatable {
    let id = UUID()
    var url: URL

    var name: String { url.lastPathComponent }

    static func == (lhs: ShelfItem, rhs: ShelfItem) -> Bool {
        lhs.url == rhs.url
    }
}

/// Files parked on the shelf page for a moment. They are references: the
/// original file is never moved or copied.
@MainActor
final class ShelfModel: ObservableObject {
    static let limit = 6

    @Published private(set) var items: [ShelfItem] = []

    func add(_ urls: [URL]) {
        for url in urls where url.isFileURL {
            guard items.count < Self.limit else { return }
            guard !items.contains(where: { $0.url == url }) else { continue }
            items.append(ShelfItem(url: url))
        }
    }

    func remove(_ item: ShelfItem) {
        items.removeAll { $0.id == item.id }
    }

    func clear() {
        items.removeAll()
    }

    func icon(for item: ShelfItem) -> NSImage {
        NSWorkspace.shared.icon(forFile: item.url.path)
    }
}
