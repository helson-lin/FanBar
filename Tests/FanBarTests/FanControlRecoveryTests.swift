import FanBarShared
import XCTest
@testable import FanBar

@MainActor
final class FanControlRecoveryTests: XCTestCase {
    private var savedDefaults: [String: Any] = [:]
    private var time = Date()
    private var serviceStatus = FanBarServiceStatus.enabled
    private let source = FakeFanReadingSource(cpuCelsius: 58)
    private let helper = FakeFanControlClient()

    override func setUp() async throws {
        savedDefaults = StartupPresetTestFixture.saveAndClearStandardDefaults()
    }

    override func tearDown() async throws {
        StartupPresetTestFixture.restoreStandardDefaults(savedDefaults)
    }

    private func makeController(thermal: ProcessInfo.ThermalState = .nominal) -> FanController {
        let clock = { [weak self] in self?.time ?? .distantPast }
        return FanController(
            fixedRPMDefaults: nil,
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { [source] in source },
            readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(
                defaults: nil, readHelperStatus: { [weak self] in self?.serviceStatus ?? .unavailable },
                skipHelperMigration: true, now: clock
            ),
            helperClient: helper,
            systemPowerRuntime: SystemPowerRuntime(
                startObserver: { _ in nil }, now: clock, reapplyDelay: 0.01, thermalState: { thermal }
            )
        )
    }

    private func tick(_ controller: FanController, modes: [UInt8]) async {
        time.addTimeInterval(2)
        source.modes = modes
        controller.refresh()
        await settle(controller)
    }

    private func settle(_ controller: FanController) async {
        for _ in 0..<100 {
            await Task.yield()
            if !controller.isBusy, !controller.isCurveWritePending { break }
        }
        XCTAssertFalse(controller.isBusy || controller.isCurveWritePending)
    }

