import FanBarShared
import XCTest
@testable import FanBar

@MainActor
final class FanControlContinuityTests: XCTestCase {
    private var savedDefaults: [String: Any] = [:]
    private var savedDuration: Any?
    private var now = Date()
    private var service = FanBarServiceStatus.enabled
    private let helper = FakeFanControlClient()
    private let source = FakeFanReadingSource(cpuCelsius: 58)

    override func setUp() async throws {
        savedDefaults = StartupPresetTestFixture.saveAndClearStandardDefaults()
        savedDuration = UserDefaults.standard.object(forKey: "fanbar.automaticRestoreDuration")
        UserDefaults.standard.removeObject(forKey: "fanbar.automaticRestoreDuration")
    }

    override func tearDown() async throws {
        UserDefaults.standard.set(savedDuration, forKey: "fanbar.automaticRestoreDuration")
        StartupPresetTestFixture.restoreStandardDefaults(savedDefaults)
    }

    private func makeController(widget: FanController.WidgetSnapshotDestination = .disabled) -> FanController {
        let clock = { [weak self] in self?.now ?? .distantPast }
        return FanController(
            fixedRPMDefaults: nil, notificationCenter: nil, widgetSnapshotDestination: widget,
            makeReadingSource: { [source] in source }, readUsage: { SystemUsage() }, refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(
                defaults: nil, readHelperStatus: { [weak self] in self?.service ?? .unavailable },
                skipHelperMigration: true, now: clock
            ),
            helperClient: helper,
            systemPowerRuntime: SystemPowerRuntime(
                startObserver: { _ in nil }, now: clock, reapplyDelay: 0.01, thermalState: { .nominal }
            )
        )
    }

    private func waitUntil(_ condition: () -> Bool, line: UInt = #line) async {
        let limit = Date().addingTimeInterval(1)
        while !condition(), Date() < limit {
            await Task.yield()
        }
        XCTAssertTrue(condition(), line: line)
    }

    private func settle(_ controller: FanController) async {
        await waitUntil { !controller.isBusy && !controller.isCurveWritePending }
    }

    private func sample(_ controller: FanController, _ modes: [UInt8], after delay: Double = 2) {
        now.addTimeInterval(delay)
        source.modes = modes
        controller.refresh()
    }

