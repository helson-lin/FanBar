import Darwin
import Foundation
import IOKit
import IOKit.pwr_mgt
import os

/// `IOPMCapabilityBits` delivered by `powerd` over `IOPMConnection`.
///
/// Unlike legacy `IORegisterForSystemPower` (`kIOMessageSystemWillSleep`), which
/// fires whenever macOS drops graphics capability (FullWake -> DarkWake, e.g. display
/// off while `caffeinate -s` keeps the CPU running), capability bits distinguish
/// real system sleep (`.cpu` cleared) from DarkWake (`.cpu` set, `.video` clear).
public struct SystemPowerCapabilities: OptionSet, Sendable, Equatable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    /// `kIOPMCapabilityCPU`: set while the CPU is awake; cleared only for real system sleep.
    public static let cpu = Self(rawValue: 0x0001)
    /// `kIOPMCapabilityVideo`: set during FullWake; clear during DarkWake.
    public static let video = Self(rawValue: 0x0002)
    /// `kIOPMCapabilityAudio`: set when audio output is supported during FullWake.
    public static let audio = Self(rawValue: 0x0004)
    /// `kIOPMCapabilityNetwork`: set when network connectivity is active.
    public static let network = Self(rawValue: 0x0008)
    /// `kIOPMCapabilityDisk`: set when internal storage is active.
    public static let disk = Self(rawValue: 0x0010)
    /// `kIOPMEarlyWakeNotification`: advisory sent at `SYSTEM_WILL_WAKE` before hardware is ready.
    public static let earlyWake = Self(rawValue: 0x8000)
    /// `kIOPMSleepWakeInterest`: CPU | Video | Audio | Network | Disk (`0x001F`).
    public static let sleepWakeInterest: Self = [.cpu, .video, .audio, .network, .disk]
}

/// Whether the Mac woke from real sleep into a headless/background DarkWake or a full user wake.
public enum SystemPowerWakeKind: Equatable, Sendable {
    case dark
    case full
}

/// High-level sleep and wake transitions observed from macOS power management.
public enum SystemPowerEvent: Equatable, Sendable {
    /// The Mac is entering real system sleep (CPU powering down).
    /// Sleep waits until the handler returns and the notification is acknowledged.
    case willSleep
    /// The Mac woke after a real system sleep.
    case didWake(SystemPowerWakeKind)
}

/// Pure state machine separating FullWake -> DarkWake (still awake) from real system sleep.
public struct SystemPowerStateMachine: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// Running normally (FullWake, or DarkWake reached without ever sleeping).
        case awake
        /// Entering or inside real hardware sleep (CPU powered down).
        case sleeping
        /// Woke from real sleep with CPU on but no display/video capability yet.
        case darkWakeAfterSleep
    }

    public private(set) var phase: Phase = .awake

    public init() {}

    /// Advances the phase for an `IOPMConnection` capability notification.
    ///
    /// FullWake -> DarkWake (display sleep or headless `caffeinate -s`) keeps `.cpu`
    /// set while already `.awake` and therefore emits no sleep event. Only clearing `.cpu`
    /// enters `.sleeping` and emits `.willSleep`.
    public mutating func handle(capabilities: SystemPowerCapabilities) -> SystemPowerEvent? {
        guard !capabilities.contains(.earlyWake) else { return nil }

        if !capabilities.contains(.cpu) {
            guard phase != .sleeping else { return nil }
            phase = .sleeping
            return .willSleep
        }

        let isFullWake = capabilities.contains(.video)
        switch phase {
        case .awake:
            return nil
        case .sleeping:
            phase = isFullWake ? .awake : .darkWakeAfterSleep
            return .didWake(isFullWake ? .full : .dark)
        case .darkWakeAfterSleep:
            guard isFullWake else { return nil }
            phase = .awake
            return .didWake(.full)
        }
    }

    /// Legacy `IORegisterForSystemPower` sleep fallback.
    public mutating func handleLegacySleep() -> SystemPowerEvent {
        phase = .sleeping
        return .willSleep
    }

    /// Legacy `IORegisterForSystemPower` wake fallback.
    public mutating func handleLegacyWake() -> SystemPowerEvent {
        phase = .awake
        return .didWake(.full)
    }
}

