import Dispatch
import FanBarShared
import Foundation
import UserNotifications

/// Which memory pressure states trigger local notifications.
enum MemoryPressureAlertSensitivity: String, CaseIterable, Identifiable, Equatable, Sendable {
    case warningAndCritical
    case criticalOnly

    var id: String { rawValue }

    static func load(from defaults: UserDefaults = .standard) -> Self {
        guard let rawValue = defaults.string(forKey: MemoryPressureAlertSettings.sensitivityKey),
              let value = Self(rawValue: rawValue) else {
            return .warningAndCritical
        }
        return value
    }

    var title: String {
        switch self {
        case .warningAndCritical: fanBarText("偏高与严重", "High & critical")
        case .criticalOnly: fanBarText("仅严重", "Critical only")
        }
    }

    var detail: String {
        switch self {
        case .warningAndCritical:
            fanBarText(
                "持续偏高时提前提醒，严重或交换空间告急时立即提醒",
                "Warns early when pressure stays high, and right away when critical or swap space runs low"
            )
        case .criticalOnly:
            fanBarText(
                "仅在严重压力或交换空间告急时提醒",
                "Alerts only on critical pressure or when swap runs low on disk space"
            )
        }
    }
}

enum MemoryPressureAlertSettings {
    static let notificationsEnabledKey = "fanbar.memoryPressureNotificationsEnabled"
    static let sensitivityKey = "fanbar.memoryPressureAlertSensitivity"
    static let soundKey = "fanbar.memoryPressureAlertSound"

    static let notificationIdentifierPrefix = "fanbar.memory-pressure"
    static let notificationThreadIdentifier = "fanbar.memory-pressure"
    static let notificationCategoryIdentifier = "fanbar.memory-pressure.alert"
    static let notificationRevealCategoryIdentifier = "fanbar.memory-pressure.alert-reveal"
    static let openActivityMonitorAction = "fanbar.memory-pressure.open-activity-monitor"
    static let revealTopAppAction = "fanbar.memory-pressure.reveal-top-app"
    static let topAppPathUserInfoKey = "topAppPath"

    /// Sustained warning duration before notifying, filtering brief compile/launch spikes.
    static let warningDebounceInterval: TimeInterval = 12
    /// Continuous normal time needed before an ended pressure episode can notify again.
    static let recoveryInterval: TimeInterval = 30
    static let soundCooldown: TimeInterval = 120

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: notificationsEnabledKey)
    }

    static func sound(in defaults: UserDefaults = .standard) -> ThermalAlertSound {
        ThermalAlertSound(storedValue: defaults.string(forKey: soundKey))
    }

    static func categories() -> Set<UNNotificationCategory> {
        let openMonitor = UNNotificationAction(
            identifier: openActivityMonitorAction,
            title: fanBarText("打开活动监视器", "Open Activity Monitor")
        )
        let revealApp = UNNotificationAction(
            identifier: revealTopAppAction,
            title: fanBarText("在访达中显示", "Show in Finder")
        )
        return [
            UNNotificationCategory(
                identifier: notificationCategoryIdentifier,
                actions: [openMonitor],
                intentIdentifiers: []
            ),
            UNNotificationCategory(
                identifier: notificationRevealCategoryIdentifier,
                actions: [openMonitor, revealApp],
                intentIdentifiers: []
            ),
        ]
    }
}

enum MemoryPressureAlertSeverity: Int, Comparable, Equatable, Sendable {
    case warning = 1
    case critical = 2

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

enum MemoryPressureAlertReason: Equatable, Sendable {
    case kernelPressure(MemoryPressureLevel)
    /// Swap is active while boot-volume free space is running low, a common
    /// precursor to macOS's "Your system has run out of application memory" modal.
    case swapAndLowDisk(swapUsedBytes: UInt64, startupDiskFreeBytes: UInt64)
}

struct MemoryPressureAssessment: Equatable, Sendable {
    private static let gibibyte: UInt64 = 1_073_741_824

