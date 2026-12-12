import XCTest
@testable import NotchFlow

@MainActor
final class TimerModelTests: XCTestCase {
    func testClockFormatting() {
        XCTAssertEqual(TimerModel.clock(65), "1:05")
        XCTAssertEqual(TimerModel.clock(0), "0:00")
        XCTAssertEqual(TimerModel.clock(299.4), "5:00")
        XCTAssertEqual(TimerModel.clock(-4), "0:00")
    }

    func testPresetSetsRemaining() {
        let timer = TimerModel()
        timer.set(minutes: 10)

        XCTAssertEqual(timer.total, 600)
        XCTAssertEqual(timer.remaining, 600)
        XCTAssertFalse(timer.isRunning)
        XCTAssertFalse(timer.finished)
    }

    func testResetRestoresTotal() {
        let timer = TimerModel(minutes: 1)
        timer.start()
        XCTAssertTrue(timer.isRunning)

        timer.reset()
        XCTAssertEqual(timer.remaining, 60)
        XCTAssertFalse(timer.isRunning)
        XCTAssertFalse(timer.finished)
    }

    func testPauseKeepsRemaining() {
        let timer = TimerModel(minutes: 1)
        timer.start()
        timer.pause()

        XCTAssertFalse(timer.isRunning)
        XCTAssertEqual(timer.remaining, 60, accuracy: 1.5)
    }

    func testStartingTwiceKeepsOneRun() {
        let timer = TimerModel(minutes: 1)
        timer.start()
        timer.start()

        XCTAssertTrue(timer.isRunning)
        timer.reset()
    }
}
