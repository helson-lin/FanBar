import FanBarShared
import XCTest
@testable import FanBar

/// A helper on the other end of a real, anonymous XPC connection.
private final class FakeHelper: NSObject, NSXPCListenerDelegate, FanBarHelperProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var listener = NSXPCListener.anonymous()
    private var clients: [NSXPCConnection] = []
    private var connectionCount = 0
    private var rpmWrites: [Int] = []
    private var fractionWrites: [Float] = []
    private var restores = 0
    private var _answersReads = true
    private var _answersWrites = true
    private var _refusals = 0
    private var _writeError: String?

    var answersReads: Bool {
        get { lock.withLock { _answersReads } }
        set { lock.withLock { _answersReads = newValue } }
    }

    var answersWrites: Bool {
        get { lock.withLock { _answersWrites } }
        set { lock.withLock { _answersWrites = newValue } }
    }

    /// How many of the next connections find no helper.
    var refusals: Int {
        get { lock.withLock { _refusals } }
        set { lock.withLock { _refusals = newValue } }
    }

    var writeError: String? {
        get { lock.withLock { _writeError } }
        set { lock.withLock { _writeError = newValue } }
    }

    var connections: Int { lock.withLock { connectionCount } }
    var handBacks: Int { lock.withLock { restores } }
    var fixedWrites: [Int] { lock.withLock { rpmWrites } }
    var curveWrites: [Float] { lock.withLock { fractionWrites } }

    override init() {
        super.init()
        listener.delegate = self
        listener.resume()
    }

    func makeConnection() -> NSXPCConnection {
        lock.withLock {
            connectionCount += 1
            return NSXPCConnection(listenerEndpoint: listener.endpoint)
        }
    }

    /// The process ends; launchd would start it again on the next request.
    func exit() {
        let dropped = lock.withLock {
            defer { clients = [] }
            return clients
        }
        dropped.forEach { $0.invalidate() }
    }

    func exitForGood() {
        lock.withLock { listener }.invalidate()
        exit()
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        let isRefused = lock.withLock {
            defer { _refusals = max(0, _refusals - 1) }
            return _refusals > 0
        }
        guard !isRefused else { return false }
        connection.exportedInterface = NSXPCInterface(with: FanBarHelperProtocol.self)
        connection.exportedObject = self
        lock.withLock { clients.append(connection) }
        connection.resume()
        return true
    }

    func getFanCount(reply: @escaping @Sendable (Bool, Int, String?) -> Void) {
        if answersReads { reply(true, 1, nil) }
    }

    func getFan(_ index: Int, reply: @escaping @Sendable (Bool, Float, Float, Float, Bool, String?) -> Void) {
        reply(true, 3_000, 1_200, 6_000, true, nil)
    }

    func setAllFans(rpm: Float, reply: @escaping @Sendable (Bool, String?) -> Void) {
        lock.withLock { rpmWrites.append(Int(rpm)) }
        if answersWrites { reply(writeError == nil, writeError) }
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
        if writeError == nil { lock.withLock { restores += 1 } }
        reply(writeError == nil, writeError)
    }

    func getBuildVersion(reply: @escaping @Sendable (String) -> Void) {
        reply("1")
    }
}

private final class ResetCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.withLock { count } }
    func add() {
        lock.withLock { count += 1 }
    }
}

@MainActor
final class HelperConnectionLossTests: XCTestCase {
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

    private func makeClient(_ helper: FakeHelper, requestTimeout: TimeInterval = 3) -> HelperClient {
        HelperClient(requestTimeout: requestTimeout, makeConnection: { helper.makeConnection() })
    }