/// Runtime bindings to Apple's `IOPMConnection` SPI in `IOKit.framework` (macOS 10.6+).
///
/// Resolved dynamically via `dlsym` so the binary stays resilient if a future OS ever
/// changes the SPI, falling back cleanly to `IORegisterForSystemPower`.
public struct IOPMConnectionAPI {
    public typealias EventHandler = @convention(c) (
        UnsafeMutableRawPointer?,
        OpaquePointer,
        UInt32,
        UInt32
    ) -> Void

    private typealias CreateFn = @convention(c) (
        CFString,
        UInt32,
        UnsafeMutablePointer<OpaquePointer?>
    ) -> IOReturn
    private typealias SetNotificationFn = @convention(c) (
        OpaquePointer,
        UnsafeMutableRawPointer?,
        EventHandler
    ) -> IOReturn
    private typealias RunLoopFn = @convention(c) (
        OpaquePointer,
        CFRunLoop,
        CFString
    ) -> IOReturn
    private typealias AcknowledgeFn = @convention(c) (
        OpaquePointer,
        UInt32
    ) -> IOReturn
    private typealias ReleaseFn = @convention(c) (OpaquePointer) -> IOReturn

    public let create: (CFString, UInt32, UnsafeMutablePointer<OpaquePointer?>) -> IOReturn
    public let setNotification: (OpaquePointer, UnsafeMutableRawPointer?, EventHandler) -> IOReturn
    public let scheduleWithRunLoop: (OpaquePointer, CFRunLoop, CFString) -> IOReturn
    public let unscheduleFromRunLoop: (OpaquePointer, CFRunLoop, CFString) -> IOReturn
    public let acknowledgeEvent: (OpaquePointer, UInt32) -> IOReturn
    public let release: (OpaquePointer) -> IOReturn

    public init(
        create: @escaping (CFString, UInt32, UnsafeMutablePointer<OpaquePointer?>) -> IOReturn,
        setNotification: @escaping (OpaquePointer, UnsafeMutableRawPointer?, EventHandler) -> IOReturn,
        scheduleWithRunLoop: @escaping (OpaquePointer, CFRunLoop, CFString) -> IOReturn,
        unscheduleFromRunLoop: @escaping (OpaquePointer, CFRunLoop, CFString) -> IOReturn,
        acknowledgeEvent: @escaping (OpaquePointer, UInt32) -> IOReturn,
        release: @escaping (OpaquePointer) -> IOReturn
    ) {
        self.create = create
        self.setNotification = setNotification
        self.scheduleWithRunLoop = scheduleWithRunLoop
        self.unscheduleFromRunLoop = unscheduleFromRunLoop
        self.acknowledgeEvent = acknowledgeEvent
        self.release = release
    }

    public static func resolveSystem() -> IOPMConnectionAPI? {
        let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let createSym = dlsym(defaultHandle, "IOPMConnectionCreate"),
              let setNotifSym = dlsym(defaultHandle, "IOPMConnectionSetNotification"),
              let scheduleSym = dlsym(defaultHandle, "IOPMConnectionScheduleWithRunLoop"),
              let unscheduleSym = dlsym(defaultHandle, "IOPMConnectionUnscheduleFromRunLoop"),
              let ackSym = dlsym(defaultHandle, "IOPMConnectionAcknowledgeEvent"),
              let releaseSym = dlsym(defaultHandle, "IOPMConnectionRelease")
        else { return nil }

        let createFn = unsafeBitCast(createSym, to: CreateFn.self)
        let setNotifFn = unsafeBitCast(setNotifSym, to: SetNotificationFn.self)
        let scheduleFn = unsafeBitCast(scheduleSym, to: RunLoopFn.self)
        let unscheduleFn = unsafeBitCast(unscheduleSym, to: RunLoopFn.self)
        let ackFn = unsafeBitCast(ackSym, to: AcknowledgeFn.self)
        let releaseFn = unsafeBitCast(releaseSym, to: ReleaseFn.self)

        return IOPMConnectionAPI(
            create: { createFn($0, $1, $2) },
            setNotification: { setNotifFn($0, $1, $2) },
            scheduleWithRunLoop: { scheduleFn($0, $1, $2) },
            unscheduleFromRunLoop: { unscheduleFn($0, $1, $2) },
            acknowledgeEvent: { ackFn($0, $1) },
            release: { releaseFn($0) }
        )
    }
}

