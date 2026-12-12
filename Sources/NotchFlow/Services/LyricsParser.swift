import Foundation

/// One timed line of an LRC file.
struct LyricLine: Equatable, Codable {
    var time: Double
    var text: String
}

/// Line lookup shared by the player view and the tests.
enum LyricsTimeline {
    /// Index of the line under the playhead, or -1 before the first line.
    /// A positive offset moves the lyrics later, to fix a late file.
    static func index(lines: [LyricLine], at time: Double, offset: Double = 0) -> Int {
        guard !lines.isEmpty else { return -1 }
        let adjusted = time - offset
        var low = 0
        var high = lines.count - 1
        var result = -1

        while low <= high {
            let middle = (low + high) / 2
            // A short lead-in makes the line arrive with the voice.
            if lines[middle].time <= adjusted + 0.15 {
                result = middle
                low = middle + 1
            } else {
                high = middle - 1
            }
        }
        return result
    }
}

/// Reads the LRC format used by lrclib.net: `[mm:ss.xx] text`.
/// A line can hold several timestamps, for a repeated chorus.
enum LyricsParser {
    static func parse(_ raw: String) -> [LyricLine] {
        let cleaned = raw.replacingOccurrences(of: "\u{FEFF}", with: "")
        var result: [LyricLine] = []

        for rawLine in cleaned.components(separatedBy: .newlines) {
            var rest = Substring(rawLine)
            var times: [Double] = []

            // Metadata tags like [ar:...] are stripped, not kept.
            while rest.first == "[" {
                guard let close = rest.firstIndex(of: "]") else { break }
                let tag = rest[rest.index(after: rest.startIndex)..<close]
                if let time = timestamp(tag) { times.append(time) }
                rest = rest[rest.index(after: close)...]
            }

            guard !times.isEmpty else { continue }
            let text = rest.trimmingCharacters(in: .whitespaces)
            for time in times {
                result.append(LyricLine(time: time, text: text))
            }
        }

        return result.sorted { $0.time < $1.time }
    }

    private static func timestamp(_ tag: Substring) -> Double? {
        let parts = tag.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let minutes = Double(parts[0]),
              let seconds = Double(parts[1].replacingOccurrences(of: ",", with: "."))
        else { return nil }
        guard minutes >= 0, seconds >= 0 else { return nil }
        return minutes * 60 + seconds
    }
}
