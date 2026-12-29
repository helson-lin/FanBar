import FanBarShared
import XCTest
@testable import FanBar

/// A helper over an anonymous XPC listener that can hold writes and restores
/// so tests can deterministically reproduce races across suspension points.
private final class ControlledFakeHelper: NSObject, NSXPCListenerDelegate, FanBarHelperProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private let listener = NSXPCListener.anonymous()
    private var clients: [NSXPCConnection] = []
    private var rpmWrites: [Int] = []
    private var fractionWrites: [Float] = []
    private var restoreRequests = 0
    private var completedRestores = 0
    private var _refusals = 0
    private var _holdWrites = false
    private var _holdRestores = false
    private var _restoreError: String?
    private var heldWriteReplies: [@Sendable (Bool, String?) -> Void] = []
    private var heldRestoreReplies: [@Sendable (Bool, String?) -> Void] = []

    var refusals: Int {
        get { lock.withLock { _refusals } }
        set { lock.withLock { _refusals = newValue } }
    }

    var holdWrites: Bool {
        get { lock.withLock { _holdWrites } }
        set { lock.withLock { _holdWrites = newValue } }
    }

    var holdRestores: Bool {
        get { lock.withLock { _holdRestores } }
        set { lock.withLock { _holdRestores = newValue } }
    }

    var restoreError: String? {
        get { lock.withLock { _restoreError } }
        set { lock.withLock { _restoreError = newValue } }
    }

    var fixedWrites: [Int] { lock.withLock { rpmWrites } }
    var curveWrites: [Float] { lock.withLock { fractionWrites } }
    var restoreCallCount: Int { lock.withLock { restoreRequests } }
    var handBacks: Int { lock.withLock { completedRestores } }

    override init() {
        super.init()
        listener.delegate = self
        listener.resume()
    }

    func makeConnection() -> NSXPCConnection {
        NSXPCConnection(listenerEndpoint: listener.endpoint)
    }

    func exit() {
        let dropped = lock.withLock {
            defer {
                clients = []
                heldWriteReplies = []
                heldRestoreReplies = []
            }
            return clients
        }
        dropped.forEach { $0.invalidate() }
    }

    func exitForGood() {
        listener.invalidate()
        exit()
    }

    func releaseHeldWrites(success: Bool = true, error: String? = nil) {
        let replies = lock.withLock {
            defer { heldWriteReplies = [] }
            return heldWriteReplies
        }
        replies.forEach { $0(success, error) }
    }

    func releaseHeldRestores(success: Bool = true, error: String? = nil) {
        let replies = lock.withLock {
            defer { heldRestoreReplies = [] }
            if success { completedRestores += heldRestoreReplies.count }
            return heldRestoreReplies
        }
        replies.forEach { $0(success, error) }
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        let refused = lock.withLock {
            defer { _refusals = max(0, _refusals - 1) }
            return _refusals > 0
        }
        guard !refused else { return false }
        connection.exportedInterface = NSXPCInterface(with: FanBarHelperProtocol.self)
        connection.exportedObject = self
        lock.withLock { clients.append(connection) }
        connection.resume()
        return true
    }

    func getFanCount(reply: @escaping @Sendable (Bool, Int, String?) -> Void) {
        reply(true, 1, nil)
    }

    func getFan(_ index: Int, reply: @escaping @Sendable (Bool, Float, Float, Float, Bool, String?) -> Void) {
        reply(true, 3_000, 1_200, 6_000, true, nil)
    }

    func setAllFans(rpm: Float, reply: @escaping @Sendable (Bool, String?) -> Void) {
        let shouldHold = lock.withLock {
            rpmWrites.append(Int(rpm))
            if _holdWrites {
                heldWriteReplies.append(reply)
                return true
            }
            return false
        }
        if !shouldHold { reply(true, nil) }
    }

    func setCoolingFraction(_ fraction: Float, reply: @escaping @Sendable (Bool, String?) -> Void) {
        lock.withLock { fractionWrites.append(fraction) }
        reply(true, nil)
    }

    func setCoolingPreset(_ rawValue: Int, reply: @escaping @Sendable (Bool, String?) -> Void) {
        reply(true, nil)
    }

    func setAllFansToEightyPercent(reply: @escaping @Sendable (Bool, String?) -> Void) {
        reply(true, nil)
    }

    func restoreAutomatic(reply: @escaping @Sendable (Bool, String?) -> Void) {
        let outcome: (hold: Bool, error: String?) = lock.withLock {
            restoreRequests += 1
            if _holdRestores {
                heldRestoreReplies.append(reply)
                return (true, nil)
            }
            if let error = _restoreError {
                return (false, error)
            }
            completedRestores += 1
            return (false, nil)
        }
        if !outcome.hold { reply(outcome.error == nil, outcome.error) }
    }

    func getBuildVersion(reply: @escaping @Sendable (String) -> Void) {
        reply("1")
    }
}