/// Forwards real system sleep and wake events on the current run loop.
///
/// Prefers `IOPMConnection` so FullWake -> DarkWake (display sleep or headless
/// `caffeinate -s`) is never mistaken for system sleep, while still holding real
/// system sleep until the `.willSleep` handler returns and is acknowledged. Falls
/// back to `IORegisterForSystemPower` only when `IOPMConnection` is unavailable.
public final class SystemPowerObserver {
    /// Legacy IOKit power messages used by the `IORegisterForSystemPower` fallback.
    public enum LegacyMessage: Equatable {
        /// Sleep is being considered; FanBar never vetoes it.
        case canSleep
        /// Sleep is committed and waits for an acknowledgement.
        case willSleep
        /// The Mac is waking.
        case wake

        /// `iokit_common_msg()` values; the macros are not imported into Swift.
        public init?(messageType: UInt32) {
            switch messageType {
            case 0xE000_0270: self = .canSleep
            case 0xE000_0280: self = .willSleep
            // Will-power-on and has-powered-on both, so a wake that skips one
            // still lifts the hold on writes.
            case 0xE000_0320, 0xE000_0300: self = .wake
            default: return nil
            }
        }
    }

    public enum Transport: Equatable {
        case stopped
        case capabilityConnection
        case legacySystemPower
    }

    private enum ActiveTransport {
        case stopped
        case capabilityConnection(connection: OpaquePointer, runLoop: CFRunLoop)
        case legacySystemPower(
            runLoop: CFRunLoop,
            source: CFRunLoopSource,
            rootPort: io_connect_t,
            notifyPort: IONotificationPortRef,
            notifier: io_object_t
        )
    }

    private let log: Logger
    private let name: String
    private let onEvent: (SystemPowerEvent) -> Void
    private let capabilityAPI: IOPMConnectionAPI?
    private let allowPowerChange: (io_connect_t, Int) -> Void

    private var stateMachine = SystemPowerStateMachine()
    private var activeTransport: ActiveTransport = .stopped

    public var transport: Transport {
        switch activeTransport {
        case .stopped: .stopped
        case .capabilityConnection: .capabilityConnection
        case .legacySystemPower: .legacySystemPower
        }
    }

    private var legacyRootPort: io_connect_t {
        if case .legacySystemPower(_, _, let rootPort, _, _) = activeTransport {
            return rootPort
        }
        return IO_OBJECT_NULL
    }

    public init(
        name: String,
        capabilityAPI: IOPMConnectionAPI? = IOPMConnectionAPI.resolveSystem(),
        allowPowerChange: @escaping (io_connect_t, Int) -> Void = { _ = IOAllowPowerChange($0, $1) },
        onEvent: @escaping (SystemPowerEvent) -> Void
    ) {
        self.log = Logger(subsystem: name, category: "power")
        self.name = name
        self.capabilityAPI = capabilityAPI
        self.allowPowerChange = allowPowerChange
        self.onEvent = onEvent
    }

    /// Registers on the current run loop; returns false only when both transports fail.
    @discardableResult
    public func start() -> Bool {
        guard transport == .stopped else { return true }
        guard let runLoop = CFRunLoopGetCurrent() else { return false }
        if startCapabilityConnection(on: runLoop) {
            return true
        }
        log.notice("IOPMConnection unavailable for \(self.name, privacy: .public); falling back to IORegisterForSystemPower")
        return startLegacyPowerRegistration(on: runLoop)
    }

    /// Unregisters notifications and releases all IOKit resources. Idempotent.
    public func stop() {
        switch activeTransport {
        case .stopped:
            return
        case .capabilityConnection(let connection, let runLoop):
            if let api = capabilityAPI {
                _ = api.unscheduleFromRunLoop(connection, runLoop, CFRunLoopMode.commonModes.rawValue)
                _ = api.release(connection)
            }
        case .legacySystemPower(let runLoop, let source, let rootPort, let notifyPort, var notifier):
            CFRunLoopRemoveSource(runLoop, source, .commonModes)
            Self.releaseLegacyResources(rootPort: rootPort, notifyPort: notifyPort, notifier: &notifier)
        }
        activeTransport = .stopped
        stateMachine = SystemPowerStateMachine()
    }