    func testFlatCurveRecoversBothFansAfterConfirmedModeLoss() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        controller.setAutomaticRestoreDuration(.oneHour)
        let deadline = controller.automaticRestoreDeadline
        XCTAssertNotNil(deadline)
        let first = helper.fractionWrites
        XCTAssertEqual(first.count, 1)
        await tick(controller, modes: [1, 1])
        time.addTimeInterval(20)
        await tick(controller, modes: [1, 3])
        XCTAssertEqual(helper.fractionWrites, first)
        await tick(controller, modes: [1, 3])
        XCTAssertEqual(helper.fractionWrites, first + first)
        XCTAssertEqual(controller.automaticRestoreDeadline, deadline)
        for _ in 0..<4 {
            await tick(controller, modes: [1, 1])
        }
        XCTAssertEqual(helper.fractionWrites, first + first)
        XCTAssertEqual(helper.restoreCount, 0)
    }

    func testReapplyUsesCurrentCurveTemperatureAndPersistentLossHandsBack() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        await tick(controller, modes: [0, 0])
        source.cpuCelsius = 82
        await tick(controller, modes: [0, 0])
        XCTAssertEqual(helper.fractionWrites.last, controller.curveProfile.fraction(at: 82))
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertNil(controller.automaticRestoreDeadline)
        guard case .handedBack(_, .controlLost, _, _) = controller.controlNotice else {
            return XCTFail("Expected a visible hand-back notice")
        }
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fractionWrites.count, 2)
        controller.handleNotificationResponse(action: HandBackNotification.turnOnAgainAction, request: HandBackNotification.endedIdentifier)
        await settle(controller)
        XCTAssertEqual(controller.mode, .temperatureCurve)
        XCTAssertEqual(helper.fractionWrites.count, 3)
    }

    func testFixedRecoveryPreservesDeadlineAndStopsWhenUserSelectsAutomatic() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        controller.setAutomaticRestoreDuration(.oneHour)
        let deadline = controller.automaticRestoreDeadline
        await tick(controller, modes: [0, 1])
        await tick(controller, modes: [0, 1])
        XCTAssertEqual(helper.fixedWrites, [2_400, 2_400])
        XCTAssertEqual(controller.automaticRestoreDeadline, deadline)
        controller.setAutomatic()
        await settle(controller)
        for _ in 0..<3 {
            await tick(controller, modes: [0, 0])
        }
        XCTAssertEqual(helper.fixedWrites.count, 2)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testSeriousThermalPressureDoesNotForceControl() async {
        let controller = makeController(thermal: .serious)
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [0, 0])
        await tick(controller, modes: [0, 0])
        XCTAssertEqual(helper.fixedWrites, [2_400])
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testZeroOutputNeverTriggersForcedZeroOnLoss() async {
        source.cpuCelsius = 30
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites, [0])
        await tick(controller, modes: [1, 1])
        XCTAssertEqual(helper.restoreCount, 0)
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fractionWrites, [0])
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testMissingTemperatureDoesNotReplayOldTarget() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        await tick(controller, modes: [0, 0])
        source.cpuCelsius = nil
        await tick(controller, modes: [0, 0])
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testTimerExpirySuppressesReacquisition() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        controller.setAutomaticRestoreDuration(.fifteenMinutes)
        await tick(controller, modes: [0, 0])
        time.addTimeInterval(901)
        await tick(controller, modes: [0, 0])
        XCTAssertEqual(helper.fixedWrites, [2_400])
    }

    func testSleepBeforeScheduledRecoveryPreventsTheWrite() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [0, 0])
        time.addTimeInterval(2)
        controller.refresh()
        controller.handleSystemPowerEvent(.willSleep)
        await tick(controller, modes: [0, 0])
        await tick(controller, modes: [0, 0])
        XCTAssertEqual(helper.fixedWrites, [2_400])
    }

    func testExplicitAutomaticCancelsQueuedRecovery() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        await tick(controller, modes: [3, 3])
        time.addTimeInterval(2)
        controller.refresh()
        controller.setAutomatic()
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(controller.mode, .automatic)
    }

    func testRefusedCurveRecoveryHandsBackWithoutForcingAnotherWrite() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        var attempts = 0
        helper.beforeFractionWrite = { attempts += 1 }
        await tick(controller, modes: [3, 3])
        helper.manualWriteError = SMCError.unavailable(-1)
        await tick(controller, modes: [3, 3])
        helper.manualWriteError = nil
        for _ in 0..<4 {
            await tick(controller, modes: [2, 2])
        }
        XCTAssertEqual(attempts, 1)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testFixedRecoveryRefusalEndsSession() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        helper.manualWriteError = SMCError.unavailable(-1)
        await tick(controller, modes: [0, 3])
        await tick(controller, modes: [0, 3])
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testSleepingDuringFixedCorrectionDoesNotLiftSleepPause() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        helper.beforeFixedWrite = { [weak controller] in controller?.handleSystemPowerEvent(.willSleep) }
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        controller.handleSystemPowerEvent(.didWake(.dark))
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertTrue(controller.isPausedForSleep)
        XCTAssertEqual(helper.fixedWrites, [2_400, 2_400])
        XCTAssertEqual(helper.restoreCount, 0)
    }

    func testFullWakeReappliesSessionButDoesNotRearmCorrectionBudget() async throws {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        controller.handleSystemPowerEvent(.willSleep)
        controller.handleSystemPowerEvent(.didWake(.full))
        for _ in 0..<100 where helper.fixedWrites.count < 3 {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        await settle(controller)
        XCTAssertEqual(helper.fixedWrites.count, 3)
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fixedWrites.count, 3)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testMixedFailuresDoNotFreezeCurveIndefinitely() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        for modes: [UInt8] in [[1, 3], [1, 2], [1, 3], [1]] {
            await tick(controller, modes: modes)
        }
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testUnavailableFanSamplesHandBackWithoutARecoveryWrite() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        source.error = SMCError.unavailable(-1)
        for _ in 0..<3 {
            await tick(controller, modes: [3, 3])
        }
        XCTAssertEqual(helper.fixedWrites, [2_400])
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testFailedAutomaticRequestCannotResurrectPreviousManualSpeed() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [1, 3])
        helper.writeError = SMCError.unavailable(-1)
        controller.setAutomatic()
        await settle(controller)
        XCTAssertFalse(controller.isFanOwnerKnown)
        helper.writeError = nil
        for _ in 0..<3 {
            await tick(controller, modes: [3, 3])
        }
        XCTAssertEqual(helper.fixedWrites, [2_400])
        XCTAssertEqual(controller.mode, .automatic)
    }

    func testMissingFanCannotConfirmLossForADualFanSession() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [1, 3])
        source.readings = Array(source.readings.prefix(1))
        for _ in 0..<3 {
            await tick(controller, modes: [3])
        }
        XCTAssertEqual(helper.fixedWrites, [2_400])
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testSingleFanSessionCanRecover() async {
        source.readings = Array(source.readings.prefix(1))
        helper.fanReadings = source.readings
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [3])
        await tick(controller, modes: [3])
        XCTAssertEqual(helper.fixedWrites, [2_400, 2_400])
    }
}

// MARK: - Changes between observation and the queued correction