private final class MutableThermalReadingSource: FanReadingSource {
    var cpuCelsius: Double? = 60
    var gpuCelsius: Double? = 55
    var ssdCelsius: Double? = 35

    func fans() throws -> [FanReading] {
        [FanReading(index: 0, minimumRPM: 1_200, currentRPM: 1_850, maximumRPM: 6_000, isManual: false)]
    }

    func thermalReading(at date: Date) -> ThermalReading {
        ThermalReading(sampledAt: date, cpuCelsius: cpuCelsius, gpuCelsius: gpuCelsius, ssdCelsius: ssdCelsius)
    }
}

@MainActor
final class HelperConnectionLossEdgeTests: XCTestCase {
    private let restoreDurationKey = "fanbar.automaticRestoreDuration"
    private var savedDefaults: [String: Any] = [:]
    private var savedRestoreDuration: Any?
    private var helperStatus = FanBarServiceStatus.enabled
    private var sendPowerEvent: (@MainActor @Sendable (SystemPowerEvent) -> Void)?
    private var clockOffset: TimeInterval = 0

    override func setUp() async throws {
        savedDefaults = StartupPresetTestFixture.saveAndClearStandardDefaults()
        savedRestoreDuration = UserDefaults.standard.object(forKey: restoreDurationKey)
        UserDefaults.standard.removeObject(forKey: restoreDurationKey)
    }

    override func tearDown() async throws {
        UserDefaults.standard.set(savedRestoreDuration, forKey: restoreDurationKey)
        StartupPresetTestFixture.restoreStandardDefaults(savedDefaults)
    }

    private func makeClient(_ helper: ControlledFakeHelper) -> HelperClient {
        HelperClient(requestTimeout: 3, makeConnection: { helper.makeConnection() })
    }

    private func makeController(
        _ helper: ControlledFakeHelper,
        client: HelperClient? = nil,
        source: FanReadingSource = MutableThermalReadingSource(),
        reapplyDelay: TimeInterval = 0.05,
        restoreAfter: TimeInterval? = nil
    ) -> FanController {
        FanController(
            automaticRestoreTestInterval: restoreAfter,
            fixedRPMDefaults: nil,
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(
                defaults: nil, readHelperStatus: { self.helperStatus }, skipHelperMigration: true
            ),
            helperClient: client ?? makeClient(helper),
            systemPowerRuntime: SystemPowerRuntime(
                startObserver: { self.sendPowerEvent = $0; return nil },
                now: { Date().addingTimeInterval(self.clockOffset) },
                reapplyDelay: reapplyDelay
            )
        )
    }

