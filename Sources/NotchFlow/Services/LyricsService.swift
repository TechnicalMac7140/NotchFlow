import Combine
import Foundation

/// Finds time-synced lyrics for the current track.
/// Source: lrclib.net, a free and open lyrics database. No account or key.
@MainActor
final class LyricsService: ObservableObject {
    struct Key: Equatable {
        var title: String
        var artist: String
        var album: String
        var duration: Int

        init(track: NowPlayingTrack) {
            title = track.title.trimmingCharacters(in: .whitespacesAndNewlines)
            artist = track.artist.trimmingCharacters(in: .whitespacesAndNewlines)
            album = track.album.trimmingCharacters(in: .whitespacesAndNewlines)
            duration = Int(track.duration.rounded())
        }

        var cacheKey: String { "\(title)|\(artist)|\(album)|\(duration)" }
    }

    @Published private(set) var lines: [LyricLine] = []

    private(set) var key: Key?
    private var task: Task<Void, Never>?
    private var cache: [String: [LyricLine]] = [:]
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 12
        session = URLSession(configuration: configuration)
    }

    /// Called on every player refresh. The key check keeps the network quiet.
    func update(_ track: NowPlayingTrack?) {
        guard let track, !track.title.isEmpty else {
            clear()
            return
        }

        let next = Key(track: track)
        guard next != key else { return }

        key = next
        task?.cancel()

        if let cached = cache[next.cacheKey] {
            lines = cached
            return
        }

        lines = []
        let session = self.session
        task = Task { [weak self] in
            let fetched = await Self.fetch(next, session: session)
            guard !Task.isCancelled, let self, self.key == next else { return }
            self.lines = fetched
            if self.cache.count > 40 { self.cache.removeAll() }
            self.cache[next.cacheKey] = fetched
        }
    }

    /// Index of the line that holds the playhead, or -1 before the first line.
    func index(at time: Double) -> Int {
        guard !lines.isEmpty else { return -1 }
        var low = 0
        var high = lines.count - 1
        var result = -1

        while low <= high {
            let middle = (low + high) / 2
            // A short lead-in makes the line arrive with the voice.
            if lines[middle].time <= time + 0.15 {
                result = middle
                low = middle + 1
            } else {
                high = middle - 1
            }
        }
        return result
    }

    func text(at index: Int) -> String? {
        guard lines.indices.contains(index) else { return nil }
        return lines[index].text
    }

    private func clear() {
        task?.cancel()
        key = nil
        lines = []
    }

    // MARK: - Network

    private static func fetch(_ key: Key, session: URLSession) async -> [LyricLine] {
        // Exact match first, then a broader search: the get endpoint is picky
        // about duration and album.
        for search in [false, true] {
            guard let raw = await request(key, search: search, session: session) else { continue }
            let parsed = LyricsParser.parse(raw).filter { !$0.text.isEmpty }
            if !parsed.isEmpty { return parsed }
        }
        return []
    }

    private static func request(_ key: Key, search: Bool, session: URLSession) async -> String? {
        let path = search ? "https://lrclib.net/api/search" : "https://lrclib.net/api/get"
        var components = URLComponents(string: path)
        var items = [
            URLQueryItem(name: "track_name", value: key.title),
            URLQueryItem(name: "artist_name", value: key.artist)
        ]
        if !key.album.isEmpty {
            items.append(URLQueryItem(name: "album_name", value: key.album))
        }
        if key.duration > 0 {
            items.append(URLQueryItem(name: "duration", value: String(key.duration)))
        }
        components?.queryItems = items

        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue("NotchFlow/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            if search {
                let songs = try JSONDecoder().decode([Song].self, from: data)
                return songs.first { !($0.syncedLyrics ?? "").isEmpty }?.syncedLyrics
            }
            return try JSONDecoder().decode(Song.self, from: data).syncedLyrics
        } catch {
            return nil
        }
    }

    private struct Song: Decodable {
        var syncedLyrics: String?
    }
}
