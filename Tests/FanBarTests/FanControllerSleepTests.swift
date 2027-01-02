import FanBarShared
import IOKit
import XCTest
@testable import FanBar

final class FakeFanControlClient: FanControlClient, @unchecked Sendable {
    private nonisolated let lock = NSLock()
    private nonisolated(unsafe) var _onConnectionReset: (@Sendable () -> Void)?

    nonisolated var onConnectionReset: (@Sendable () -> Void)? {
        get { lock.withLock { _onConnectionReset } }
        set { lock.withLock { _onConnectionReset = newValue } }
    }

    private nonisolated(unsafe) var connectionLost = false
    nonisolated var isConnectionLost: Bool {
        get { lock.withLock { connectionLost } }
        set { lock.withLock { connectionLost = newValue } }
    }

    var fanReadings: [FanReading] = FakeFanReadingSource().readings
    var fixedWrites: [Int] = []
    var fractionWrites: [Float] = []
    var restoreCount = 0
    var writeError: Error?
    var manualWriteError: Error?
    var beforeFixedWrite: (() -> Void)?
    var fanReadCount = 0
    var fractionAttempts = 0
    var restoreAttempts = 0
    var connectedRestoreCount = 0
    var beforeRestore: (@MainActor () async -> Void)?
    var beforeFractionWrite: (() async -> Void)?

    nonisolated func setExpectedFanCount(_ count: Int) {}

    @MainActor
    func fans() async throws -> [FanReading] {
        fanReadCount += 1
        return fanReadings
    }

    @MainActor
    func setAllFans(rpm: Int) async throws {
        beforeFixedWrite?()
        if let error = manualWriteError ?? writeError { throw error }
        fixedWrites.append(rpm)
    }

    @MainActor
    func setCoolingFraction(_ fraction: Float) async throws {
        fractionAttempts += 1
        if let beforeFractionWrite {
            await beforeFractionWrite()
        }
        if let error = manualWriteError ?? writeError { throw error }
        fractionWrites.append(fraction)
    }

    @MainActor
    func fans(allowReconnect: Bool) async throws -> [FanReading] {
        try await fans()
    }

    @MainActor
    func setAllFans(rpm: Int, allowReconnect: Bool) async throws {
        try await setAllFans(rpm: rpm)
    }

    @MainActor
    func setCoolingFraction(_ fraction: Float, allowReconnect: Bool) async throws {
        try await setCoolingFraction(fraction)
    }

    @MainActor
    func restoreAutomaticIfConnected() async throws {
        connectedRestoreCount += 1
        try await restoreAutomatic()
    }

    @MainActor
    func restoreAutomatic() async throws {
        restoreAttempts += 1
        await beforeRestore?()
        if let writeError { throw writeError }
        restoreCount += 1
    }
}

private final class FakePowerHarness {
    private let connection: OpaquePointer
    private var capturedContext: UnsafeMutableRawPointer?
    private var capturedHandler: IOPMConnectionAPI.EventHandler?
    private(set) var acknowledgedTokens: [UInt32] = []
    private(set) var observer: SystemPowerObserver?

    init() throws {
        connection = try XCTUnwrap(OpaquePointer(bitPattern: 0x3000))
    }

    func makeRuntime(
        now: @escaping () -> Date,
        reapplyDelay: TimeInterval = 0.01
    ) -> SystemPowerRuntime {
        let api = IOPMConnectionAPI(
            create: { [connection] _, _, out in
                out.pointee = connection
                return kIOReturnSuccess
            },
            setNotification: { [weak self] _, context, handler in
                self?.capturedContext = context
                self?.capturedHandler = handler
                return kIOReturnSuccess
            },
            scheduleWithRunLoop: { _, _, _ in kIOReturnSuccess },
            unscheduleFromRunLoop: { _, _, _ in kIOReturnSuccess },
            acknowledgeEvent: { [weak self] _, token in
                self?.acknowledgedTokens.append(token)
                return kIOReturnSuccess
            },
            release: { _ in kIOReturnSuccess }
        )
        return SystemPowerRuntime(
            startObserver: { [weak self] onEvent in
                let observer = SystemPowerObserver(
                    name: FanBarService.appBundleID,
                    capabilityAPI: api
                ) { event in
                    MainActor.assumeIsolated { onEvent(event) }
                }
                observer.start()
                self?.observer = observer
                return observer
            },
            now: now,
            reapplyDelay: reapplyDelay
        )
    }

