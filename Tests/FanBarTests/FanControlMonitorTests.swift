import XCTest
@testable import FanBar

final class FanControlMonitorTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 12345)

    private func read(_ values: [String: [UInt8]], count: Int = 2) -> [UInt8]? {
        FanModeReadback.modes(count: count) { key in
            guard let bytes = values[key] else { throw SMCError.unsupportedKey(key, 0x10084) }
            return bytes
        }
    }

    func testReadbackSupportsBothPerFanSpellingsAndLegacyMasks() {
        XCTAssertEqual(read(["F0md": [1], "F1md": [3], "F0Md": [0]]), [1, 3])
        XCTAssertEqual(read(["F0Md": [1], "F1Md": [0]]), [1, 0])
        XCTAssertEqual(read(["F0Md": [1]], count: 1), [1])
        XCTAssertEqual(read(["FS! ": [0, 2]]), [0, 1])
        XCTAssertEqual(read(["FS! ": [3]]), [1, 1])
        XCTAssertNil(read([:], count: 0))
        XCTAssertNil(read([:], count: 9))
        XCTAssertNil(read([:]))
    }

    func testIncompleteAndFailedReadsCannotFallThroughToAnotherKeyFamily() {
        XCTAssertNil(read(["F0md": [1], "F1Md": [1], "FS! ": [3]]))
        XCTAssertNil(read(["F0md": [], "FS! ": [3]]))
        XCTAssertNil(read(["F0md": [1], "F1md": [0, 1]]))
        XCTAssertNil(read(["FS! ": []]))
        XCTAssertNil(FanModeReadback.modes(count: 2) { key in
            if key == "F0md" { throw SMCError.unavailable(-1) }
            return [0]
        })
    }

    func testSingleStaleReadAndRapidRefreshCannotTriggerAWrite() {
        var monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([0], count: 1, now: start), .wait)
        XCTAssertEqual(monitor.observe([0], count: 1, now: start.addingTimeInterval(0.5)), .wait)
        XCTAssertEqual(monitor.observe([1], count: 1, now: start.addingTimeInterval(2)), .normal)
        XCTAssertEqual(monitor.observe([0], count: 1, now: start.addingTimeInterval(25)), .wait)
        XCTAssertEqual(monitor.observe([0], count: 1, now: start.addingTimeInterval(27)), .reapply)
    }

    func testUnknownModesBreakTheLossStreakAndNeverRequestManualControl() {
        var monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([0, 0], count: 2, now: start), .wait)
        XCTAssertEqual(monitor.observe(nil, count: 2, now: start.addingTimeInterval(2)), .wait)
        XCTAssertEqual(monitor.observe([0, 0], count: 2, now: start.addingTimeInterval(4)), .handBack)
        monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([1], count: 2, now: start.addingTimeInterval(6)), .wait)
        XCTAssertEqual(monitor.observe([1, 2], count: 2, now: start.addingTimeInterval(8)), .wait)
        XCTAssertEqual(monitor.observe([], count: 0, now: start.addingTimeInterval(10)), .handBack)
    }

    func testLongGapCannotConfirmLossOrRearmTheMonitor() {
        var monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([3], count: 1, now: start), .wait)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(9)), .handBack)
        monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([3], count: 1, now: start), .wait)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(2)), .reapply)
        XCTAssertEqual(monitor.observe([1], count: 1, now: start.addingTimeInterval(4)), .normal)
        XCTAssertEqual(monitor.observe([1], count: 1, now: start.addingTimeInterval(70)), .normal)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(72)), .wait)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(74)), .handBack)
    }

    func testHealthySampleSeparatesDiscardedTargets() {
        var monitor = FanControlMonitor()
        for offset in [0.0, 10.0] {
            let time = start.addingTimeInterval(offset)
            XCTAssertEqual(monitor.observe([1, 3], count: 2, now: time), .wait)
            XCTAssertEqual(monitor.observe([1, 3], count: 2, now: time.addingTimeInterval(3)), .reapply)
            XCTAssertEqual(monitor.discardUnsentRecovery(at: time.addingTimeInterval(3)), .wait)
            XCTAssertEqual(monitor.observe([1, 1], count: 2, now: time.addingTimeInterval(5)), .normal)
        }
    }

    func testDisconnectClearsStreakButCannotGrantAnotherRetry() {
        var monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([3], count: 1, now: start), .wait)
        monitor.interrupt()
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(2)), .wait)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(4)), .reapply)
        monitor.interrupt()
        XCTAssertEqual(monitor.observe([0], count: 1, now: start.addingTimeInterval(6)), .wait)
        XCTAssertEqual(monitor.observe([0], count: 1, now: start.addingTimeInterval(8)), .handBack)
    }

    func testBriefRecoveryDoesNotRearmButSustainedOwnershipDoes() {
        var monitor = FanControlMonitor()
        XCTAssertEqual(monitor.observe([3], count: 1, now: start), .wait)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(2)), .reapply)
        XCTAssertEqual(monitor.observe([1], count: 1, now: start.addingTimeInterval(4)), .normal)
        var stable = monitor
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(6)), .wait)
        XCTAssertEqual(monitor.observe([3], count: 1, now: start.addingTimeInterval(8)), .handBack)
        for seconds in stride(from: 6, through: 64, by: 2) {
            XCTAssertEqual(stable.observe([1], count: 1, now: start.addingTimeInterval(Double(seconds))), .normal)
        }
        XCTAssertEqual(stable.observe([0], count: 1, now: start.addingTimeInterval(66)), .wait)
        XCTAssertEqual(stable.observe([0], count: 1, now: start.addingTimeInterval(68)), .reapply)
    }
}
