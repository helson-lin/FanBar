import FanBarShared
import XCTest
@testable import FanBar

@MainActor
final class FanControllerSleepTests: XCTestCase {
    private func makeController(
        source: FakeFanReadingSource = FakeFanReadingSource()
    ) -> FanController {
        FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            refreshInterval: nil
        )
    }

    func testFullWakeToDarkWakeNeverPausesController() {
        let controller = makeController()
        var machine = SystemPowerStateMachine()

        // Display turns off while `caffeinate -s` holds the system awake in DarkWake.
        if let event = machine.handle(capabilities: SystemPowerCapabilities(rawValue: 0x0019)) {
            controller.handleSystemPowerEvent(event)
        }
        XCTAssertFalse(controller.isPausedForSleep)

        // Display turns back on without a real sleep in between.
        if let event = machine.handle(capabilities: SystemPowerCapabilities(rawValue: 0x001F)) {
            controller.handleSystemPowerEvent(event)
        }
        XCTAssertFalse(controller.isPausedForSleep)
    }

    func testRealSleepPausesControllerAcrossBackgroundDarkWakeUntilFullWake() {
        let source = FakeFanReadingSource()
        let controller = makeController(source: source)

        controller.handleSystemPowerEvent(.willSleep)
        XCTAssertTrue(controller.isPausedForSleep)

        // Readings still refresh cleanly if a tick lands while paused.
        controller.refresh()
        XCTAssertTrue(controller.isAvailable)
        XCTAssertTrue(controller.isPausedForSleep)

        // Background DarkWake after real sleep (e.g. closed-lid Power Nap) keeps proactive ticks paused.
        controller.handleSystemPowerEvent(.didWake(.dark))
        XCTAssertTrue(controller.isPausedForSleep)

        // Full user wake lifts the pause.
        controller.handleSystemPowerEvent(.didWake(.full))
        XCTAssertFalse(controller.isPausedForSleep)
    }

    func testExplicitControlSwitchDuringDarkWakeAfterSleepResumesController() {
        let controller = makeController()

        controller.handleSystemPowerEvent(.willSleep)
        controller.handleSystemPowerEvent(.didWake(.dark))
        XCTAssertTrue(controller.isPausedForSleep)

        // Explicit user or CLI mode command during headless wake clears the sleep pause.
        controller.setFixedRPM(2_000)
        XCTAssertFalse(controller.isPausedForSleep)

        // Same for setAutomatic and setCoolingPreset.
        controller.handleSystemPowerEvent(.willSleep)
        controller.handleSystemPowerEvent(.didWake(.dark))
        controller.setAutomatic()
        XCTAssertFalse(controller.isPausedForSleep)

        controller.handleSystemPowerEvent(.willSleep)
        controller.handleSystemPowerEvent(.didWake(.dark))
        controller.setCoolingPreset(.builtIn(.performance))
        XCTAssertFalse(controller.isPausedForSleep)
    }
}
