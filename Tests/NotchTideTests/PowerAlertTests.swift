import XCTest
@testable import NotchTide

/// Battery alert rules: one alert per event, never on the launch reading.
@MainActor
final class PowerAlertTests: XCTestCase {
    /// Same code path as the 2 s alert, with a delay short enough for tests.
    private func makeAlert() -> PowerAlert {
        PowerAlert(visibleSeconds: 0.08)
    }

    func testLaunchWhilePluggedStaysQuiet() {
        let alert = makeAlert()
        alert.evaluate(level: 80, pluggedIn: true)
        XCTAssertFalse(alert.isVisible)
        XCTAssertNil(alert.kind)
        XCTAssertEqual(alert.level, 80)
    }

    func testLaunchOnBatteryStaysQuiet() {
        let alert = makeAlert()
        alert.evaluate(level: 50, pluggedIn: false)
        XCTAssertFalse(alert.isVisible)
        XCTAssertEqual(alert.level, 50)
    }

    func testPlugInShowsCharging() {
        let alert = makeAlert()
        alert.evaluate(level: 50, pluggedIn: false)
        alert.evaluate(level: 50, pluggedIn: true)
        XCTAssertTrue(alert.isVisible)
        XCTAssertEqual(alert.kind, .charging)
        XCTAssertEqual(alert.level, 50)
    }

    func testPlugInAtFullShowsChargingOnly() {
        let alert = makeAlert()
        alert.evaluate(level: 100, pluggedIn: false)
        alert.evaluate(level: 100, pluggedIn: true)
        XCTAssertEqual(alert.kind, .charging)
    }

    func testUnplugStaysQuiet() {
        let alert = makeAlert()
        alert.evaluate(level: 90, pluggedIn: true)
        alert.evaluate(level: 90, pluggedIn: false)
        XCTAssertFalse(alert.isVisible)
    }

    func testAlertHidesByItself() async throws {
        let alert = makeAlert()
        alert.evaluate(level: 50, pluggedIn: false)
        alert.evaluate(level: 50, pluggedIn: true)
        XCTAssertTrue(alert.isVisible)

        try await Task.sleep(for: .seconds(0.2))
        XCTAssertFalse(alert.isVisible)
        XCTAssertNil(alert.kind)
    }

    func testFullShowsOnce() async throws {
        let alert = makeAlert()
        alert.evaluate(level: 98, pluggedIn: true)
        alert.evaluate(level: 100, pluggedIn: true)
        XCTAssertEqual(alert.kind, .full)

        try await Task.sleep(for: .seconds(0.2))
        XCTAssertFalse(alert.isVisible)

        alert.evaluate(level: 100, pluggedIn: true)
        XCTAssertFalse(alert.isVisible)
    }

    func testLowShowsAtTwentyThenAtTen() async throws {
        let alert = makeAlert()
        alert.evaluate(level: 50, pluggedIn: false)
        alert.evaluate(level: 20, pluggedIn: false)
        XCTAssertEqual(alert.kind, .low)

        try await Task.sleep(for: .seconds(0.2))
        alert.evaluate(level: 19, pluggedIn: false)
        XCTAssertFalse(alert.isVisible)

        alert.evaluate(level: 10, pluggedIn: false)
        XCTAssertEqual(alert.kind, .low)
    }

    func testLowThresholdAlreadyPassedIsNotAnnounced() {
        let alert = makeAlert()
        alert.evaluate(level: 15, pluggedIn: false) // Launch: 20 is behind us.
        alert.evaluate(level: 12, pluggedIn: false)
        XCTAssertFalse(alert.isVisible)
    }
}
