import FanBarShared
import IOKit
import XCTest

final class SystemPowerObserverTests: XCTestCase {
    private static let darkWakeCaps: SystemPowerCapabilities = [.cpu, .network, .disk]
    private static let fullWakeCaps: SystemPowerCapabilities = .sleepWakeInterest
    private static let sleepCaps: SystemPowerCapabilities = []
    private static let earlyDarkWakeCaps: SystemPowerCapabilities = [.earlyWake, .cpu, .network, .disk]
    private static let earlyFullWakeCaps: SystemPowerCapabilities = [.earlyWake, .sleepWakeInterest]

    private final class Recorder {
        var events: [String] = []
        var acknowledgedTokens: [UInt32] = []
        var legacyAcknowledged: [Int] = []
        var createCount = 0
        var lastCreatedName: String?
        var lastInterests: UInt32?
        var unscheduleCount = 0
        var releaseCount = 0
        var capturedContext: UnsafeMutableRawPointer?
        var capturedHandler: IOPMConnectionAPI.EventHandler?
    }

    private func fakeConnectionPointer(_ address: Int = 0x1000) throws -> OpaquePointer {
        try XCTUnwrap(OpaquePointer(bitPattern: address))
    }

    private func makeFakeAPI(
        recorder: Recorder,
        connection: OpaquePointer,
        createResult: IOReturn = kIOReturnSuccess,
        setNotificationResult: IOReturn = kIOReturnSuccess,
        scheduleResult: IOReturn = kIOReturnSuccess
    ) -> IOPMConnectionAPI {
        IOPMConnectionAPI(
            create: { name, interests, out in
                recorder.createCount += 1
                recorder.lastCreatedName = name as String
                recorder.lastInterests = interests
                if createResult == kIOReturnSuccess {
                    out.pointee = connection
                }
                return createResult
            },
            setNotification: { _, context, handler in
                recorder.capturedContext = context
                recorder.capturedHandler = handler
                return setNotificationResult
            },
            scheduleWithRunLoop: { _, _, _ in
                scheduleResult
            },
            unscheduleFromRunLoop: { _, _, _ in
                recorder.unscheduleCount += 1
                recorder.events.append("unschedule")
                return kIOReturnSuccess
            },
            acknowledgeEvent: { _, token in
                recorder.acknowledgedTokens.append(token)
                recorder.events.append("ack:\(token)")
                return kIOReturnSuccess
            },
            release: { _ in
                recorder.releaseCount += 1
                recorder.events.append("release")
                return kIOReturnSuccess
            }
        )
    }

    private func makeObserver(
        recorder: Recorder,
        api: IOPMConnectionAPI?
    ) -> SystemPowerObserver {
        SystemPowerObserver(
            name: "local.fanbar.test",
            capabilityAPI: api,
            allowPowerChange: { _, notificationID in
                recorder.events.append("allow")
                recorder.legacyAcknowledged.append(notificationID)
            },
            onEvent: { event in
                switch event {
                case .willSleep:
                    recorder.events.append("willSleep")
                case .didWake(.dark):
                    recorder.events.append("didWake:dark")
                case .didWake(.full):
                    recorder.events.append("didWake:full")
                }
            }
        )
    }

    // MARK: - State machine (issue #205 & issue #114)

    func testHeadlessDarkWakeFromFullWakeNeverTriggersSleep() {
        var machine = SystemPowerStateMachine()

        // Monitor turned off or RDP/SSH disconnected while `caffeinate -s` keeps CPU awake.
        XCTAssertNil(machine.handle(capabilities: Self.darkWakeCaps))
        XCTAssertEqual(machine.phase, .awake)

        // Monitor turned back on or RDP reconnected without ever entering real sleep.
        XCTAssertNil(machine.handle(capabilities: Self.fullWakeCaps))
        XCTAssertEqual(machine.phase, .awake)
    }

    func testRealSleepClearsCPUCapabilityAndRecoversOnFullWake() {
        var machine = SystemPowerStateMachine()

        // Full -> Dark (no sleep yet) -> Real sleep (CPU cleared).
        XCTAssertNil(machine.handle(capabilities: Self.darkWakeCaps))
        XCTAssertEqual(machine.handle(capabilities: Self.sleepCaps), .willSleep)
        XCTAssertEqual(machine.phase, .sleeping)

        // Duplicate sleep notification does not emit a second willSleep.
        XCTAssertNil(machine.handle(capabilities: Self.sleepCaps))
        XCTAssertEqual(machine.phase, .sleeping)

        // Early wake fires before hardware and SMC are ready, so stay sleeping.
        XCTAssertNil(machine.handle(capabilities: Self.earlyFullWakeCaps))
        XCTAssertEqual(machine.phase, .sleeping)

        // Full wake completes.
        XCTAssertEqual(machine.handle(capabilities: Self.fullWakeCaps), .didWake(.full))
        XCTAssertEqual(machine.phase, .awake)
    }