    private func makeController(
        _ helper: FakeHelper,
        reapplyDelay: TimeInterval = 0.05,
        restoreAfter: TimeInterval? = nil
    ) -> FanController {
        FanController(
            automaticRestoreTestInterval: restoreAfter,
            fixedRPMDefaults: nil,
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { FakeFanReadingSource() },
            readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(
                defaults: nil, readHelperStatus: { self.helperStatus }, skipHelperMigration: true
            ),
            helperClient: makeClient(helper),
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

    /// Long enough for the re-apply delay above to pass several times over.
    private func settle() async {
        try? await Task.sleep(nanoseconds: 400_000_000)
    }

    private func holdFixedSpeed(_ controller: FanController, _ helper: FakeHelper) async {
        controller.setFixedRPM(3_000)
        await wait("the fixed speed is on") { controller.mode == .fixed(3_000) && !controller.isBusy }
        XCTAssertEqual(helper.fixedWrites, [3_000])
    }

    func testReleaseOnlyUsesAnExistingAnsweredConnection() async throws {
        let helper = FakeHelper()
        let client = makeClient(helper)
        do {
            try await client.restoreAutomaticIfConnected()
            XCTFail("No authorized connection yet")
        } catch {
            XCTAssertTrue((error as? HelperClientError)?.isConnectionFailure == true)
        }
        XCTAssertEqual(helper.connections, 0)
        try await client.setAllFans(rpm: 2_400)
        try await client.restoreAutomaticIfConnected()
        XCTAssertEqual(helper.handBacks, 1)
        XCTAssertEqual(helper.connections, 1)
        helper.exit()
        await wait("the connection was closed") { client.isConnectionLost }
        do {
            try await client.restoreAutomaticIfConnected()
            XCTFail("A release must not create another connection")
        } catch {
            XCTAssertTrue((error as? HelperClientError)?.isConnectionFailure == true)
        }
        XCTAssertEqual(helper.connections, 1)
        XCTAssertEqual(helper.handBacks, 1)
    }

    func testSessionBoundCommandsDoNotReconnectAfterInvalidation() async throws {
        let helper = FakeHelper()
        let client = makeClient(helper)
        let session = CompatibilityControlSession(client: client, knownFanCount: { 1 }, isApproved: { true })
        _ = try await session.fans()
        try await session.setAllFans(rpm: 2400)
        try await session.setCoolingFraction(0.6)
        XCTAssertEqual(helper.fixedWrites, [2400])
        XCTAssertEqual(helper.curveWrites, [0.6])
        helper.exit()
        await wait("connection invalidated") { client.isConnectionLost }

        let readings = try? await session.fans()
        XCTAssertNil(readings)
        do {
            try await session.setAllFans(rpm: 2500)
            XCTFail("Fixed write reconnected")
        } catch {
            XCTAssertTrue((error as? HelperClientError)?.isConnectionFailure == true)
        }
        do {
            try await session.setCoolingFraction(0.7)
            XCTFail("Curve write reconnected")
        } catch {
            XCTAssertTrue((error as? HelperClientError)?.isConnectionFailure == true)
        }
        XCTAssertEqual(helper.connections, 1)
    }

    // MARK: Controller

    func testFixedSpeedIsWrittenAgainAfterTheHelperExits() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let deadline = controller.automaticRestoreDeadline

        helper.exit()
        await wait("the speed is written again") { helper.fixedWrites == [3_000, 3_000] && !controller.isBusy }

        XCTAssertEqual(controller.mode, .fixed(3_000))
        XCTAssertEqual(controller.automaticRestoreDeadline, deadline)
        XCTAssertNil(controller.controlNotice)
        XCTAssertEqual(helper.connections, 2)
    }

    func testSteadyCurveIsWrittenAgainAfterTheHelperExits() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        controller.setCoolingPreset(.builtIn(.balanced))
        await wait("the curve is on") { controller.mode == .temperatureCurve && !controller.isBusy }
        let writes = helper.curveWrites.count

        helper.exit()
        await wait("the curve output is written again") { helper.curveWrites.count == writes + 1 }

        XCTAssertEqual(helper.curveWrites.last, helper.curveWrites.first)
        XCTAssertEqual(controller.mode, .temperatureCurve)
    }