    static let swapWarningBytes: UInt64 = 4 * gibibyte
    static let swapHeavyBytes: UInt64 = 8 * gibibyte
    static let startupDiskWarningBytes: UInt64 = 15 * gibibyte
    static let startupDiskHeavySwapCriticalBytes: UInt64 = 10 * gibibyte
    static let startupDiskCriticalBytes: UInt64 = 5 * gibibyte

    var severity: MemoryPressureAlertSeverity
    var reason: MemoryPressureAlertReason
    var memory: MemoryBreakdown?

    var isCritical: Bool { severity == .critical }

    /// Evaluates one system sample for kernel memory pressure and swap/boot-disk exhaustion precursors.
    static func assess(usage: SystemUsage) -> MemoryPressureAssessment? {
        assess(memory: usage.memory, startupDiskFreeBytes: usage.startupDiskFreeBytes)
    }

    static func assess(
        memory: MemoryBreakdown?,
        startupDiskFreeBytes freeDisk: UInt64?
    ) -> MemoryPressureAssessment? {
        let pressure = memory?.pressureLevel
        let swap = memory?.swapUsedBytes

        if let swap, let freeDisk, isCriticalSwapDiskRisk(swap: swap, freeDisk: freeDisk) {
            return MemoryPressureAssessment(
                severity: .critical,
                reason: .swapAndLowDisk(swapUsedBytes: swap, startupDiskFreeBytes: freeDisk),
                memory: memory
            )
        }
        if pressure == .critical {
            return MemoryPressureAssessment(
                severity: .critical,
                reason: .kernelPressure(.critical),
                memory: memory
            )
        }
        if pressure == .warning {
            return MemoryPressureAssessment(
                severity: .warning,
                reason: .kernelPressure(.warning),
                memory: memory
            )
        }
        if let swap, let freeDisk, swap >= swapWarningBytes, freeDisk < startupDiskWarningBytes {
            return MemoryPressureAssessment(
                severity: .warning,
                reason: .swapAndLowDisk(swapUsedBytes: swap, startupDiskFreeBytes: freeDisk),
                memory: memory
            )
        }
        return nil
    }

    private static func isCriticalSwapDiskRisk(swap: UInt64, freeDisk: UInt64) -> Bool {
        (swap >= swapWarningBytes && freeDisk < startupDiskCriticalBytes)
            || (swap >= swapHeavyBytes && freeDisk < startupDiskHeavySwapCriticalBytes)
    }
}

/// Tracks memory pressure episodes with debounce for warnings, immediate
/// escalation for critical pressure, and a recovery window before re-alerting.
struct MemoryPressureAlertMonitor {
    var sensitivity: MemoryPressureAlertSensitivity
    var warningDebounceInterval: TimeInterval
    var recoveryInterval: TimeInterval

    private var warningStartedAt: Date?
    private var normalStartedAt: Date?
    private(set) var alertedSeverity: MemoryPressureAlertSeverity?

    init(
        sensitivity: MemoryPressureAlertSensitivity,
        warningDebounceInterval: TimeInterval = MemoryPressureAlertSettings.warningDebounceInterval,
        recoveryInterval: TimeInterval = MemoryPressureAlertSettings.recoveryInterval
    ) {
        self.sensitivity = sensitivity
        self.warningDebounceInterval = warningDebounceInterval
        self.recoveryInterval = recoveryInterval
    }

    mutating func evaluate(
        assessment: MemoryPressureAssessment?,
        at now: Date
    ) -> MemoryPressureAssessment? {
        guard let assessment else {
            handleNormal(at: now)
            return nil
        }
        normalStartedAt = nil
        switch assessment.severity {
        case .critical:
            warningStartedAt = nil
            guard alertedSeverity != .critical else { return nil }
            alertedSeverity = .critical
            return assessment
        case .warning:
            return handleWarning(assessment, at: now)
        }
    }

    mutating func reset() {
        warningStartedAt = nil
        normalStartedAt = nil
        alertedSeverity = nil
    }

    private mutating func handleNormal(at now: Date) {
        warningStartedAt = nil
        guard alertedSeverity != nil else { return }
        guard let started = normalStartedAt else {
            normalStartedAt = now
            return
        }
        let elapsed = now.timeIntervalSince(started)
        if elapsed < 0 || elapsed >= recoveryInterval {
            alertedSeverity = nil
            normalStartedAt = nil
        }
    }