    func testDarkWakeAfterRealSleepTransitionsCleanlyToSleepOrFullWake() {
        var machine = SystemPowerStateMachine()

        XCTAssertEqual(machine.handle(capabilities: Self.sleepCaps), .willSleep)
        XCTAssertNil(machine.handle(capabilities: Self.earlyDarkWakeCaps))
        XCTAssertEqual(machine.phase, .sleeping)

        // Wake into DarkWake (e.g. Power Nap, SSH/WoL wake, or aborted sleep).
        XCTAssertEqual(machine.handle(capabilities: Self.darkWakeCaps), .didWake(.dark))
        XCTAssertEqual(machine.phase, .darkWakeAfterSleep)

        // Duplicate DarkWake notification is a no-op.
        XCTAssertNil(machine.handle(capabilities: Self.darkWakeCaps))

        // Going back to sleep from DarkWake must hand fans back again.
        XCTAssertEqual(machine.handle(capabilities: Self.sleepCaps), .willSleep)
        XCTAssertEqual(machine.phase, .sleeping)

        // Another DarkWake followed by user opening lid / turning monitor on promotes to FullWake.
        XCTAssertEqual(machine.handle(capabilities: Self.darkWakeCaps), .didWake(.dark))
        XCTAssertEqual(machine.handle(capabilities: Self.fullWakeCaps), .didWake(.full))
        XCTAssertEqual(machine.phase, .awake)

        // Subsequent display-off DarkWake while awake stays awake.
        XCTAssertNil(machine.handle(capabilities: Self.darkWakeCaps))
        XCTAssertEqual(machine.phase, .awake)
    }

    // MARK: - IOPMConnection transport

    func testCapabilityConnectionHoldsRealSleepUntilHandlerReturnsAndSkipsDarkWake() throws {
        let recorder = Recorder()
        let connection = try fakeConnectionPointer()
        let api = makeFakeAPI(recorder: recorder, connection: connection)
        let observer = makeObserver(recorder: recorder, api: api)

        XCTAssertTrue(observer.start())
        XCTAssertEqual(observer.transport, .capabilityConnection)
        XCTAssertEqual(recorder.lastCreatedName, "local.fanbar.test")
        XCTAssertEqual(recorder.lastInterests, SystemPowerCapabilities.sleepWakeInterest.rawValue)

        // Repeated start is idempotent.
        XCTAssertTrue(observer.start())
        XCTAssertEqual(recorder.createCount, 1)

        let handler = try XCTUnwrap(recorder.capturedHandler)
        let context = recorder.capturedContext

        // Headless DarkWake (token 0): no sleep, no acknowledgement.
        handler(context, connection, 0, Self.darkWakeCaps.rawValue)
        XCTAssertTrue(recorder.events.isEmpty)

        // Real system sleep (non-zero token): willSleep runs strictly before ack.
        handler(context, connection, 42, Self.sleepCaps.rawValue)
        XCTAssertEqual(recorder.events, ["willSleep", "ack:42"])

        // Duplicate sleep token still gets acknowledged so macOS never stalls for 30s.
        handler(context, connection, 43, Self.sleepCaps.rawValue)
        XCTAssertEqual(recorder.events, ["willSleep", "ack:42", "ack:43"])

        // Early wake is ignored; full wake lifts the hold without acknowledging.
        handler(context, connection, 0, Self.earlyFullWakeCaps.rawValue)
        handler(context, connection, 0, Self.fullWakeCaps.rawValue)
        XCTAssertEqual(recorder.events, ["willSleep", "ack:42", "ack:43", "didWake:full"])

        // Stopping while sleeping resets the state machine so restarting begins awake.
        handler(context, connection, 44, Self.sleepCaps.rawValue)
        observer.stop()
        XCTAssertEqual(observer.transport, .stopped)
        XCTAssertEqual(recorder.events.suffix(2), ["unschedule", "release"])

        // Repeated stop is a no-op.
        observer.stop()
        XCTAssertEqual(recorder.unscheduleCount, 1)
        XCTAssertEqual(recorder.releaseCount, 1)

        XCTAssertTrue(observer.start())
        let restartedHandler = try XCTUnwrap(recorder.capturedHandler)
        restartedHandler(recorder.capturedContext, connection, 0, Self.darkWakeCaps.rawValue)
        XCTAssertEqual(recorder.events.last, "release", "Restarted observer starts awake so DarkWake emits nothing")
        observer.stop()
    }