extension FanControlRecoveryTests {
    func testApprovalStatusAloneDoesNotFreezeACurveOrAllowCorrectiveTakeover() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        serviceStatus = .requiresApproval
        controller.refreshServiceStatus()
        source.cpuCelsius = 92
        await tick(controller, modes: [1, 1])
        XCTAssertEqual(controller.helperState, .requiresApproval)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertGreaterThan(helper.fractionWrites.last ?? 0, helper.fractionWrites.first ?? 0)
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertTrue(controller.isFanOwnerKnown)
        XCTAssertEqual(helper.connectedRestoreCount, 1)
        XCTAssertEqual(helper.restoreCount, 1)
        serviceStatus = .enabled
        controller.refreshServiceStatus()
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertTrue(controller.isFanOwnerKnown)
    }

    func testRecoveryRechecksApprovalInsideTheStatusCacheInterval() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        controller.refreshServiceStatus()
        await tick(controller, modes: [3, 3])
        time.addTimeInterval(2)
        controller.refresh()
        // The helper remains connected, but approval changed before the queued write.
        serviceStatus = .requiresApproval
        await settle(controller)
        XCTAssertEqual(controller.helperState, .requiresApproval)
        XCTAssertEqual(helper.fixedWrites, [2_400])
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.connectedRestoreCount, 1)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertTrue(controller.isFanOwnerKnown)
    }

    func testRecoveryRechecksSupersededSampleBeforeWriting() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        await tick(controller, modes: [3, 3])
        time.addTimeInterval(2)
        controller.refresh()
        source.error = SMCError.unavailable(-1)
        controller.refresh()
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 1)
        source.error = nil
        source.cpuCelsius = 82
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertEqual(helper.fractionWrites.last, controller.curveProfile.fraction(at: 82))
    }

    func testRecoveryRechecksDelayBeforeWriting() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [3, 3])
        time.addTimeInterval(2)
        controller.refresh()
        time.addTimeInterval(30)
        await settle(controller)
        XCTAssertEqual(helper.fixedWrites, [2_400])
    }

    func testEditorSetActiveStartsANewSessionAfterRecoveryWasSpent() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        controller.setAutomatic()
        await settle(controller)
        controller.selectCoolingCurvePreset(.builtIn(.balanced), enableControl: true)
        await settle(controller)
        let deadline = controller.automaticRestoreDeadline
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(controller.mode, .temperatureCurve)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(controller.automaticRestoreDeadline, deadline)
    }

    func testEditorSetActiveRetainsLocalFanCountWhenHelperSeesOneFan() async {
        helper.fanReadings = Array(helper.fanReadings.prefix(1))
        let controller = makeController()
        controller.selectCoolingCurvePreset(.builtIn(.balanced), enableControl: true)
        await settle(controller)
        source.readings = helper.fanReadings
        for _ in 0..<3 {
            await tick(controller, modes: [3])
        }
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testEditorSetActiveCannotForgetAFanBetweenRefreshes() async {
        helper.fanReadings = Array(helper.fanReadings.prefix(1))
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        controller.setAutomaticRestoreDuration(.oneHour)
        let deadline = controller.automaticRestoreDeadline
        XCTAssertNotNil(deadline)
        time.addTimeInterval(30)
        // The helper has replaced the displayed readings with its shorter list.
        controller.selectCoolingCurvePreset(.builtIn(.balanced), enableControl: true)
        await settle(controller)
        XCTAssertEqual(controller.automaticRestoreDeadline, deadline)
        source.readings = helper.fanReadings
        for _ in 0..<3 {
            await tick(controller, modes: [3])
        }
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testDiscoveringAnotherFanRequiresTwoCompleteLossSamples() async {
        let both = source.readings
        source.readings = Array(both.prefix(1))
        helper.fanReadings = source.readings
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [3])
        source.readings = both
        await tick(controller, modes: [1, 3])
        XCTAssertEqual(helper.fixedWrites, [2_400])
        await tick(controller, modes: [1, 3])
        XCTAssertEqual(helper.fixedWrites, [2_400, 2_400])
    }

    func testDiscoveringAnotherFanCannotGrantASecondCorrection() async {
        let both = source.readings
        source.readings = Array(both.prefix(1))
        helper.fanReadings = source.readings
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        await tick(controller, modes: [3])
        await tick(controller, modes: [3])
        for _ in 0..<29 {
            await tick(controller, modes: [1])
        }
        source.readings = both
        await tick(controller, modes: [1, 1])
        await tick(controller, modes: [1, 1])
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fixedWrites, [2_400, 2_400])
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testReselectingTheActiveCurveWithoutEnablingDoesNotRearmRecovery() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        controller.selectCoolingCurvePreset(.builtIn(.balanced))
        await settle(controller)
        let writes = helper.fractionWrites.count
        await tick(controller, modes: [3, 3])
        await tick(controller, modes: [3, 3])
        XCTAssertEqual(helper.fractionWrites.count, writes)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testHelperSeesASecondFanThatWasMissingAtCurveActivation() async {
        source.readings = Array(source.readings.prefix(1))
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        for _ in 0..<3 {
            await tick(controller, modes: [3])
        }
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testHelperFillsAnEmptyFanCountAtActivation() async {
        source.readings = []
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        source.readings = helper.fanReadings
        for _ in 0..<3 {
            await tick(controller, modes: [1, 1])
        }
        XCTAssertEqual(controller.mode, .fixed(2_400))
        XCTAssertEqual(helper.restoreCount, 0)
    }

    func testFailedHandBackStopsReapplyingAndLeavesOwnershipUnconfirmed() async {
        let controller = makeController()
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        for _ in 0..<3 {
            await tick(controller, modes: [0, 0])
        }
        helper.writeError = SMCError.unavailable(-1)
        await tick(controller, modes: [0, 0])
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure)
    }
}