    private mutating func handleWarning(
        _ assessment: MemoryPressureAssessment,
        at now: Date
    ) -> MemoryPressureAssessment? {
        guard sensitivity == .warningAndCritical else {
            warningStartedAt = nil
            return nil
        }
        guard alertedSeverity == nil else { return nil }
        guard let started = warningStartedAt else {
            warningStartedAt = now
            if warningDebounceInterval <= 0 {
                alertedSeverity = .warning
                return assessment
            }
            return nil
        }
        let elapsed = now.timeIntervalSince(started)
        if elapsed < 0 {
            warningStartedAt = now
            return nil
        }
        guard elapsed >= warningDebounceInterval else { return nil }
        alertedSeverity = .warning
        return assessment
    }
}

/// Subscribes to kernel memory-pressure transitions so critical spikes are
/// handled immediately instead of waiting for the two-second refresh timer.
final class MemoryPressureEventSource {
    private var source: DispatchSourceMemoryPressure?

    init(queue: DispatchQueue = .main, onEvent: @escaping @Sendable (MemoryPressureLevel) -> Void) {
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.normal, .warning, .critical],
            queue: queue
        )
        source.setEventHandler { [weak source] in
            guard let source, !source.isCancelled else { return }
            onEvent(Self.level(for: source.data))
        }
        source.resume()
        self.source = source
    }

    deinit {
        stop()
    }

    func stop() {
        source?.cancel()
        source = nil
    }

    static func level(for event: DispatchSource.MemoryPressureEvent) -> MemoryPressureLevel {
        if event.contains(.critical) { return .critical }
        if event.contains(.warning) { return .warning }
        return .normal
    }
}

/// Localized copy for memory pressure notifications and the panel's critical banner.
enum MemoryPressureAlertCopy {
    /// Hide negligible swap under 100 MiB from kernel-pressure copy.
    private static let minimumNotableSwapBytes: UInt64 = 100 * 1_048_576

    static func notificationContent(
        for assessment: MemoryPressureAssessment,
        topApps: [TopMemoryApp]
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.threadIdentifier = MemoryPressureAlertSettings.notificationThreadIdentifier
        content.title = notificationTitle(for: assessment.severity)
        content.body = notificationBody(for: assessment, topApps: topApps)
        if let revealPath = topApps.first?.revealPath {
            content.categoryIdentifier = MemoryPressureAlertSettings.notificationRevealCategoryIdentifier
            content.userInfo = [MemoryPressureAlertSettings.topAppPathUserInfoKey: revealPath]
        } else {
            content.categoryIdentifier = MemoryPressureAlertSettings.notificationCategoryIdentifier
        }
        return content
    }

    static func notificationTitle(for severity: MemoryPressureAlertSeverity) -> String {
        switch severity {
        case .warning: fanBarText("FanBar 内存压力偏高", "FanBar High Memory Pressure")
        case .critical: fanBarText("FanBar 内存压力严重", "FanBar Critical Memory Pressure")
        }
    }

    static func notificationBody(
        for assessment: MemoryPressureAssessment,
        topApps: [TopMemoryApp]
    ) -> String {
        var text = coreNotificationMessage(for: assessment)
        if let summary = topAppsSummary(topApps) {
            text += fanBarFormat(" 占用最高：%@。", " Top memory: %@.", summary)
        }
        return text
    }

    static func panelDetail(for assessment: MemoryPressureAssessment) -> String {
        switch assessment.reason {
        case let .swapAndLowDisk(swap, freeDisk):
            return fanBarFormat(
                "内存交换 %@，启动盘仅剩 %@，可能很快触发系统内存不足弹窗。",
                "Swap is at %@ with only %@ free on the startup disk; macOS may soon run out of application memory.",
                PanelByteFormat.compact(swap),
                PanelByteFormat.compact(freeDisk)
            )
        case .kernelPressure:
            let used = formattedMemoryUsed(assessment.memory)
            if let swap = notableSwap(assessment.memory) {
                return fanBarFormat(
                    "系统内存压力严重（已用 %@，交换 %@），建议尽快释放内存以免系统卡死。",
                    "Memory pressure is critical (%@ used, %@ swap). Free memory soon to avoid a system lockup.",
                    used,
                    swap
                )
            }
            return fanBarFormat(
                "系统内存压力严重（已用 %@），建议尽快释放内存以免系统卡死。",
                "Memory pressure is critical (%@ used). Free memory soon to avoid a system lockup.",
                used
            )
        }
    }