    func testCurveReestablishesAfterOneRefusedReconnection() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        controller.setCoolingPreset(.builtIn(.balanced))
        await wait("curve active") { !controller.isBusy }
        helper.refusals = 1
        helper.exit()
        await wait("second reconnect succeeded") { helper.curveWrites.count == 2 }
        XCTAssertEqual(helper.connections, 3)
        XCTAssertEqual(controller.mode, .temperatureCurve)
    }

    func testUnreachableHelperEndsCurveAfterBoundedRetries() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        controller.setCoolingPreset(.builtIn(.balanced))
        await wait("curve active") { !controller.isBusy }
        helper.refusals = .max
        helper.exit()
        await wait("curve ended and release attempted") { controller.mode == .automatic && helper.connections == 5 }
        XCTAssertFalse(controller.isFanOwnerKnown)
        XCTAssertEqual(helper.curveWrites.count, 1)
        XCTAssertNil(controller.automaticRestoreDeadline)
    }

    func testUnreachableHelperEndsTheFixedSessionWithANotice() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        helper.exitForGood()
        await wait("the session ends") { controller.mode == .automatic && !controller.isBusy }
        await settle()

        guard case .handedBack(.fixed(3_000), .serviceStopped, _, _) = controller.controlNotice else {
            return XCTFail("expected a notice, got \(String(describing: controller.controlNotice))")
        }
        XCTAssertNil(controller.automaticRestoreDeadline)
        XCTAssertNil(controller.modeActionFeedback)
        XCTAssertEqual(controller.manualControlEvidence, .requestSucceeded)
        // The first connection, three attempts and one hand-back request; then silence.
        XCTAssertEqual(helper.connections, 5)
        controller.refresh()
        XCTAssertEqual(controller.message, FanController.unreachableServiceTitle.text, "nobody confirmed the hand-back")
        XCTAssertFalse(controller.isFanOwnerKnown)
    }

    func testSwitchedOffServiceEndsTheSession() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        helperStatus = .requiresApproval
        helper.exit()
        await wait("the session ends") { controller.mode == .automatic }
        await settle()

        guard case .handedBack(.fixed(3_000), .serviceStopped, _, _) = controller.controlNotice else {
            return XCTFail("expected a notice, got \(String(describing: controller.controlNotice))")
        }
        XCTAssertEqual(helper.fixedWrites, [3_000])
        XCTAssertEqual(helper.connections, 1)

        helperStatus = .enabled
        controller.refresh()
        await wait("a helper that is back hands the fans over") { helper.handBacks == 1 }
    }

    /// The user's last word is Automatic: a helper that comes back must not get the old speed again.
    func testAutomaticChosenWhileTheHelperIsGoneIsNotOverridden() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        helper.refusals = .max
        helper.exit()
        controller.setAutomatic()
        await wait("the failed request ends the session") { controller.mode == .automatic && !controller.isBusy }
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure)
        XCTAssertNil(controller.modeActionFeedback?.safety, "nobody knows who drives the fans")
        XCTAssertNil(controller.controlNotice, "the user asked for this")
        await settle()

        helper.refusals = 0
        controller.refresh()
        await settle()
        XCTAssertEqual(helper.handBacks, 0, "asked again only at the pace of the status check")
        XCTAssertEqual(controller.message, FanController.unreachableServiceTitle.text)

        clockOffset = 31
        controller.refresh()
        await wait("the hand-back is repeated") { helper.handBacks == 1 }
        await settle()
        controller.refresh()
        XCTAssertNotEqual(controller.message, FanController.unreachableServiceTitle.text)
        XCTAssertTrue(controller.isFanOwnerKnown)
        XCTAssertEqual(helper.fixedWrites, [3_000])
        XCTAssertEqual(helper.handBacks, 1)
    }

    func testTimerEndingWhileTheHelperIsGoneIsNotOverridden() async {
        let helper = FakeHelper()
        // The repeat waits a second, so the timer always gets there first.
        let controller = makeController(helper, reapplyDelay: 1, restoreAfter: 0.3)
        await holdFixedSpeed(controller, helper)

        helper.refusals = 1
        helper.exit()
        await wait("the session ends") { controller.mode == .automatic && !controller.isBusy }
        await wait("the hand-back is repeated") { helper.handBacks == 1 }

        guard case .handedBack(.fixed(3_000), .serviceStopped, _, _) = controller.controlNotice else {
            return XCTFail("expected a notice, got \(String(describing: controller.controlNotice))")
        }
        XCTAssertEqual(helper.fixedWrites, [3_000])
    }

    func testANewHelperThatRefusesToHandBackIsNotGivenTheOldSpeed() async {
        let helper = FakeHelper()
        let controller = makeController(helper, reapplyDelay: 0.5)
        await holdFixedSpeed(controller, helper)

        helper.writeError = "SMC write failed"
        helper.exit()
        try? await Task.sleep(nanoseconds: 100_000_000)
        controller.setAutomatic()
        await wait("the request failed") { !controller.isBusy }
        XCTAssertEqual(controller.mode, .automatic)

        helper.writeError = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(helper.fixedWrites, [3_000])
    }

    func testRepeatedHandBackNeverOvertakesANewSwitch() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        helper.exitForGood()
        await wait("the session ends") { controller.mode == .automatic && !controller.isBusy }
        await settle()
        let connections = helper.connections

        clockOffset = 31
        controller.setFixedRPM(4_000)
        XCTAssertTrue(controller.isBusy)
        controller.refresh()
        await wait("the switch failed") { !controller.isBusy }
        await settle()
        XCTAssertEqual(helper.connections, connections + 1, "only the switch asked for a helper")
    }

    func testANewHelperThatRefusesTheSpeedEndsTheSession() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        helper.writeError = "SMC write failed"
        helper.exit()
        await wait("the session ends") { controller.mode == .automatic && !controller.isBusy }

        guard case .handedBack(.fixed(3_000), .serviceStopped, _, _) = controller.controlNotice else {
            return XCTFail("expected a notice, got \(String(describing: controller.controlNotice))")
        }
        XCTAssertEqual(helper.fixedWrites, [3_000, 3_000])
        XCTAssertEqual(controller.manualControlEvidence, .requestSucceeded)
    }

    func testARepeatedSpeedPutsTheLossBehindIt() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        for writes in 2...3 {
            helper.refusals = 2
            helper.exit()
            await wait("the third attempt works") { helper.fixedWrites.count == writes && !controller.isBusy }
            XCTAssertEqual(controller.mode, .fixed(3_000), "earlier attempts must not count again")
        }

        helperStatus = .requiresApproval
        controller.refreshServiceStatus()
        XCTAssertEqual(controller.mode, .fixed(3_000), "the new helper still controls the fans")
        XCTAssertNil(controller.controlNotice)
    }

    func testStatusChangeAloneKeepsTheSession() async {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)

        helperStatus = .requiresApproval
        controller.refreshServiceStatus()
        controller.refresh()

        XCTAssertEqual(controller.helperState, .requiresApproval)
        XCTAssertEqual(controller.mode, .fixed(3_000))
        XCTAssertNil(controller.controlNotice)
    }

    func testNothingIsWrittenDuringSleep() async throws {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        sendPowerEvent(.willSleep)
        helper.exit()
        await settle()
        XCTAssertEqual(helper.fixedWrites, [3_000])
        XCTAssertEqual(controller.mode, .fixed(3_000))

        sendPowerEvent(.didWake(.full))
        await wait("the speed is written after wake") { helper.fixedWrites == [3_000, 3_000] }
    }

    func testServiceSwitchedOffDuringSleepEndsTheSessionAfterWake() async throws {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        sendPowerEvent(.willSleep)
        helperStatus = .requiresApproval
        helper.exit()
        await settle()
        XCTAssertEqual(controller.helperState, .requiresApproval)
        XCTAssertEqual(controller.mode, .fixed(3_000), "the session is judged after wake")

        sendPowerEvent(.didWake(.full))
        controller.refresh()
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.fixedWrites, [3_000])
    }

    func testLastAttemptCutShortBySleepDoesNotEndTheSession() async throws {
        let helper = FakeHelper()
        let controller = makeController(helper)
        await holdFixedSpeed(controller, helper)
        let sendPowerEvent = try XCTUnwrap(sendPowerEvent)

        helper.answersWrites = false
        helper.exit()
        for writes in 2...4 {
            await wait("attempt \(writes - 1) is with the helper") { helper.fixedWrites.count == writes }
            if writes == 4 { sendPowerEvent(.willSleep) }
            helper.exit()
        }
        await wait("the attempt failed") { !controller.isBusy }
        await settle()
        XCTAssertEqual(controller.mode, .fixed(3_000))
        XCTAssertNil(controller.controlNotice)

        helper.answersWrites = true
        sendPowerEvent(.didWake(.full))
        await wait("the speed is written after wake") { helper.fixedWrites.count == 5 && !controller.isBusy }
        XCTAssertEqual(controller.mode, .fixed(3_000))
    }

    // MARK: Client

    func testOnlyAConnectionThatAnsweredIsReportedLost() async throws {
        let helper = FakeHelper()
        let client = makeClient(helper)
        let resets = ResetCounter()
        client.onConnectionReset = { resets.add() }

        try await client.setAllFans(rpm: 3_000)
        helper.exitForGood()
        await wait("the loss is reported") { resets.value == 1 }

        do {
            try await client.setAllFans(rpm: 3_000)
            XCTFail("the helper is gone")
        } catch {
            XCTAssertEqual((error as? HelperClientError)?.isConnectionFailure, true)
        }
        await settle()
        XCTAssertEqual(resets.value, 1, "an attempt that never got an answer must not start another one")
    }

    func testTimeoutIsReportedOnce() async throws {
        let helper = FakeHelper()
        let client = makeClient(helper, requestTimeout: 0.1)
        let resets = ResetCounter()
        client.onConnectionReset = { resets.add() }
        // Closing a connection that had answered must not count as the helper exiting too.
        try await client.setAllFans(rpm: 3_000)
        helper.answersReads = false

        do {
            _ = try await client.fans()
            XCTFail("the helper never answers")
        } catch {
            XCTAssertEqual((error as? HelperClientError)?.isTimeout, true)
        }
        await settle()
        XCTAssertEqual(resets.value, 1)
        XCTAssertTrue(client.isConnectionLost)
    }
}
