import FanBarShared
import XCTest
@testable import FanBar

extension FanControlContinuityTests {
    func testAutomaticPreemptsQueuedCurveEdit() async {
        let controller = makeController()
        await startCurve(controller)
        controller.setCurveHysteresisCelsius(4)
        XCTAssertTrue(controller.isCurveWritePending)
        controller.setAutomatic()
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testDeadlinePreemptsQueuedCurveEdit() async {
        let controller = makeController()
        await startCurve(controller)
        controller.setAutomaticRestoreDuration(.fifteenMinutes)
        controller.setCurveHysteresisCelsius(4)
        XCTAssertTrue(controller.isCurveWritePending)
        sample(controller, [1, 3], after: 901)
        XCTAssertTrue(controller.isBusy)
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testLostServiceInvalidatesQueuedCurveEdit() async {
        let controller = makeController()
        await startCurve(controller)
        controller.setCurveHysteresisCelsius(4)
        XCTAssertTrue(controller.isCurveWritePending)
        service = .requiresApproval
        helper.isConnectionLost = true
        controller.refreshServiceStatus()
        await settle(controller)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertEqual(helper.fractionAttempts, 1)
    }

    func testLateLockoutFailureCannotStartRecoveryDuringTimedRelease() async {
        let controller = makeController()
        await startCurve(controller)
        controller.setAutomaticRestoreDuration(.fifteenMinutes)
        helper.manualWriteError = HelperClientError(
            message: HelperControlFailure(code: .unlockTimeout, fanIndex: 0, message: "timeout").encodedReply()
        )
        for edit in 1..<SMCWriteLockoutBreaker.threshold {
            controller.setCurveHysteresisCelsius(Double(edit))
            await settle(controller)
        }
        var reply: CheckedContinuation<Void, Never>?
        helper.beforeFractionWrite = { await withCheckedContinuation { reply = $0 } }
        controller.setCurveHysteresisCelsius(5)
        await waitUntil { reply != nil }
        XCTAssertEqual(helper.fractionAttempts, SMCWriteLockoutBreaker.threshold + 1)
        sample(controller, [1, 3], after: 901)
        XCTAssertTrue(controller.isBusy)
        reply?.resume()
        await settle(controller)
        // Entering lockout recovery would issue a second hand-back before scheduling the retry.
        XCTAssertEqual(helper.restoreAttempts, 1)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertNil(controller.automaticRestoreDeadline)
    }

    func testCorrectionConsumesOnlyEditsMadeBeforeSubmission() async {
        let controller = makeController()
        await startCurve(controller)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        XCTAssertTrue(controller.isCurveWritePending)
        controller.setCurveHysteresisCelsius(4)
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 2)
    }

    func testEditDuringCorrectionIsAppliedAfterReply() async {
        let controller = makeController()
        await startCurve(controller)
        var reply: CheckedContinuation<Void, Never>?
        helper.beforeFractionWrite = { await withCheckedContinuation { reply = $0 } }
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await waitUntil { reply != nil }
        controller.setCurveHysteresisCelsius(4)
        helper.beforeFractionWrite = nil
        reply?.resume()
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 3)
    }