    static func topAppLine(for app: TopMemoryApp) -> String {
        fanBarFormat(
            "占用最高：%@（%@）",
            "Top app: %@ (%@)",
            app.name,
            PanelByteFormat.compact(app.bytes)
        )
    }

    private static func coreNotificationMessage(for assessment: MemoryPressureAssessment) -> String {
        switch assessment.reason {
        case let .swapAndLowDisk(swap, freeDisk):
            return swapAndDiskNotificationMessage(
                severity: assessment.severity,
                swap: PanelByteFormat.compact(swap),
                freeDisk: PanelByteFormat.compact(freeDisk)
            )
        case .kernelPressure:
            return kernelNotificationMessage(
                severity: assessment.severity,
                used: formattedMemoryUsed(assessment.memory),
                swap: notableSwap(assessment.memory)
            )
        }
    }

    private static func swapAndDiskNotificationMessage(
        severity: MemoryPressureAlertSeverity,
        swap: String,
        freeDisk: String
    ) -> String {
        switch severity {
        case .critical:
            fanBarFormat(
                "内存交换 %@，启动盘仅剩 %@，随时可能触发系统内存不足弹窗。",
                "Swap is at %@ with only %@ free on the startup disk. macOS may soon run out of application memory.",
                swap,
                freeDisk
            )
        case .warning:
            fanBarFormat(
                "内存交换 %@，启动盘仅剩 %@，请留意释放内存或磁盘空间。",
                "Swap is at %@ with %@ free on the startup disk. Free memory or disk space soon.",
                swap,
                freeDisk
            )
        }
    }

    private static func kernelNotificationMessage(
        severity: MemoryPressureAlertSeverity,
        used: String,
        swap: String?
    ) -> String {
        switch (severity, swap) {
        case let (.critical, swap?):
            fanBarFormat(
                "系统内存压力严重（已用 %@，交换 %@），建议尽快关闭部分应用以防系统卡死。",
                "Memory pressure is critical (%@ used, %@ swap). Close unused apps soon to avoid a system lockup.",
                used,
                swap
            )
        case (.critical, nil):
            fanBarFormat(
                "系统内存压力严重（已用 %@），建议尽快关闭部分应用以防系统卡死。",
                "Memory pressure is critical (%@ used). Close unused apps soon to avoid a system lockup.",
                used
            )
        case let (.warning, swap?):
            fanBarFormat(
                "系统内存压力持续偏高（已用 %@，交换 %@），建议留意高内存应用。",
                "Memory pressure has stayed high (%@ used, %@ swap). Check memory-heavy apps.",
                used,
                swap
            )
        case (.warning, nil):
            fanBarFormat(
                "系统内存压力持续偏高（已用 %@），建议留意高内存应用。",
                "Memory pressure has stayed high (%@ used). Check memory-heavy apps.",
                used
            )
        }
    }

    private static func formattedMemoryUsed(_ memory: MemoryBreakdown?) -> String {
        guard let memory else { return "—" }
        return PanelByteFormat.compact(memory.usedBytes)
    }

    private static func notableSwap(_ memory: MemoryBreakdown?) -> String? {
        guard let swap = memory?.swapUsedBytes, swap >= minimumNotableSwapBytes else { return nil }
        return PanelByteFormat.compact(swap)
    }

    private static func topAppsSummary(_ topApps: [TopMemoryApp]) -> String? {
        guard !topApps.isEmpty else { return nil }
        let items = topApps.prefix(2).map { "\($0.name) (\(PanelByteFormat.compact($0.bytes)))" }
        return items.joined(separator: fanBarText("、", ", "))
    }
}