    func deliver(_ capabilities: SystemPowerCapabilities, token: UInt32 = 0) {
        capturedHandler?(capturedContext, connection, token, capabilities.rawValue)
    }
}

final class FanControllerSleepTests: XCTestCase {
    private static let darkWake: SystemPowerCapabilities = [.cpu, .network, .disk]
    private static let fullWake: SystemPowerCapabilities = .sleepWakeInterest
    private static let sleep: SystemPowerCapabilities = []

    private var savedStandardDefaults: [String: Any] = [:]
    private var savedRestoreDuration: Any?
    private let restoreDurationKey = "fanbar.automaticRestoreDuration"

    override func setUp() {
        super.setUp()
        savedStandardDefaults = StartupPresetTestFixture.saveAndClearStandardDefaults()
        savedRestoreDuration = UserDefaults.standard.object(forKey: restoreDurationKey)
        UserDefaults.standard.removeObject(forKey: restoreDurationKey)
    }

    override func tearDown() {
        if let savedRestoreDuration {
            UserDefaults.standard.set(savedRestoreDuration, forKey: restoreDurationKey)
        } else {
            UserDefaults.standard.removeObject(forKey: restoreDurationKey)
        }
        StartupPresetTestFixture.restoreStandardDefaults(savedStandardDefaults)
        super.tearDown()
    }

    @MainActor
    private func makeController(
        source: FanReadingSource = FakeFanReadingSource(),
        helper: FakeFanControlClient = FakeFanControlClient(),
        helperStatus: @escaping () -> FanBarServiceStatus = { .enabled },
        defaults: UserDefaults? = nil,
        now: @escaping () -> Date = Date.init,
        harness: FakePowerHarness? = nil,
        onStartupPresetApply: ((CoolingPresetID) -> Void)? = nil
    ) -> FanController {
        FanController(
            fixedRPMDefaults: nil,
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(
                defaults: defaults,
                readHelperStatus: helperStatus,
                skipHelperMigration: true,
                applyPreset: onStartupPresetApply.map { callback in { _, preset in callback(preset) } },
                now: now
            ),
            helperClient: helper,
            systemPowerRuntime: harness?.makeRuntime(now: now) ?? SystemPowerRuntime(
                startObserver: { _ in nil },
                now: now,
                reapplyDelay: 0.01
            )
        )
    }

