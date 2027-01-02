import FanBarShared
import Foundation

/// Control client interface used by `FanController`, allowing tests to verify
/// fan-control writes and failure handling without talking to the root helper.
@MainActor
protocol FanControlClient: CompatibilityControlClient, AnyObject {
    nonisolated var onConnectionReset: (@Sendable () -> Void)? { get set }
    nonisolated var isConnectionLost: Bool { get }
    nonisolated func setExpectedFanCount(_ count: Int)
    // A request tied to the current session must not create a connection after a reset.
    func fans(allowReconnect: Bool) async throws -> [FanReading]
    func setAllFans(rpm: Int, allowReconnect: Bool) async throws
    func setCoolingFraction(_ fraction: Float, allowReconnect: Bool) async throws
    /// A safety release after registration changes must never open a new connection.
    func restoreAutomaticIfConnected() async throws
}

extension HelperClient: FanControlClient {}

/// Runtime dependencies for `FanController` sleep/wake observation and timing.
/// Production registers a live `SystemPowerObserver`; tests can inject a fake
/// observer or disable live registration so `swift test` never touches host `powerd`.
struct SystemPowerRuntime {
    /// Starts system power observation and returns an opaque handle kept alive by `FanController`.
    var startObserver: (@escaping @MainActor @Sendable (SystemPowerEvent) -> Void) -> AnyObject?
    var now: () -> Date
    var reapplyDelay: TimeInterval
    var thermalState: () -> ProcessInfo.ThermalState = { ProcessInfo.processInfo.thermalState }

    static var live: Self {
        Self(
            startObserver: { onEvent in
                let observer = SystemPowerObserver(name: FanBarService.appBundleID) { event in
                    if Thread.isMainThread {
                        MainActor.assumeIsolated { onEvent(event) }
                    } else {
                        Task { @MainActor in onEvent(event) }
                    }
                }
                observer.start()
                return observer
            },
            now: Date.init,
            reapplyDelay: 2
        )
    }

    static var disabled: Self {
        Self(startObserver: { _ in nil }, now: Date.init, reapplyDelay: 2)
    }

    static func resolved(
        explicit: SystemPowerRuntime?,
        liveByDefault: Bool
    ) -> SystemPowerRuntime {
        explicit ?? (liveByDefault ? .live : .disabled)
    }
}

/// Pure state and decisions for pausing FanBar's proactive control across real
/// system sleep and post-sleep DarkWake without charging standby against the
/// automatic-restore countdown.
struct SystemPowerSleepCoordinator: Equatable, Sendable {
    struct PowerEffect: Equatable, Sendable {
        var cancelReapply = false
        var clearPendingCurveApply = false
        var pauseRestoreTimer = false
        var resumeRestoreInterval: TimeInterval?
        var restartLockoutRetrier = false
        var scheduleReapply = false
    }

    /// True from real system sleep (`CPU` powering down) until a full user wake
    /// or a successful explicit control switch.
    private(set) var isPausedForSleep = false
    /// Time left on the restore timer when the Mac first entered sleep; standby
    /// does not count toward the manual session across DarkWake -> Sleep cycles.
    private(set) var automaticRestoreRemainingAtSleep: TimeInterval?

    mutating func handle(
        _ event: SystemPowerEvent,
        automaticRestoreDeadline: Date?,
        now: Date = Date()
    ) -> PowerEffect {
        switch event {
        case .willSleep:
            isPausedForSleep = true
            // Preserve the first pre-sleep remainder across Sleep -> DarkWake -> Sleep
            // cycles so overnight standby never drains the manual-session countdown.
            if automaticRestoreRemainingAtSleep == nil, let deadline = automaticRestoreDeadline {
                automaticRestoreRemainingAtSleep = max(0, deadline.timeIntervalSince(now))
            }
            return PowerEffect(
                cancelReapply: true,
                clearPendingCurveApply: true,
                pauseRestoreTimer: true
            )
        case .didWake(.dark):
            // Stay paused during background DarkWake after real sleep (e.g. closed-lid
            // Power Nap) so curve ticks do not reclaim the SMC before returning to sleep.
            // Explicit CLI or UI switches still lift the pause once the helper accepts them.
            return PowerEffect()
        case .didWake(.full):
            let shouldReapply = isPausedForSleep
            isPausedForSleep = false
            let resumeInterval = automaticRestoreRemainingAtSleep
            automaticRestoreRemainingAtSleep = nil
            return PowerEffect(
                resumeRestoreInterval: resumeInterval,
                restartLockoutRetrier: true,
                scheduleReapply: shouldReapply
            )
        }
    }

    /// Lifts the sleep pause once an explicit user or CLI switch has succeeded.
    /// When `resetsAutomaticRestore` is false (e.g. switching curve preset while
    /// already in curve mode), returns any paused countdown to resume immediately.
    mutating func noteExplicitControlSwitchSucceeded(resetsAutomaticRestore: Bool) -> TimeInterval? {
        isPausedForSleep = false
        let remaining = automaticRestoreRemainingAtSleep
        automaticRestoreRemainingAtSleep = nil
        return resetsAutomaticRestore ? nil : remaining
    }

    /// Clears any saved sleep countdown when the timer is rescheduled or cancelled.
    mutating func clearSavedRestoreRemaining() {
        automaticRestoreRemainingAtSleep = nil
    }
}