    private func startCurve(_ controller: FanController) async {
        controller.setCoolingPreset(.builtIn(.balanced))
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testMixedLossAfterApprovalChangeRestoresOverTheLiveConnection() async {
        let controller = makeController()
        await startCurve(controller)
        service = .requiresApproval
        var reply: CheckedContinuation<Void, Never>?
        helper.beforeRestore = { await withCheckedContinuation { reply = $0 } }
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await waitUntil { reply != nil || controller.mode == .automatic }
        XCTAssertNotNil(reply)
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertNil(controller.controlNotice)
        reply?.resume()
        await settle(controller)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertTrue(controller.isFanOwnerKnown)
        XCTAssertEqual(controller.mode, .automatic)
    }

    func testRejectedHandBackDoesNotClaimSuccessAndExplicitRetryUpdatesEverySurface() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let controller = makeController(widget: .directory(directory))
        await startCurve(controller)
        helper.writeError = SMCError.unavailable(-1)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await settle(controller)
        sample(controller, [1, 3])
        let status = FanBarCLIRequest(action: .status)
        let failed = await CLICommandHandler.handle(status, controller: controller)
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertNil(controller.controlNotice)
        XCTAssertEqual(helper.restoreAttempts, 1)
        let issue = try XCTUnwrap(controller.fanControlIssue)
        XCTAssertEqual(issue, .unconfirmed)
        XCTAssertEqual(controller.message, issue.title.text)
        XCTAssertEqual(ControlNoticeText.unconfirmedNotification(issue).title, issue.title.text)
        XCTAssertTrue(MenuBarStatusLabel(controller: controller, displayMode: .iconOnly).accessibilityText.contains(issue.title.text))
        XCTAssertNotEqual(controller.message, FanController.unreachableServiceTitle.text)
        XCTAssertFalse(failed.ok)
        XCTAssertNil(failed.status)
        XCTAssertFalse(failed.message.contains("macOS automatic control"))
        let pending = try XCTUnwrap(FanBarWidgetSnapshot.load(containerDirectory: directory))
        XCTAssertEqual(pending.mode.rawValue, "unconfirmed")
        XCTAssertTrue(pending.isAvailable)
        XCTAssertEqual(pending.fans.count, 2)
        helper.writeError = nil
        let recovery = try XCTUnwrap(controller.modeActionFeedback?.recovery)
        controller.performRecovery(recovery)
        await settle(controller)
        let recovered = await CLICommandHandler.handle(status, controller: controller)
        XCTAssertTrue(recovered.ok)
        XCTAssertEqual(recovered.status?.mode, .automatic)
        XCTAssertTrue(controller.isFanOwnerKnown)
        XCTAssertNil(controller.modeActionFeedback)
        XCTAssertEqual(FanBarWidgetSnapshot.load(containerDirectory: directory)?.mode, .automatic)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testQuitBlocksRecoveryWhileRestoreReplyIsPending() async {
        let controller = makeController()
        controller.setFixedRPM(2_400)
        await settle(controller)
        var reply: CheckedContinuation<Void, Never>?
        helper.beforeRestore = { await withCheckedContinuation { reply = $0 } }
        sample(controller, [3, 3])
        var terminated = false
        let reset = helper.onConnectionReset
        controller.quit { terminated = true }
        await waitUntil { reply != nil }
        reset?()
        controller.quit { XCTFail("Quit must be idempotent") }
        sample(controller, [3, 3])
        await waitUntil { !controller.isCurveWritePending }
        XCTAssertEqual(helper.fixedWrites, [2_400])
        XCTAssertFalse(terminated)
        reply?.resume()
        await waitUntil { terminated }
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testQuitCancelsCorrectionAlreadyQueuedOnMainActor() async {
        let controller = makeController()
        await startCurve(controller)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        var terminated = false
        controller.quit { terminated = true }
        await waitUntil { terminated }
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testQuitTimeoutAndLateRestoreCompleteExactlyOnce() async {
        let controller = makeController()
        await startCurve(controller)
        var reply: CheckedContinuation<Void, Never>?
        helper.beforeRestore = { await withCheckedContinuation { reply = $0 } }
        var completions = 0
        controller.quit(timeout: 10_000_000) { completions += 1 }
        await waitUntil { reply != nil && completions == 1 }
        reply?.resume()
        await waitUntil { self.helper.restoreCount == 1 }
        await Task.yield()
        XCTAssertEqual(completions, 1)
    }

    func testConnectedRejectionAfterLostServiceUpdatesOnlyTheMatchingBanner() async {
        let controller = makeController()
        await startCurve(controller)
        helper.writeError = HelperClientError(message: "offline", isConnectionFailure: true)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await settle(controller)
        await waitUntil { self.helper.restoreAttempts >= 2 }
        XCTAssertEqual(controller.fanControlIssue, .serviceUnavailable)
        let status = FanBarCLIRequest(action: .status)
        let offline = await CLICommandHandler.handle(status, controller: controller)
        XCTAssertFalse(offline.ok)
        XCTAssertNil(offline.status)
        XCTAssertEqual(offline.message, UnconfirmedHandBack.Issue.serviceUnavailable.cliMessage)
        helper.writeError = SMCError.unavailable(-1)
        sample(controller, [1, 3], after: 31)
        await waitUntil { controller.fanControlIssue == .unconfirmed }
        XCTAssertEqual(controller.modeActionFeedback?.recovery, .retry(.restore))
        helper.writeError = nil
        sample(controller, [1, 3], after: 31)
        await waitUntil { controller.isFanOwnerKnown }
        XCTAssertNil(controller.modeActionFeedback)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testRejectedReleaseAfterApprovalChangeStaysUnknownUntilConfirmed() async {
        let controller = makeController()
        await startCurve(controller)
        service = .requiresApproval
        helper.writeError = SMCError.unavailable(-1)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.connectedRestoreCount, 1)
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertNil(controller.controlNotice)
        helper.writeError = nil
        service = .enabled
        sample(controller, [3, 3], after: 31)
        await waitUntil { controller.isFanOwnerKnown }
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testNineSecondGapsDoNotRestartTheUnverifiedControlTimeout() async {
        let controller = makeController()
        await startCurve(controller)
        source.cpuCelsius = 95
        for _ in 0..<10 {
            sample(controller, [1], after: 9)
            await settle(controller)
        }
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.fractionWrites.count, 1)
        XCTAssertEqual(controller.mode, .automatic)
    }

    func testSuccessfulEditBreaksPreWriteLossEvidence() async {
        let controller = makeController()
        await startCurve(controller)
        sample(controller, [1, 3])
        now.addTimeInterval(1.8)
        controller.setCurveHysteresisCelsius(3)
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        sample(controller, [1, 3], after: 0.3)
        await settle(controller)
        sample(controller, [1, 1])
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertEqual(helper.restoreCount, 0)
    }

    func testSuccessfulEditDoesNotRestoreSpentAttempt() async {
        let controller = makeController()
        await startCurve(controller)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        controller.setCurveHysteresisCelsius(3)
        await settle(controller)
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 3)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    func testSlowMixedReadDoesNotDelayReleaseAfterApprovalChanges() async {
        let controller = makeController()
        await startCurve(controller)
        service = .requiresApproval
        source.onModeRead = { [weak self] in self?.now.addTimeInterval(3) }
        sample(controller, [1, 3])
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.connectedRestoreCount, 1)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testContinuousSlowMixedReadsCannotPostponeReleaseIndefinitely() async {
        let controller = makeController()
        await startCurve(controller)
        source.onModeRead = { [weak self] in self?.now.addTimeInterval(3) }
        for _ in 0..<18 {
            sample(controller, [1, 3])
            await settle(controller)
        }
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testConsecutiveStalePairsReleaseEvenWhenEveryFirstSampleIsFast() async {
        let controller = makeController()
        await startCurve(controller)
        for _ in 0..<2 {
            source.onModeRead = nil
            sample(controller, [1, 3])
            source.onModeRead = { [weak self] in self?.now.addTimeInterval(3) }
            sample(controller, [1, 3])
            await settle(controller)
        }
        XCTAssertEqual(helper.restoreCount, 1)
        XCTAssertEqual(helper.fractionWrites.count, 1)
    }

    func testSlowReadDiscardsOldTemperatureWithoutSpendingRetry() async {
        let controller = makeController()
        await startCurve(controller)
        sample(controller, [1, 3])
        source.onModeRead = { [weak self] in self?.now.addTimeInterval(3) }
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 1)
        source.onModeRead = nil
        source.cpuCelsius = 87
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 1)
        sample(controller, [1, 3])
        await settle(controller)
        XCTAssertEqual(helper.fractionWrites.count, 2)
        XCTAssertEqual(helper.fractionWrites.last, controller.curveProfile.fraction(at: 87))
    }
}
