import XCTest
@testable import NotchFlow

/// LRC checks for the lyrics shown under the track.
final class LyricsParserTests: XCTestCase {
    func testParsesTimedLines() {
        let lines = LyricsParser.parse("[00:12.00] Hello\n[00:15.50] World")
        XCTAssertEqual(
            lines,
            [LyricLine(time: 12, text: "Hello"), LyricLine(time: 15.5, text: "World")]
        )
    }

    func testOneLineWithSeveralTimestamps() {
        let lines = LyricsParser.parse("[00:10.00][01:00.00] Chorus")
        XCTAssertEqual(lines.map(\.time), [10, 60])
        XCTAssertEqual(lines.map(\.text), ["Chorus", "Chorus"])
    }

    func testMetadataTagsAreIgnored() {
        let lines = LyricsParser.parse("[ar:Radiohead]\n[ti:Creep]\n[00:01.00] First")
        XCTAssertEqual(lines, [LyricLine(time: 1, text: "First")])
    }

    func testCommaDecimalAndBOM() {
        let lines = LyricsParser.parse("\u{FEFF}[00:05,25] A")
        XCTAssertEqual(lines.first?.time ?? 0, 5.25, accuracy: 0.001)
        XCTAssertEqual(lines.first?.text, "A")
    }

    func testSortsOutOfOrderLines() {
        let lines = LyricsParser.parse("[00:20.00] B\n[00:10.00] A")
        XCTAssertEqual(lines.map(\.text), ["A", "B"])
    }

    func testInvalidLinesAreSkipped() {
        let lines = LyricsParser.parse("plain text\n[00:03.00] Kept\n[xx:yy] Dropped")
        XCTAssertEqual(lines.map(\.text), ["Kept"])
    }
}

/// Title cleanup before a lyric search on lrclib.
final class LyricsSearchTitleTests: XCTestCase {
    func testRemovesVersionNoteInParentheses() {
        XCTAssertEqual(LyricsService.searchTitle("Creep (Remastered)"), "Creep")
        XCTAssertEqual(LyricsService.searchTitle("Song (Live at Wembley)"), "Song")
    }

    func testRemovesGuestAndBrackets() {
        XCTAssertEqual(LyricsService.searchTitle("Song (feat. Someone)"), "Song")
        XCTAssertEqual(LyricsService.searchTitle("Song [Deluxe Edition]"), "Song")
    }

    func testRemovesDashSuffix() {
        XCTAssertEqual(LyricsService.searchTitle("Song - Live"), "Song")
        XCTAssertEqual(LyricsService.searchTitle("Song - Remastered 2011"), "Song")
    }

    func testKeepsNormalTitles() {
        XCTAssertEqual(LyricsService.searchTitle("Bohemian Rhapsody"), "Bohemian Rhapsody")
        XCTAssertEqual(LyricsService.searchTitle("Love (Is All We Need)"), "Love (Is All We Need)")
        XCTAssertEqual(LyricsService.searchTitle("Stay (With Me)"), "Stay (With Me)")
        XCTAssertEqual(LyricsService.searchTitle("  Space  "), "Space")
    }
}