    @MainActor
    private func waitUntilIdle(_ controller: FanController) async {
        for _ in 0..<200 where controller.isBusy {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertFalse(controller.isBusy)
    }

    @MainActor
    private func waitBriefly() async {
        try? await Task.sleep(nanoseconds: 60_000_000)
    }

    // MARK: - Pure coordinator

    func testSleepCoordinatorPreservesRemainingTimerAcrossSleepDarkWakeSleepCycles() {
        var coordinator = SystemPowerSleepCoordinator()
        let start = Date(timeIntervalSinceReferenceDate: 10_000)
        let deadline = start.addingTimeInterval(3_600)

        let firstSleep = coordinator.handle(.willSleep, automaticRestoreDeadline: deadline, now: start.addingTimeInterval(600))
        XCTAssertTrue(coordinator.isPausedForSleep)
        XCTAssertEqual(coordinator.automaticRestoreRemainingAtSleep, 3_000)
        XCTAssertTrue(firstSleep.cancelReapply)
        XCTAssertTrue(firstSleep.clearPendingCurveApply)
        XCTAssertTrue(firstSleep.pauseRestoreTimer)

        // Overnight Power Nap DarkWake followed by sleep again must not overwrite the saved remainder.
        let darkWake = coordinator.handle(.didWake(.dark), automaticRestoreDeadline: deadline, now: start.addingTimeInterval(7_200))
        XCTAssertEqual(darkWake, SystemPowerSleepCoordinator.PowerEffect())
        XCTAssertTrue(coordinator.isPausedForSleep)

        _ = coordinator.handle(.willSleep, automaticRestoreDeadline: deadline, now: start.addingTimeInterval(7_260))
        XCTAssertEqual(coordinator.automaticRestoreRemainingAtSleep, 3_000)

        let fullWake = coordinator.handle(.didWake(.full), automaticRestoreDeadline: deadline, now: start.addingTimeInterval(28_800))
        XCTAssertFalse(coordinator.isPausedForSleep)
        XCTAssertEqual(fullWake.resumeRestoreInterval, 3_000)
        XCTAssertTrue(fullWake.restartLockoutRetrier)
        XCTAssertTrue(fullWake.scheduleReapply)
    }

    func testSleepCoordinatorLiftsPauseOnSwitchAndResumesPausedTimerWhenNotResetting() {
        var coordinator = SystemPowerSleepCoordinator()
        let start = Date(timeIntervalSinceReferenceDate: 10_000)
        let deadline = start.addingTimeInterval(3_600)

        _ = coordinator.handle(.willSleep, automaticRestoreDeadline: deadline, now: start.addingTimeInterval(600))
        _ = coordinator.handle(.didWake(.dark), automaticRestoreDeadline: deadline, now: start.addingTimeInterval(3_600))

        let resumed = coordinator.noteExplicitControlSwitchSucceeded(resetsAutomaticRestore: false)
        XCTAssertFalse(coordinator.isPausedForSleep)
        XCTAssertEqual(resumed, 3_000)
        XCTAssertNil(coordinator.automaticRestoreRemainingAtSleep)

        // Subsequent FullWake does not redundantly reapply or re-resume the already active session.
        let fullWake = coordinator.handle(.didWake(.full), automaticRestoreDeadline: deadline, now: start.addingTimeInterval(4_000))
        XCTAssertFalse(fullWake.scheduleReapply)
        XCTAssertNil(fullWake.resumeRestoreInterval)
    }

    func testSystemPowerRuntimeDefaultsToDisabledOutsideSharedContainer() {
        let testRuntime = SystemPowerRuntime.resolved(explicit: nil, liveByDefault: false)
        XCTAssertNil(testRuntime.startObserver { _ in })
    }

    // MARK: - FanController integration

    @MainActor
    func testFullWakeToDarkWakeKeepsCurveTicksAndRestoreTimerActive() async throws {
        let now = Date(timeIntervalSinceReferenceDate: 50_000)
        let source = StartupPresetTestFixture.ConfigurableReadingSource(
            readings: FakeFanReadingSource().readings,
            thermal: ThermalReading(sampledAt: now, cpuCelsius: 55, gpuCelsius: 50, ssdCelsius: 40)
        )
        let helper = FakeFanControlClient()
        let harness = try FakePowerHarness()
        let controller = makeController(source: source, helper: helper, now: { now }, harness: harness)

        controller.setCoolingPreset(.builtIn(.performance))
        await waitUntilIdle(controller)
        let initialWrites = helper.fractionWrites.count
        let initialDeadline = try XCTUnwrap(controller.automaticRestoreDeadline)

        // Display turns off while `caffeinate -s` holds the system awake in DarkWake.
        harness.deliver(Self.darkWake)
        XCTAssertFalse(controller.isPausedForSleep)
        XCTAssertEqual(controller.automaticRestoreDeadline, initialDeadline)

        // Curve refresh ticks keep steering the fans during headless DarkWake.
        source.thermal = ThermalReading(sampledAt: now.addingTimeInterval(2), cpuCelsius: 82, gpuCelsius: 78, ssdCelsius: 42)
        controller.refresh()
        await waitBriefly()
        XCTAssertGreaterThan(helper.fractionWrites.count, initialWrites)

        harness.deliver(Self.fullWake)
        XCTAssertFalse(controller.isPausedForSleep)
    }

    @MainActor
    func testRealSleepAndPostSleepDarkWakeSuppressCurveTicksDeferredApplyAndConnectionResetUntilFullWake() async throws {
        let now = Date(timeIntervalSinceReferenceDate: 60_000)
        let source = StartupPresetTestFixture.ConfigurableReadingSource(
            readings: FakeFanReadingSource().readings,
            thermal: ThermalReading(sampledAt: now, cpuCelsius: 55, gpuCelsius: 50, ssdCelsius: 40)
        )
        let helper = FakeFanControlClient()
        let harness = try FakePowerHarness()
        let controller = makeController(source: source, helper: helper, now: { now }, harness: harness)

        controller.setCoolingPreset(.builtIn(.performance))
        await waitUntilIdle(controller)

        // Start an in-flight curve update, queue a profile edit (`pendingCurveHardwareApply`),
        // then deliver real sleep before the in-flight write completes.
        var resumeInFlightWrite: CheckedContinuation<Void, Never>?
        var inFlightEntered: CheckedContinuation<Void, Never>?
        helper.beforeFractionWrite = {
            await withCheckedContinuation { continuation in
                resumeInFlightWrite = continuation
                inFlightEntered?.resume()
                inFlightEntered = nil
            }
        }
        source.thermal = ThermalReading(sampledAt: now.addingTimeInterval(2), cpuCelsius: 78, gpuCelsius: 72, ssdCelsius: 42)
        await withCheckedContinuation { continuation in
            inFlightEntered = continuation
            controller.refresh()
        }
        helper.beforeFractionWrite = nil
        var edited = controller.curveProfile
        edited.hysteresisCelsius = 5
        controller.setCurveProfile(edited)

        harness.deliver(Self.sleep, token: 42)
        XCTAssertTrue(controller.isPausedForSleep)
        XCTAssertEqual(harness.acknowledgedTokens, [42])
        resumeInFlightWrite?.resume()
        await waitBriefly()
        let writesAtSleep = helper.fractionWrites.count

        // Curve refresh ticks, direct profile edits, and XPC connection resets stay suppressed
        // during both sleep and post-sleep DarkWake.
        source.thermal = ThermalReading(sampledAt: now.addingTimeInterval(4), cpuCelsius: 90, gpuCelsius: 85, ssdCelsius: 45)
        controller.refresh()
        controller.setCurveHysteresisCelsius(4)
        helper.onConnectionReset?()
        await waitBriefly()
        XCTAssertEqual(helper.fractionWrites.count, writesAtSleep)

        harness.deliver(Self.darkWake)
        XCTAssertTrue(controller.isPausedForSleep)
        controller.refresh()
        helper.onConnectionReset?()
        await waitBriefly()
        XCTAssertEqual(helper.fractionWrites.count, writesAtSleep)

        // Full user wake lifts the pause and re-applies the active curve.
        harness.deliver(Self.fullWake)
        XCTAssertFalse(controller.isPausedForSleep)
        await waitBriefly()
        XCTAssertGreaterThan(helper.fractionWrites.count, writesAtSleep)
    }

    @MainActor
    func testSleepDarkWakeSleepPreservesRemainingRestoreTimerAcrossStandby() async throws {
        var now = Date(timeIntervalSinceReferenceDate: 100_000)
        let helper = FakeFanControlClient()
        let harness = try FakePowerHarness()
        let controller = makeController(helper: helper, now: { now }, harness: harness)
        controller.setAutomaticRestoreDuration(.oneHour)

        controller.setFixedRPM(2_400)
        await waitUntilIdle(controller)
        XCTAssertEqual(controller.automaticRestoreDeadline, now.addingTimeInterval(3_600))

        // Enter sleep with 50 minutes left.
        now = now.addingTimeInterval(600)
        harness.deliver(Self.sleep, token: 1)

        // Overnight Power Nap DarkWake -> Sleep after 2 hours must not drain the saved 50 minutes.
        now = now.addingTimeInterval(7_200)
        harness.deliver(Self.darkWake)
        now = now.addingTimeInterval(60)
        harness.deliver(Self.sleep, token: 2)

        // Full wake 6 hours later resumes the full 50 minutes remaining.
        now = now.addingTimeInterval(21_600)
        harness.deliver(Self.fullWake)
        XCTAssertEqual(controller.automaticRestoreDeadline, now.addingTimeInterval(3_000))
    }

    @MainActor
    func testFailedOrRejectedSwitchDuringSleepOrDarkWakeKeepsPauseAndReappliesOnFullWake() async throws {
        let helper = FakeFanControlClient()
        var helperStatus = FanBarServiceStatus.enabled
        let harness = try FakePowerHarness()
        let controller = makeController(helper: helper, helperStatus: { helperStatus }, harness: harness)

        controller.setFixedRPM(2_500)
        await waitUntilIdle(controller)
        XCTAssertEqual(helper.fixedWrites, [2_500])

        harness.deliver(Self.sleep, token: 10)
        harness.deliver(Self.darkWake)
        XCTAssertTrue(controller.isPausedForSleep)

        // Rejected before XPC (helper not enabled) must keep the sleep pause intact.
        helperStatus = .requiresApproval
        controller.refreshServiceStatus()
        controller.setFixedRPM(3_000)
        controller.setCoolingPreset(.builtIn(.performance))
        XCTAssertTrue(controller.isPausedForSleep)

        // Failed XPC writes (e.g. SYSTEM_SLEEPING) must also keep the sleep pause intact.
        helperStatus = .enabled
        controller.refreshServiceStatus()
        helper.writeError = HelperClientError(
            message: HelperControlFailure(code: .systemSleeping, message: "sleeping").encodedReply()
        )
        controller.setFixedRPM(3_000)
        await waitUntilIdle(controller)
        XCTAssertTrue(controller.isPausedForSleep)

        controller.setCoolingPreset(.builtIn(.performance))
        await waitUntilIdle(controller)
        XCTAssertTrue(controller.isPausedForSleep)

        controller.setAutomatic()
        await waitUntilIdle(controller)
        XCTAssertTrue(controller.isPausedForSleep)

        // Because the pause stayed active, FullWake still reapplies the pre-sleep fixed target.
        helper.writeError = nil
        harness.deliver(Self.fullWake)
        await waitBriefly()
        await waitUntilIdle(controller)
        XCTAssertFalse(controller.isPausedForSleep)
        XCTAssertEqual(helper.fixedWrites, [2_500, 2_500])
    }

    @MainActor
    func testSuccessfulExplicitSwitchDuringDarkWakeResumesControlAndRestoresFrozenTimerWhenNotResetting() async throws {
        var now = Date(timeIntervalSinceReferenceDate: 200_000)
        let source = StartupPresetTestFixture.ConfigurableReadingSource(
            readings: FakeFanReadingSource().readings,
            thermal: ThermalReading(sampledAt: now, cpuCelsius: 55, gpuCelsius: 50, ssdCelsius: 40)
        )
        let helper = FakeFanControlClient()
        let harness = try FakePowerHarness()
        let controller = makeController(source: source, helper: helper, now: { now }, harness: harness)
        controller.setAutomaticRestoreDuration(.oneHour)

        controller.setCoolingPreset(.builtIn(.balanced))
        await waitUntilIdle(controller)

        now = now.addingTimeInterval(600)
        harness.deliver(Self.sleep, token: 20)
        now = now.addingTimeInterval(3_000)
        harness.deliver(Self.darkWake)
        XCTAssertTrue(controller.isPausedForSleep)

        // Switching curve preset without resetting the restore timer lifts pause AND resumes the saved remainder.
        controller.selectCoolingCurvePreset(.builtIn(.performance), enableControl: false, resetsAutomaticRestore: false)
        await waitUntilIdle(controller)
        XCTAssertFalse(controller.isPausedForSleep)
        XCTAssertEqual(controller.automaticRestoreDeadline, now.addingTimeInterval(3_000))

        // FullWake after an explicit switch does not redundantly reapply.
        let writesBeforeFullWake = helper.fractionWrites.count
        harness.deliver(Self.fullWake)
        await waitBriefly()
        XCTAssertEqual(helper.fractionWrites.count, writesBeforeFullWake)

        // Successful setFixedRPM and setAutomatic during DarkWake also lift the pause.
        harness.deliver(Self.sleep, token: 21)
        harness.deliver(Self.darkWake)
        controller.setFixedRPM(2_200)
        await waitUntilIdle(controller)
        XCTAssertFalse(controller.isPausedForSleep)

        harness.deliver(Self.sleep, token: 22)
        harness.deliver(Self.darkWake)
        controller.setAutomatic()
        await waitUntilIdle(controller)
        XCTAssertFalse(controller.isPausedForSleep)
        XCTAssertEqual(helper.restoreCount, 1)
    }

    @MainActor
    func testStartupPresetAndSMCLockoutRecoveryWaitWhilePausedForSleep() throws {
        let defaults = try StartupPresetTestFixture.makeTemporaryDefaults(for: self)
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var applied: [CoolingPresetID] = []
        let harness = try FakePowerHarness()
        let controller = makeController(
            defaults: defaults,
            harness: harness,
            onStartupPresetApply: { applied.append($0) }
        )

        XCTAssertTrue(controller.canAttemptSMCLockoutRecovery)
        harness.deliver(Self.sleep, token: 30)
        controller.beginStartupPresetApplication()
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)
        XCTAssertFalse(controller.canAttemptSMCLockoutRecovery)

        harness.deliver(Self.darkWake)
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)
        XCTAssertFalse(controller.canAttemptSMCLockoutRecovery)

