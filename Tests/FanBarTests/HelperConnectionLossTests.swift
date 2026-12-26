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
    private let answers: Bool

    var connections: Int { lock.withLock { connectionCount } }
    var fixedWrites: [Int] { lock.withLock { rpmWrites } }
    var curveWrites: [Float] { lock.withLock { fractionWrites } }

    init(answers: Bool = true) {
        self.answers = answers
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
        connection.exportedInterface = NSXPCInterface(with: FanBarHelperProtocol.self)
        connection.exportedObject = self
        lock.withLock { clients.append(connection) }
        connection.resume()
        return true
    }

    func getFanCount(reply: @escaping @Sendable (Bool, Int, String?) -> Void) {
        if answers { reply(true, 1, nil) }
    }

    func getFan(_ index: Int, reply: @escaping @Sendable (Bool, Float, Float, Float, Bool, String?) -> Void) {
        reply(true, 3_000, 1_200, 6_000, true, nil)
    }

    func setAllFans(rpm: Float, reply: @escaping @Sendable (Bool, String?) -> Void) {
        lock.withLock { rpmWrites.append(Int(rpm)) }
        reply(true, nil)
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
        reply(true, nil)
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

    private func makeController(_ helper: FakeHelper) -> FanController {
        FanController(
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
                startObserver: { self.sendPowerEvent = $0; return nil }, now: Date.init, reapplyDelay: 0.05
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

    func testTimeoutIsReportedOnce() async {
        let helper = FakeHelper(answers: false)
        let client = makeClient(helper, requestTimeout: 0.1)
        let resets = ResetCounter()
        client.onConnectionReset = { resets.add() }

        do {
            _ = try await client.fans()
            XCTFail("the helper never answers")
        } catch {
            XCTAssertEqual((error as? HelperClientError)?.isTimeout, true)
        }
        await settle()
        XCTAssertEqual(resets.value, 1)
    }
}
