import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Shelf page: park files for a moment, open them, drag them out.
struct ShelfPage: View {
    @ObservedObject var shelf: ShelfModel
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "tray.and.arrow.down")
                    .font(.system(size: 11, weight: .semibold))
                Text("Dépôt de fichiers")
                    .font(.system(size: 12, weight: .semibold))

                Spacer(minLength: 0)

                if !shelf.items.isEmpty {
                    Button("Vider") {
                        shelf.clear()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.tertiary)
                    .contentShape(Rectangle())
                }
            }
            .foregroundStyle(Theme.secondary)

            if !shelf.items.isEmpty {
                HStack(spacing: 14) {
                    ForEach(shelf.items) { item in
                        itemView(item)
                    }
                    Spacer(minLength: 0)
                }
                .frame(height: 62)
            }

            dropHint
        }
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            handleDrop(providers)
            return true
        }
    }

    private func itemView(_ item: ShelfItem) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Image(nsImage: shelf.icon(for: item))
                    .resizable()
                    .frame(width: 34, height: 34)

                Button {
                    shelf.remove(item)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Color.white.opacity(0.8), Color.black.opacity(0.8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .offset(x: 7, y: -4)
            }

            Text(item.name)
                .font(.system(size: 9))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 60)
        }
        .onTapGesture {
            NSWorkspace.shared.open(item.url)
        }
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider()
        }
        .help(item.url.path)
    }

    private var dropHint: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(
                isTargeted ? Color.white.opacity(0.55) : Color.white.opacity(0.16),
                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
            )
            .frame(height: shelf.items.isEmpty ? 92 : 30)
            .overlay {
                Label(
                    shelf.items.isEmpty ? "Glissez des fichiers ici" : "Déposer encore",
                    systemImage: "plus"
                )
                .font(.system(size: 10))
                .foregroundStyle(isTargeted ? Theme.primary : Theme.tertiary)
            }
    }

    private func handleDrop(_ providers: [NSItemProvider]) {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let value = item as? URL {
                    url = value
                } else {
                    url = nil
                }

                guard let url else { return }
                Task { @MainActor in
                    shelf.add([url])
                }
            }
        }
    }
}
