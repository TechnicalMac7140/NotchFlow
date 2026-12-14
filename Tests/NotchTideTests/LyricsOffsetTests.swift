import XCTest
@testable import NotchTide

/// Manual lyric shift: positive moves the lines later.
final class LyricsOffsetTests: XCTestCase {
    private let lines = [
        LyricLine(time: 10, text: "A"),
        LyricLine(time: 20, text: "B")
    ]

    func testIndexWithoutOffset() {
        XCTAssertEqual(LyricsTimeline.index(lines: lines, at: 5), -1)
        XCTAssertEqual(LyricsTimeline.index(lines: lines, at: 10.1), 0)
        XCTAssertEqual(LyricsTimeline.index(lines: lines, at: 21), 1)
    }

    func testPositiveOffsetDelaysTheLines() {
        XCTAssertEqual(LyricsTimeline.index(lines: lines, at: 10.1, offset: 2), -1)
        XCTAssertEqual(LyricsTimeline.index(lines: lines, at: 12.1, offset: 2), 0)
    }

    func testNegativeOffsetShowsTheLinesEarlier() {
        XCTAssertEqual(LyricsTimeline.index(lines: lines, at: 8.2, offset: -2), 0)
    }

    func testEmptyLinesHaveNoIndex() {
        XCTAssertEqual(LyricsTimeline.index(lines: [], at: 12), -1)
    }
}
