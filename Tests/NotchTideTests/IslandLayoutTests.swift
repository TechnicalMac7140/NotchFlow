import AppKit
import XCTest
@testable import NotchTide

/// Which displays carry an island, and how the lyric shift steps.
final class IslandLayoutTests: XCTestCase {
    func testAllScreensKeepsEveryDisplay() {
        XCTAssertEqual(
            IslandLayout.targetIDs(all: [1, 3], main: 1, allScreens: true, chosen: nil),
            [1, 3]
        )
    }

    func testSingleScreenUsesTheChosenDisplay() {
        XCTAssertEqual(
            IslandLayout.targetIDs(all: [1, 3], main: 1, allScreens: false, chosen: 3),
            [3]
        )
    }

    func testSingleScreenFallsBackToTheMenuBarDisplay() {
        XCTAssertEqual(
            IslandLayout.targetIDs(all: [1, 3], main: 1, allScreens: false, chosen: nil),
            [1]
        )
    }

    func testAChosenDisplayThatIsGoneFallsBackToTheMenuBar() {
        XCTAssertEqual(
            IslandLayout.targetIDs(all: [1, 3], main: 1, allScreens: false, chosen: 99),
            [1]
        )
    }

    func testNoDisplayMeansNoIsland() {
        XCTAssertEqual(
            IslandLayout.targetIDs(all: [], main: 1, allScreens: false, chosen: nil),
            []
        )
    }

    func testFullScreenWindowMatchesItsDisplay() {
        let display = CGRect(x: -183, y: -1080, width: 1920, height: 1080)
        XCTAssertTrue(IslandLayout.isFullScreen(window: display, display: display))
    }

    func testAMaximisedWindowDoesNotCount() {
        let display = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let maximised = CGRect(x: 0, y: 25, width: 1512, height: 957)
        XCTAssertFalse(IslandLayout.isFullScreen(window: maximised, display: display))
    }

    func testAFullScreenWindowOnAnotherDisplayDoesNotCount() {
        let second = CGRect(x: -183, y: -1080, width: 1920, height: 1080)
        let first = CGRect(x: 0, y: 0, width: 1512, height: 982)
        XCTAssertFalse(IslandLayout.isFullScreen(window: second, display: first))
    }
}

/// The per-track lyric shift: steps of 0.25 s, kept between -10 s and +10 s.
final class LyricsStepTests: XCTestCase {
    func testStepsToAQuarterSecond() {
        XCTAssertEqual(LyricsService.stepped(0.1), 0)
        XCTAssertEqual(LyricsService.stepped(0.13), 0.25)
        XCTAssertEqual(LyricsService.stepped(-0.13), -0.25)
    }

    func testClampsToTenSeconds() {
        XCTAssertEqual(LyricsService.stepped(12), 10)
        XCTAssertEqual(LyricsService.stepped(-12), -10)
    }
}
