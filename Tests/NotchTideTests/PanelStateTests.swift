import XCTest
@testable import NotchTide

/// Page rules: swipe only walks the pages the user keeps on.
@MainActor
final class PanelStateTests: XCTestCase {
    func testStepUsesEnabledPagesOnly() {
        let state = PanelState()
        state.apply(pages: [.duo, .music])
        state.mode = .music

        state.step(1)
        XCTAssertEqual(state.mode, .duo)
    }

    func testStepWrapsBackwards() {
        let state = PanelState()
        state.apply(pages: [.music, .calendar])
        state.mode = .music

        state.step(-1)
        XCTAssertEqual(state.mode, .calendar)
    }

    func testDisablingCurrentPageMovesToFirstEnabled() {
        let state = PanelState()
        state.mode = .timer

        state.apply(pages: [.music, .calendar])
        XCTAssertEqual(state.mode, .music)
        XCTAssertEqual(state.enabledModes, [.music, .calendar])
    }

    func testEmptyPageListKeepsOnePage() {
        let state = PanelState()
        state.mode = .calendar

        state.apply(pages: [])
        XCTAssertEqual(state.enabledModes, [.duo])
        XCTAssertEqual(state.mode, .duo)
    }

    func testStepFromDisabledPageStartsAtFirst() {
        let state = PanelState()
        state.apply(pages: [.music, .timer])
        state.mode = .calendar

        state.step(1)
        XCTAssertEqual(state.mode, .music)
    }

    func testFirstOpeningPrefersDuoWithMusic() {
        let state = PanelState()
        state.resetMode(hasTrack: true)
        XCTAssertEqual(state.mode, .duo)

        state.resetMode(hasTrack: false)
        XCTAssertEqual(state.mode, .calendar)
    }
}