    private func wait(_ what: String, until condition: () -> Bool) async {
        for _ in 0..<400 where !condition() {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertTrue(condition(), what)
    }

    private func settle() async {
        try? await Task.sleep(nanoseconds: 300_000_000)
    }

    private func holdFixedSpeed(_ controller: FanController, _ helper: ControlledFakeHelper) async {
        let before = helper.fixedWrites.count
        controller.setFixedRPM(3_000)
        await wait("fixed speed active") { controller.mode == .fixed(3_000) && !controller.isBusy }
        XCTAssertEqual(helper.fixedWrites.count, before + 1)
        XCTAssertEqual(helper.fixedWrites.last, 3_000)
    }

    // MARK: P1 — Wake timer race and disabled lost service

    func testDisabledLostServiceIsResolvedBeforeRestoreTimerFiresOnWake() async throws {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper, reapplyDelay: 0.05, restoreAfter: 0.3)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        sendPowerEvent(.willSleep)
        helper.exit()
        await settle()
        XCTAssertEqual(controller.mode, .fixed(3_000))

        // Disable the service right before wake so the test proves wake re-reads service status.
        helperStatus = .requiresApproval
        sendPowerEvent(.didWake(.full))
        try? await Task.sleep(nanoseconds: 400_000_000)

        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertFalse(controller.isFanOwnerKnown, "ownership stays unknown until a helper confirms hand-back")
        guard case .handedBack(.fixed(3_000), .serviceStopped, _, _) = controller.controlNotice else {
            return XCTFail("expected serviceStopped notice, got \(String(describing: controller.controlNotice))")
        }
        XCTAssertEqual(helper.handBacks, 0)

        helperStatus = .enabled
        clockOffset = 31
        controller.refresh()
        await wait("hand-back confirmed once service is re-enabled") { helper.handBacks == 1 && controller.isFanOwnerKnown }
    }

    func testAutomaticRequestedDuringSleepWithDisabledLostServiceKeepsOwnerUnknown() async throws {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        sendPowerEvent(.willSleep)
        helperStatus = .requiresApproval
        helper.exit()
        await settle()

        controller.setAutomatic()
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertNil(controller.controlNotice, "user-requested Automatic suppresses the unsolicited notice")
        XCTAssertEqual(helper.handBacks, 0)

        helperStatus = .enabled
        sendPowerEvent(.didWake(.full))
        controller.refresh()
        await wait("hand-back confirmed after wake") { helper.handBacks == 1 && controller.isFanOwnerKnown }
    }

    // MARK: P1 — Curve reapply survives missing temperature sample

    func testCurveReapplicationSurvivesMissingTemperatureSampleAndReturnsAtSameTemperature() async {
        let helper = ControlledFakeHelper()
        let source = MutableThermalReadingSource()
        let controller = makeController(helper, source: source, reapplyDelay: 0.05)
        controller.setCoolingPreset(.builtIn(.balanced))
        await wait("curve active") { controller.mode == .temperatureCurve && !controller.isBusy }
        XCTAssertEqual(helper.curveWrites.count, 1)
        let initialFraction = helper.curveWrites[0]

        // CPU/GPU drop out while SSD still reads during the forced reapply after helper exit.
        source.cpuCelsius = nil
        source.gpuCelsius = nil
        source.ssdCelsius = 35
        controller.refresh()
        helper.exit()
        await settle()
        XCTAssertEqual(helper.curveWrites.count, 1)

        // Restore the exact original temperature: deadband must not suppress the pending reapply.
        source.cpuCelsius = 60
        source.gpuCelsius = 55
        controller.refresh()
        await wait("curve output reapplied at same temperature") { helper.curveWrites.count == 2 }
        XCTAssertEqual(helper.curveWrites, [initialFraction, initialFraction])

        // Once reapplied, steady refreshes are suppressed by the deadband again.
        for _ in 0..<5 {
            controller.refresh()
        }
        await settle()
        XCTAssertEqual(helper.curveWrites.count, 2)
    }

    // MARK: P1 — Busy checks do not exhaust recovery budget