    func testEditWaitsForNewReadingWhenEveryTemperatureIsMissing() async {
        let controller = makeController()
        await startCurve(controller)
        source.cpuCelsius = nil
        sample(controller, [1, 1])
        controller.setCurveHysteresisCelsius(4)
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 1)
        source.cpuCelsius = 90
        sample(controller, [1, 1])
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 2)
        XCTAssertGreaterThan(helper.fractionWrites.last ?? 0, helper.fractionWrites.first ?? 0)
    }

    func testWakeAfterRevokedApprovalOnlyReleasesControl() async {
        let controller = makeController()
        await startCurve(controller)
        controller.handleSystemPowerEvent(.willSleep)
        service = .requiresApproval
        controller.handleSystemPowerEvent(.didWake(.full))
        await waitUntil { self.helper.connectedRestoreCount == 1 }
        await settle(controller)
        XCTAssertEqual(helper.fractionAttempts, 1)
        XCTAssertEqual(controller.mode, .automatic)
    }

    private func failedCompatibilityRelease() async -> FanController {
        let controller = makeController()
        helper.beforeRestore = { [weak self] in self?.helper.writeError = SMCError.unavailable(-1) }
        controller.testCompatibilityControl()
        await waitUntil { !self.helper.fixedWrites.isEmpty }
        // Cancel the readback delay. The test must still try to release twice.
        controller.cancelCompatibilityControlTest()
        await settle(controller)
        XCTAssertTrue(controller.compatibilityControlNeedsRestore)
        XCTAssertEqual(helper.restoreAttempts, 2)
        helper.beforeRestore = nil
        helper.writeError = nil
        return controller
    }

    func testCompatibilityFailureRequiresConfirmedReleaseBeforeCLISuccess() async {
        let controller = await failedCompatibilityRelease()
        service = .requiresApproval
        let status = await CLICommandHandler.handle(.init(action: .status), controller: controller)
        XCTAssertFalse(status.ok)
        XCTAssertNil(status.status)
        helper.writeError = SMCError.unavailable(-1)
        let refused = await CLICommandHandler.handle(.init(action: .automatic), controller: controller)
        XCTAssertFalse(refused.ok)
        XCTAssertTrue(controller.compatibilityControlNeedsRestore)
        helper.writeError = nil
        let restored = await CLICommandHandler.handle(.init(action: .automatic), controller: controller)
        XCTAssertTrue(restored.ok)
        XCTAssertEqual(helper.connectedRestoreCount, 2)
        XCTAssertFalse(controller.compatibilityControlNeedsRestore)
        XCTAssertTrue(controller.isFanOwnerKnown)
    }

    func testQuitRetriesFailedCompatibilityReleaseOverExistingConnection() async {
        let controller = await failedCompatibilityRelease()
        service = .requiresApproval
        var terminated = false
        controller.quit { terminated = true }
        await waitUntil { terminated }
        XCTAssertEqual(helper.connectedRestoreCount, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testBackgroundReleaseClearsCompatibilityWarning() async {
        let controller = await failedCompatibilityRelease()
        sample(controller, [1, 1], after: 31)
        await waitUntil { self.helper.restoreCount == 1 }
        XCTAssertFalse(controller.compatibilityControlNeedsRestore)
        XCTAssertTrue(controller.isFanOwnerKnown)
    }

    func testCompatibilityRetriesRejectPartialOrManualReadback() async {
        let controller = await failedCompatibilityRelease()
        let automatic = helper.fanReadings
        helper.fanReadings = [FanReading(index: 0, minimumRPM: 1200, currentRPM: 1800, maximumRPM: 6000, isManual: true),
                              automatic[1]]
        sample(controller, [1, 1], after: 31)
        await waitUntil { self.helper.restoreCount == 1 }
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertTrue(controller.compatibilityControlNeedsRestore)
        service = .requiresApproval
        helper.fanReadings = [automatic[0]]
        let partial = await CLICommandHandler.handle(.init(action: .automatic), controller: controller)
        XCTAssertFalse(partial.ok)
        XCTAssertTrue(controller.compatibilityControlNeedsRestore)
        helper.fanReadings = automatic
        let complete = await CLICommandHandler.handle(.init(action: .automatic), controller: controller)
        XCTAssertTrue(complete.ok)
        XCTAssertFalse(controller.compatibilityControlNeedsRestore)
    }

    func testApprovalRevokedDuringCompatibilityTestRestrictsBothReleases() async {
        let controller = makeController()
        controller.testCompatibilityControl()
        await waitUntil { !self.helper.fixedWrites.isEmpty }
        service = .requiresApproval
        helper.writeError = SMCError.unavailable(-1)
        controller.cancelCompatibilityControlTest()
        await settle(controller)
        XCTAssertEqual(helper.connectedRestoreCount, 2)
        XCTAssertFalse(controller.isFanOwnerKnown)
    }

    func testCompatibilityReleaseIncludesFanDiscoveredDuringTest() async {
        let bothFans = source.readings
        source.readings = [bothFans[0]]
        helper.fanReadings = source.readings
        let controller = makeController()
        controller.testCompatibilityControl()
        await waitUntil { !self.helper.fixedWrites.isEmpty }
        source.readings = bothFans
        controller.refresh()
        controller.cancelCompatibilityControlTest()
        await settle(controller)
        XCTAssertEqual(helper.restoreAttempts, 2)
        XCTAssertTrue(controller.compatibilityControlNeedsRestore)
        XCTAssertFalse(controller.isFanOwnerKnown)
        helper.fanReadings = bothFans
        controller.setAutomatic()
        await settle(controller)
        XCTAssertTrue(controller.isFanOwnerKnown)
        XCTAssertFalse(controller.compatibilityControlNeedsRestore)
    }
}
