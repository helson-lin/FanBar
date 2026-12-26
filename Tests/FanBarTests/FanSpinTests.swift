import XCTest
@testable import FanBar

final class FanSpinTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000)

    func testANewSpeedContinuesFromTheCurrentAngle() {
        var spin = FanSpin()
        spin.follow(rpm: 1_000, at: start)
        XCTAssertEqual(spin.period, 2.4, accuracy: 0.001)

        let later = start.addingTimeInterval(3) // One and a quarter turns.
        spin.follow(rpm: 5_000, at: later)
        XCTAssertEqual(spin.period, 0.48, accuracy: 0.001)
        XCTAssertEqual(spin.startAngle, 90, accuracy: 0.001)
        XCTAssertEqual(spin.angle(at: later), 90, accuracy: 0.001)
        XCTAssertEqual(spin.angle(at: later.addingTimeInterval(0.12)), 180, accuracy: 0.001)
    }

    func testSmallSpeedChangesDoNotRestartTheTurn() {
        var spin = FanSpin()
        spin.follow(rpm: 2_000, at: start)
        let running = spin
        spin.follow(rpm: 2_100, at: start.addingTimeInterval(2))
        XCTAssertEqual(spin, running)
    }

    func testSlowDriftIsFollowedOnceItAddsUp() {
        var spin = FanSpin()
        for step in 0...20 {
            spin.follow(rpm: 2_000 + step * 50, at: start.addingTimeInterval(Double(step) * 2))
        }
        XCTAssertGreaterThan(spin.rpm, 2_700)
    }

    func testAStoppedFanHoldsItsAngleAndStartsFromIt() {
        var spin = FanSpin()
        spin.follow(rpm: 1_000, at: start)
        spin.follow(rpm: 0, at: start.addingTimeInterval(0.6))
        XCTAssertEqual(spin.angle(at: start.addingTimeInterval(60)), 90, accuracy: 0.001)

        // Below 600 RPM the period is capped, so only the stop check can see this start.
        spin.follow(rpm: 300, at: start.addingTimeInterval(60))
        XCTAssertEqual(spin.rpm, 300)
        XCTAssertEqual(spin.startAngle, 90, accuracy: 0.001)
    }
}