    func testBusyFailedSwitchPreservesRecoveryAndReappliesPriorFixedSpeed() async {
        let helper = ControlledFakeHelper()
        let client = makeClient(helper)
        let controller = makeController(helper, client: client, reapplyDelay: 0.15)
        await holdFixedSpeed(controller, helper)

        helper.holdWrites = true
        helper.exit()
        await wait("client observed exit") { client.isConnectionLost }
        controller.setFixedRPM(4_000)
        await wait("4000 RPM switch reached helper") { helper.fixedWrites == [3_000, 4_000] }
        XCTAssertTrue(controller.isBusy)

        // Hold busy past reapplyDelay so the scheduled reapply defers, then drop the unanswered connection.
        await settle()
        helper.holdWrites = false
        helper.exit()

        await wait("prior 3000 RPM session reapplied after failed switch") {
            helper.fixedWrites == [3_000, 4_000, 3_000] && !controller.isBusy
        }
        XCTAssertEqual(controller.mode, .fixed(3_000))
    }

    func testBusyFailedSwitchReconcilesSessionWhenHelperRemainsUnreachable() async {
        let helper = ControlledFakeHelper()
        let client = makeClient(helper)
        let controller = makeController(helper, client: client, reapplyDelay: 0.15)
        await holdFixedSpeed(controller, helper)

        helper.holdWrites = true
        helper.exit()
        await wait("client observed exit") { client.isConnectionLost }
        controller.setFixedRPM(4_000)
        await wait("4000 RPM switch reached helper") { helper.fixedWrites == [3_000, 4_000] }

        await settle()
        helper.exitForGood()

        await wait("session ends cleanly instead of staying stuck at 3000 RPM") {
            controller.mode == .automatic && !controller.isBusy
        }
        guard case .handedBack(.fixed(3_000), .serviceStopped, _, _) = controller.controlNotice else {
            return XCTFail("expected serviceStopped notice, got \(String(describing: controller.controlNotice))")
        }
        XCTAssertFalse(controller.isFanOwnerKnown)
    }

    func testSuccessfulSwitchSupersedesPendingRecovery() async {
        let helper = ControlledFakeHelper()
        let client = makeClient(helper)
        let controller = makeController(helper, client: client, reapplyDelay: 0.15)
        await holdFixedSpeed(controller, helper)

        helper.holdWrites = true
        helper.exit()
        await wait("client observed exit") { client.isConnectionLost }
        controller.setFixedRPM(4_000)
        await wait("4000 RPM switch reached helper") { helper.fixedWrites == [3_000, 4_000] }

        await settle()
        helper.holdWrites = false
        helper.releaseHeldWrites(success: true)
        await wait("4000 RPM switch completed") { controller.mode == .fixed(4_000) && !controller.isBusy }
        await settle()

        XCTAssertEqual(helper.fixedWrites, [3_000, 4_000], "successful switch must not be overwritten by old speed")
        XCTAssertTrue(controller.isFanOwnerKnown)
    }

    func testFailedAutomaticRestoreAfterWakeDoesNotReplayOldManualSpeed() async throws {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper, reapplyDelay: 0.05)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        sendPowerEvent(.willSleep)
        sendPowerEvent(.didWake(.full))

        // Helper answers with an SMC refusal to restoreAutomatic while wake reapply is pending.
        helper.restoreError = "SMC write failed"
        controller.setAutomatic()
        await wait("restore failed") { !controller.isBusy && controller.modeActionFeedback?.kind == .failure }
        await settle()