        harness.deliver(Self.fullWake)
        XCTAssertTrue(controller.canAttemptSMCLockoutRecovery)
        controller.refresh()
        XCTAssertEqual(applied, [.builtIn(.performance)])
    }

    @MainActor
    func testFailedRepeatAfterWakeIsNotCompatibilityEvidence() async throws {
        let harness = try FakePowerHarness()
        let helper = FakeFanControlClient()
        let controller = makeController(helper: helper, harness: harness)
        controller.setFixedRPM(3_000)
        await waitUntilIdle(controller)

        harness.deliver(Self.sleep)
        helper.writeError = HelperClientError(message: "timed out", isConnectionFailure: true, isTimeout: true)
        harness.deliver(Self.fullWake)
        await waitBriefly()
        await waitUntilIdle(controller)
        XCTAssertEqual(controller.modeActionFeedback?.kind, .failure)

        XCTAssertEqual(controller.manualControlEvidence, .requestSucceeded)
        XCTAssertNil(controller.manualControlFailure)
    }

    /// The helper hands back when the client drops a connection that timed out, so repeating
    /// the old speed would override the user's choice.
    @MainActor
    func testTimedOutRestoreIsNotOverriddenByTheOldSpeed() async throws {
        let harness = try FakePowerHarness()
        let helper = FakeFanControlClient()
        let controller = makeController(helper: helper, harness: harness)
        controller.setFixedRPM(3_000)
        await waitUntilIdle(controller)

        helper.writeError = HelperClientError(message: "timed out", isConnectionFailure: true, isTimeout: true)
        controller.setAutomatic()
        await waitUntilIdle(controller)
        helper.writeError = nil
        helper.onConnectionReset?()
        await waitBriefly()

        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertEqual(helper.fixedWrites, [3_000])
    }
}