    deinit {
        stop()
    }

    /// Handles an `IOPMConnection` callback. Non-zero tokens are acknowledged only
    /// after `.willSleep` finishes so macOS waits for fans to return to Automatic.
    public func handleCapabilityNotification(
        connection: OpaquePointer?,
        token: UInt32,
        rawCapabilities: UInt32
    ) {
        let capabilities = SystemPowerCapabilities(rawValue: rawCapabilities)
        if let event = stateMachine.handle(capabilities: capabilities) {
            onEvent(event)
        }
        if token != 0, let connection, let api = capabilityAPI {
            _ = api.acknowledgeEvent(connection, token)
        }
    }

    /// Handles a legacy `IORegisterForSystemPower` callback; `argument` carries the
    /// notification ID that sleep messages must acknowledge.
    public func handleLegacyMessage(_ messageType: UInt32, argument: UnsafeMutableRawPointer?) {
        let notificationID = Int(bitPattern: argument)
        switch LegacyMessage(messageType: messageType) {
        case .canSleep:
            allowPowerChange(legacyRootPort, notificationID)
        case .willSleep:
            onEvent(stateMachine.handleLegacySleep())
            allowPowerChange(legacyRootPort, notificationID)
        case .wake:
            onEvent(stateMachine.handleLegacyWake())
        case nil:
            break
        }
    }

    private func startCapabilityConnection(on runLoop: CFRunLoop) -> Bool {
        guard let api = capabilityAPI else { return false }
        var created: OpaquePointer?
        let createStatus = api.create(
            name as CFString,
            SystemPowerCapabilities.sleepWakeInterest.rawValue,
            &created
        )
        guard createStatus == kIOReturnSuccess, let connection = created else { return false }

        let context = Unmanaged.passUnretained(self).toOpaque()
        let notifyStatus = api.setNotification(connection, context) { context, connection, token, capabilities in
            guard let context else { return }
            Unmanaged<SystemPowerObserver>.fromOpaque(context).takeUnretainedValue()
                .handleCapabilityNotification(connection: connection, token: token, rawCapabilities: capabilities)
        }
        guard notifyStatus == kIOReturnSuccess else {
            _ = api.release(connection)
            return false
        }

        let mode = CFRunLoopMode.commonModes.rawValue
        let scheduleStatus = api.scheduleWithRunLoop(connection, runLoop, mode)
        guard scheduleStatus == kIOReturnSuccess else {
            _ = api.unscheduleFromRunLoop(connection, runLoop, mode)
            _ = api.release(connection)
            return false
        }

        activeTransport = .capabilityConnection(connection: connection, runLoop: runLoop)
        return true
    }

    private func startLegacyPowerRegistration(on runLoop: CFRunLoop) -> Bool {
        let context = Unmanaged.passUnretained(self).toOpaque()
        var notifyPort: IONotificationPortRef?
        var notifier: io_object_t = IO_OBJECT_NULL
        let rootPort = IORegisterForSystemPower(context, &notifyPort, { context, _, messageType, argument in
            guard let context else { return }
            Unmanaged<SystemPowerObserver>.fromOpaque(context).takeUnretainedValue()
                .handleLegacyMessage(messageType, argument: argument)
        }, &notifier)
        guard rootPort != IO_OBJECT_NULL, let notifyPort else {
            Self.releaseLegacyResources(rootPort: rootPort, notifyPort: notifyPort, notifier: &notifier)
            return false
        }
        let source = IONotificationPortGetRunLoopSource(notifyPort).takeUnretainedValue()
        CFRunLoopAddSource(runLoop, source, .commonModes)
        activeTransport = .legacySystemPower(
            runLoop: runLoop,
            source: source,
            rootPort: rootPort,
            notifyPort: notifyPort,
            notifier: notifier
        )
        return true
    }

    private static func releaseLegacyResources(
        rootPort: io_connect_t,
        notifyPort: IONotificationPortRef?,
        notifier: inout io_object_t
    ) {
        if notifier != IO_OBJECT_NULL { IODeregisterForSystemPower(&notifier) }
        if let notifyPort { IONotificationPortDestroy(notifyPort) }
        if rootPort != IO_OBJECT_NULL { IOServiceClose(rootPort) }
    }
}