        XCTAssertEqual(helper.fixedWrites, [3_000], "failed Automatic restore must not replay the prior speed")
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure, "restore-failure banner must stay visible")
        XCTAssertEqual(controller.modeActionFeedback?.isRisk, true)
    }

    func testEarlyCancelledCompatibilityTestDoesNotConfirmUnknownOwner() async {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        helper.refusals = .max
        helper.exit()
        controller.setAutomatic()
        await wait("unconfirmed automatic state") { controller.mode == .automatic && !controller.isBusy && !controller.isFanOwnerKnown }
        await settle()

        helper.refusals = 0
        controller.testCompatibilityControl()
        controller.cancelCompatibilityControlTest()
        await wait("cancelled compatibility test settled") { !controller.isBusy }

        XCTAssertEqual(helper.handBacks, 0)
        XCTAssertFalse(controller.isFanOwnerKnown, "an early-cancelled test never restored automatic control")
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure)
    }

    // MARK: P2 — Coalesce pending hand-backs and recheck state after suspension

    func testQueuedUnconfirmedHandBackDoesNotSendAfterEnteringSleep() async throws {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        helper.refusals = .max
        helper.exit()
        controller.setAutomatic()
        await wait("unconfirmed automatic state") { controller.mode == .automatic && !controller.isBusy && !controller.isFanOwnerKnown }
        await settle()

        helper.refusals = 0
        clockOffset = 31
        // Queue the retry and immediately enter sleep before the spawned Task runs.
        controller.refresh()
        sendPowerEvent(.willSleep)
        await settle()

        XCTAssertEqual(helper.restoreCallCount, 0, "queued retry must recheck sleep before sending")
        XCTAssertFalse(controller.isFanOwnerKnown)

        sendPowerEvent(.didWake(.full))
        controller.refresh()
        await wait("hand-back sends once awake") { helper.handBacks == 1 && controller.isFanOwnerKnown }
    }

    func testInFlightUnconfirmedHandBackCoalescesAndSkipsDuplicateAfterConfirmation() async throws {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        helper.refusals = .max
        helper.exit()
        controller.setAutomatic()
        await wait("unconfirmed automatic state") { controller.mode == .automatic && !controller.isBusy && !controller.isFanOwnerKnown }
        await settle()

        helper.refusals = 0
        helper.holdRestores = true
        clockOffset = 31
        controller.refresh()
        await wait("first background restore reached helper") { helper.restoreCallCount == 1 }

        // Advance another 31s while the first restore is still in flight, then sleep and complete it.
        clockOffset = 62
        controller.refresh()
        sendPowerEvent(.willSleep)
        helper.holdRestores = false
        helper.releaseHeldRestores(success: true)
        await wait("first restore confirms ownership") { controller.isFanOwnerKnown }
        await settle()

        XCTAssertEqual(helper.restoreCallCount, 1, "at most one unconfirmed restore in flight and no duplicate after confirmation")
    }

    // MARK: P2 — Clear matching failure banner on confirmation, keep unrelated error

    func testConfirmedBackgroundRestoreClearsMatchingFailureBannerAndPreservesUnrelatedError() async {
        let helper = ControlledFakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        // Outcome 1: matching foreground restore-failure banner clears once background retry confirms.
        helper.refusals = .max
        helper.exit()
        controller.setAutomatic()
        await wait("foreground restore failed") { controller.mode == .automatic && !controller.isBusy }
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure)
        XCTAssertFalse(controller.isFanOwnerKnown)
        await settle()

        helper.refusals = 0
        clockOffset = 31
        controller.refresh()
        await wait("background restore clears matching banner") {
            helper.handBacks == 1 && controller.isFanOwnerKnown && controller.modeActionFeedback == nil
        }

        // Outcome 2: a later, unrelated failure banner stays visible after confirmation.
        await holdFixedSpeed(controller, helper)
        helper.refusals = .max
        helper.exit()
        controller.setAutomatic()
        await wait("second foreground restore failed") { controller.mode == .automatic && !controller.isBusy }
        await settle()

        controller.setCustomFixedRPM(99_999)
        let unrelatedMessage = controller.modeActionFeedback?.message
        XCTAssertNotNil(unrelatedMessage)

        helper.refusals = 0
        clockOffset = 62
        controller.refresh()
        await wait("second background restore confirms") { helper.handBacks == 2 && controller.isFanOwnerKnown }
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure)
        XCTAssertEqual(controller.modeActionFeedback?.message, unrelatedMessage, "unrelated failure banner remains visible")
    }
}