    func testCapabilityConnectionFailuresCleanUpAndFallBackToLegacySystemPower() throws {
        let connection = try fakeConnectionPointer()

        let createRecorder = Recorder()
        let createObserver = makeObserver(
            recorder: createRecorder,
            api: makeFakeAPI(recorder: createRecorder, connection: connection, createResult: kIOReturnError)
        )
        XCTAssertTrue(createObserver.start())
        XCTAssertEqual(createObserver.transport, .legacySystemPower)
        XCTAssertEqual(createRecorder.releaseCount, 0)
        createObserver.stop()

        let notifyRecorder = Recorder()
        let notifyObserver = makeObserver(
            recorder: notifyRecorder,
            api: makeFakeAPI(recorder: notifyRecorder, connection: connection, setNotificationResult: kIOReturnError)
        )
        XCTAssertTrue(notifyObserver.start())
        XCTAssertEqual(notifyObserver.transport, .legacySystemPower)
        XCTAssertEqual(notifyRecorder.unscheduleCount, 0)
        XCTAssertEqual(notifyRecorder.releaseCount, 1)
        notifyObserver.stop()

        let scheduleRecorder = Recorder()
        let scheduleObserver = makeObserver(
            recorder: scheduleRecorder,
            api: makeFakeAPI(recorder: scheduleRecorder, connection: connection, scheduleResult: kIOReturnError)
        )
        XCTAssertTrue(scheduleObserver.start())
        XCTAssertEqual(scheduleObserver.transport, .legacySystemPower)
        XCTAssertEqual(scheduleRecorder.unscheduleCount, 1)
        XCTAssertEqual(scheduleRecorder.releaseCount, 1)
        scheduleObserver.stop()
    }

    // MARK: - Legacy IORegisterForSystemPower fallback

    func testLegacyMessageTypesMapToIOKitConstants() {
        XCTAssertEqual(SystemPowerObserver.LegacyMessage(messageType: 0xE000_0270), .canSleep)
        XCTAssertEqual(SystemPowerObserver.LegacyMessage(messageType: 0xE000_0280), .willSleep)
        XCTAssertEqual(SystemPowerObserver.LegacyMessage(messageType: 0xE000_0320), .wake)
        XCTAssertEqual(SystemPowerObserver.LegacyMessage(messageType: 0xE000_0300), .wake)
        // kIOMessageSystemWillNotSleep: nothing was handed back, so nothing to undo.
        XCTAssertNil(SystemPowerObserver.LegacyMessage(messageType: 0xE000_0290))
    }

    func testLegacySleepIsAcknowledgedOnlyAfterTheFansAreHandedBack() {
        let recorder = Recorder()
        let observer = makeObserver(recorder: recorder, api: nil)

        observer.handleLegacyMessage(0xE000_0280, argument: UnsafeMutableRawPointer(bitPattern: 42))

        XCTAssertEqual(recorder.events, ["willSleep", "allow"])
        XCTAssertEqual(recorder.legacyAcknowledged, [42])
    }

    func testLegacyCanSleepAndWakeBehaviors() {
        let recorder = Recorder()
        let observer = makeObserver(recorder: recorder, api: nil)

        observer.handleLegacyMessage(0xE000_0270, argument: UnsafeMutableRawPointer(bitPattern: 7))
        observer.handleLegacyMessage(0xE000_0320, argument: nil)
        observer.handleLegacyMessage(0xE000_0300, argument: nil)
        observer.handleLegacyMessage(0xE000_0290, argument: UnsafeMutableRawPointer(bitPattern: 3))

        XCTAssertEqual(recorder.events, ["allow", "didWake:full", "didWake:full"])
        XCTAssertEqual(recorder.legacyAcknowledged, [7])
    }

    func testRegistersWithSystemPowerAndReleasesCleanly() {
        let recorder = Recorder()
        var observer: SystemPowerObserver? = SystemPowerObserver(name: "local.fanbar.test") { _ in
            recorder.events.append("unexpected")
        }
        XCTAssertEqual(observer?.start(), true)
        XCTAssertNotEqual(observer?.transport, .stopped)
        observer = nil
        XCTAssertTrue(recorder.events.isEmpty, "Registering alone delivers no message")
    }
}
