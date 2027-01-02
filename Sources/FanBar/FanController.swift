// swiftlint:disable file_length type_body_length
// Legacy size debt: split this file before removing the disable above.
import AppKit
import Combine
import FanBarShared
import Foundation
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Determines whether launchd still points at the current embedded helper.
/// Moving an app invalidates a BundleProgram registration just as surely as
/// replacing its helper binary, even when the build number stays unchanged.
enum HelperMigrationPolicy {
    static func requiresMigration(
        currentBuildVersion: String,
        currentBundlePath: String,
        savedBuildVersion: String?,
        savedBundlePath: String?
    ) -> Bool {
        savedBuildVersion != currentBuildVersion || savedBundlePath != currentBundlePath
    }
}

@MainActor
final class FanController: ObservableObject {
    enum AutomaticRestoreDuration: Int, CaseIterable, Identifiable {
        case fifteenMinutes = 900
        case thirtyMinutes = 1_800
        case oneHour = 3_600
        case never = 0

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .fifteenMinutes: fanBarText("15 分钟", "15 minutes")
            case .thirtyMinutes: fanBarText("30 分钟", "30 minutes")
            case .oneHour: fanBarText("1 小时", "1 hour")
            case .never: fanBarText("不自动恢复", "Never")
            }
        }
    }

    enum Mode: Equatable {
        case automatic
        /// Temperature-curve control using the selected panel cooling preset’s curve.
        case temperatureCurve
        case fixed(Int)
    }

    /// Drives the menu-bar icon animation for user-visible mode switches.
    /// Silent re-applies (e.g. after wake) never emit these signals.
    enum SwitchFeedbackSignal: Equatable {
        case began
        case ended(successfully: Bool)
    }

    /// Feedback scoped to the mode controls. The global header keeps the same
    /// message as a fallback, while this state lets the menu present it beside
    /// the preset that caused the action.
    struct ModeActionFeedback: Equatable {
        enum Kind: Equatable {
            case inProgress
            case failure
        }

        /// What the failure banner's one button does.
        enum Recovery: Equatable {
            case retry(RetryTarget)
            case openHelperSettings
            case enableHelper
            case chooseTemperatureSource
        }

        enum RetryTarget: Equatable {
            case preset(CoolingPresetID)
            case fixed(Int)
            case restore
        }

        let kind: Kind
        /// The complete sentence, error included: the CLI and the status line use it.
        private let localizedMessage: LocalizedControlText
        var message: String { localizedMessage.text }
        /// The banner's first line, said in terms of the result.
        private let localizedTitle: LocalizedControlText?
        var title: String { localizedTitle?.text ?? message }
        /// The banner's second line: who is driving the fans now.
        private let localizedSafety: LocalizedControlText?
        var safety: String? { localizedSafety?.text }
        /// The fans were left where the user did not want them.
        let isRisk: Bool
        let recovery: Recovery?
        /// The underlying error, kept for the details popover and bug reports.
        let detail: String?
        /// Connection failures can be resolved from Login Items settings.
        var offersHelperSettings: Bool { recovery == .openHelperSettings }
        /// Associates a restore-failure banner with the unconfirmed hand-back session it came from.
        let unconfirmedHandBackSessionID: UInt64?

        init(kind: Kind, message: String, offersHelperSettings: Bool = false) {
            self.init(
                kind: kind,
                localizedMessage: LocalizedControlText { message },
                offersHelperSettings: offersHelperSettings
            )
        }

        init(kind: Kind, localizedMessage: LocalizedControlText, offersHelperSettings: Bool = false) {
            self.init(
                kind: kind,
                localizedMessage: localizedMessage,
                recovery: offersHelperSettings ? .openHelperSettings : nil
            )
        }

        init(
            kind: Kind,
            localizedMessage: LocalizedControlText,
            title: LocalizedControlText? = nil,
            safety: LocalizedControlText? = nil,
            isRisk: Bool = false,
            recovery: Recovery? = nil,
            detail: String? = nil,
            unconfirmedHandBackSessionID: UInt64? = nil
        ) {
            self.kind = kind
            self.localizedMessage = localizedMessage
            localizedTitle = title
            localizedSafety = safety
            self.isRisk = isRisk
            self.recovery = recovery
            self.detail = detail
            self.unconfirmedHandBackSessionID = unconfirmedHandBackSessionID
        }
    }

    enum HelperState: Equatable {
        case enabled
        case requiresApproval
        case notRegistered
        case unavailable

        var title: String {
            switch self {
            case .enabled: fanBarText("控制服务已启用", "Control service enabled")
            case .requiresApproval: fanBarText("等待系统批准控制服务", "Waiting for control service approval")
            case .notRegistered: fanBarText("尚未启用控制服务", "Control service is not enabled")
            case .unavailable: fanBarText("应用包缺少控制服务", "Control service is missing from the app bundle")
            }
        }
    }

    @Published private(set) var compatibilityObservation: CompatibilityObservation?
    // Recorded only by user-started control and the compatibility test, so a routine
    // background curve write can never overwrite a deliberate result.
    @Published private(set) var manualControlEvidence: CompatibilityControlEvidence = .unverified {
        didSet { persistCompatibilityControlEvidence() }
    }

    @Published private(set) var curveControlEvidence: CompatibilityControlEvidence = .unverified {
        didSet { persistCompatibilityControlEvidence() }
    }

    // Assigned just before the matching evidence, whose didSet persists both.
    @Published private(set) var manualControlFailure: CompatibilityControlFailure?
    @Published private(set) var curveControlFailure: CompatibilityControlFailure?

    @Published private(set) var controlEvidenceRecordedAt: Date?
    private let compatibilityHistoryStore: CompatibilityControlHistoryStore?
    private var isLoadingControlHistory = true
    @Published private(set) var isTestingCompatibilityControl = false
    @Published private(set) var compatibilityControlNeedsRestore = false
    @Published private var compatibilityControlText: LocalizedControlText?
    var compatibilityControlMessage: String? { compatibilityControlText?.text }
    private var compatibilityControlTask: Task<Void, Never>?
    lazy var compatibilityDevice = CompatibilityDevice.current(helperVersion: helperBuildVersion)

    // Physical fan count does not shrink between sessions. A shorter helper
    // or local response can replace the display, never the expected topology.
    private var knownFanCount = 0
    @Published private(set) var fans: [FanReading] = [] {
        didSet {
            guard fans.count > knownFanCount else { return }
            knownFanCount = fans.count
            // Earlier samples did not cover every fan. Keep the retry budget.
            controlMonitor.interrupt()
        }
    }

    @Published private(set) var mode: Mode = .automatic
    @Published private var messageText = LocalizedControlText { fanBarText("正在读取风扇…", "Reading fans…") }
    var message: String { messageText.text }
    @Published private(set) var isAvailable = false
    @Published private(set) var isBusy = false
    @Published private(set) var helperState: HelperState = .notRegistered
    @Published private(set) var temperatureHistory: [ThermalReading] = []
    @Published private(set) var usage = SystemUsage()
    /// CPU, memory, and GPU utilization over the last minute, oldest first, for trend lines.
    @Published private(set) var cpuHistory: [Double] = []
    @Published private(set) var memoryHistory: [Double] = []
    @Published private(set) var gpuHistory: [Double] = []
    private(set) var menuBarThermalResources = MenuBarThermalResources()
    let externalDriveTemperature: ExternalDriveTemperatureMonitor
    /// Apps using the most CPU; only sampled while the panel's CPU detail is open.
    @Published private(set) var topApps: TopAppsSnapshot?
    @Published private(set) var launchAtLoginEnabled = false
    @Published private(set) var launchAtLoginRequiresApproval = false
    /// Persisted default applied each time control leaves Automatic.
    @Published private(set) var defaultAutomaticRestoreDuration: AutomaticRestoreDuration = .thirtyMinutes
    /// The current manual session's duration; panel edits change only this.
    @Published private(set) var automaticRestoreDuration: AutomaticRestoreDuration = .thirtyMinutes
    @Published private(set) var automaticRestoreDeadline: Date?
    @Published private(set) var curveTemperatureCelsius: Double?
    @Published private(set) var curveOutputFraction: Float?
    /// Active smart-cooling curve (user-editable; persisted via FanCurvePreferences).
    @Published private(set) var curveProfile: FanCurveProfile
    /// Preset (built-in or custom) whose curve is active for editing / smart mode.
    @Published private(set) var curveCoolingPreset: CoolingPresetID
    /// Stored curves of the built-in presets.
    private var curvePresetSlots: [FanCoolingPreset: FanCurveProfile]
    /// User-created presets in creation order; each carries its own curve.
    @Published private(set) var customPresets: [CustomCoolingPreset]
    /// Optional preset applied automatically once when FanBar starts.
    @Published private(set) var startupCoolingPreset: CoolingPresetID?
    @Published private(set) var highTemperatureNotificationsEnabled: Bool
    /// Last accepted manual target, offered again when selecting Manual.
    @Published private(set) var customFixedRPM: Int?

    @Published private(set) var highTemperatureThresholdCelsius = ThermalAlertSettings.thresholdCelsius
    @Published private(set) var highTemperatureAlertSound = ThermalAlertSettings.sound
    @Published private(set) var isRequestingHighTemperatureNotificationPermission = false
    @Published var memoryPressureNotificationsEnabled: Bool
    @Published var memoryPressureAlertSensitivity = MemoryPressureAlertSensitivity.load()
    @Published var memoryPressureAlertSound = MemoryPressureAlertSettings.sound()
    @Published var isRequestingMemoryAlertPermission = false
    /// Non-nil while the Mac is under critical memory pressure or swap/disk exhaustion risk.
    @Published var criticalMemoryPressureAlert: MemoryPressureAssessment?
    /// Highest-memory user app fetched on demand while the critical memory banner is visible.
    @Published var topMemoryAppForBanner: TopMemoryApp?
    @Published private(set) var switchFeedback: SwitchFeedbackSignal?
    @Published private(set) var modeActionFeedback: ModeActionFeedback?
    /// What FanBar did, or is about to do, on its own; shown under the mode strip.
    @Published private(set) var controlNotice: ControlNotice?
    /// Set once the helper reports that this Mac's SMC has no fan mode key.
    @Published private(set) var manualControlUnsupported = false
    @Published private(set) var handBackRemindersEnabled = HandBackNotification.remindersEnabled
    /// With the panel open, notices stay in the panel instead of becoming notifications.
    private(set) var isPanelVisible = false
    /// Opens the panel when a hand-back notification is clicked.
    var showPanel: (() -> Void)?
    /// Injectable safe inspection actions for notification buttons and panel banners.
    var onOpenActivityMonitor: () -> Void = ActivityMonitorLauncher.open
    var onRevealInFinder: (String) -> Void = ActivityMonitorLauncher.revealInFinder(path:)

    /// Describes the per-fan target produced by the active curve output.
    /// A single range keeps the compact UI useful when fans have different
    /// hardware limits while making clear that this is a target, not a live
    /// RPM reading.
    var curveOutputSummary: String? {
        guard let fraction = curveOutputFraction,
              let range = Self.curveTargetRange(fraction: fraction, fans: fans) else {
            return nil
        }
        let minimum = range.lowerBound
        let maximum = range.upperBound
        let rpm = minimum == maximum
            ? fanBarFormat("%@ RPM", "%@ RPM", FanBarNumberFormatter.grouped(minimum))
            : fanBarFormat(
                "%@–%@ RPM",
                "%@–%@ RPM",
                FanBarNumberFormatter.grouped(minimum),
                FanBarNumberFormatter.grouped(maximum)
            )
        return fanBarFormat(
            "目标 %@（曲线输出 %.0f%%）",
            "Target %@ (curve output %.0f%%)",
            rpm,
            fraction * 100
        )
    }

    /// Lowest and highest per-fan target the helper will write for a curve
    /// fraction, using the same rule as the hardware driver.
    nonisolated static func curveTargetRange(
        fraction: Float,
        fans: [FanReading]
    ) -> ClosedRange<Int>? {
        let targets = fans.map {
            Int(FanCoolingTarget.targetRPM(
                fraction: fraction,
                minimum: Float($0.minimumRPM),
                maximum: Float($0.maximumRPM)
            ))
        }
        guard let minimum = targets.min(), let maximum = targets.max() else {
            return nil
        }
        return minimum...maximum
    }

    private let makeReadingSource: () throws -> FanReadingSource
    private let makeDiagnosticSource: @Sendable () throws -> FanReadingSource
    private let queryRunningHelperBuild: @Sendable () async -> HelperBuildQuery
    private var localClient: FanReadingSource?
    private let helperClient: any FanControlClient
    private let helperService = FanBarServiceManager()
    private let loginItemService = FanBarLoginItemManager()
    private var refreshTimer: Timer?
    private var isShuttingDown = false
    /// Optional CSV log fed by the same readings as the menu; see docs/design/temperature-logging.md.
    let temperatureLog = TemperatureLogRecorder()
    private var diagnosticSamples: [DiagnosticSample] = []
    private let widgetSnapshotDestination: WidgetSnapshotDestination
    private var lastWidgetTimelineReloadDate: Date?
    private var lastWidgetSnapshotPublishDate: Date?
    /// Last snapshot actually written to disk, ignoring `updatedAt`, so the
    /// 2s refresh timer does not re-write an unchanged snapshot every tick.
    private var lastPublishedWidgetSnapshot: FanBarWidgetSnapshot?
    private var automaticRestoreTask: Task<Void, Never>?
    /// Fires one minute before `automaticRestoreTask`.
    private var automaticRestoreWarningTask: Task<Void, Never>?
    /// Asked once per launch, when a timed manual mode first starts.
    private var requestedHandBackNotificationPermission = false
    private var curveUpdateTask: Task<Void, Never>?
    var isCurveWritePending: Bool { curveUpdateTask != nil }
    /// A hand-back sent outside a mode switch; writes wait for it as they wait for a curve step.
    private var handBackTask: Task<Void, Never>?
    /// When a profile edit arrives while a hardware write is in flight, re-apply once it finishes.
    private var pendingCurveHardwareApply = false
    private var curveMissingTemperatureSamples = 0
    private var curveLockoutBreaker = SMCWriteLockoutBreaker()
    /// Retries a mode the SMC refused; see `SMCLockoutRecovery`.
    private lazy var smcLockoutRetrier = makeSMCLockoutRetrier()
    private let systemPowerRuntime: SystemPowerRuntime
    private var powerObserver: AnyObject?
    private var localeObserver: NotificationObserverToken?
    private var externalDriveTemperatureObservation: AnyCancellable?
    private var sleepCoordinator = SystemPowerSleepCoordinator()
    var isPausedForSleep: Bool { sleepCoordinator.isPausedForSleep }
    private var controlMonitor = FanControlMonitor()
    private var controlSampleID: UInt64 = 0
    private var reapplyTask: Task<Void, Never>?
    private var failedReapplies = 0
    /// Preserves a pending mode reapplication while a user switch or curve write is in flight.
    private var needsPendingReapply = false
    /// A profile edit may need a fresh temperature. Only a wake or helper
    /// reset needs to re-establish control before normal readback resumes.
    private enum ForcedCurveWrite { case edit, reestablish }
    private var forcedCurveWrite: ForcedCurveWrite?
    @Published private var unconfirmedHandBack: UnconfirmedHandBack? {
        didSet {
            if oldValue?.issue != fanControlIssue { refreshDisplayPreferences() }
        }
    }

    var fanControlIssue: UnconfirmedHandBack.Issue? { unconfirmedHandBack?.issue }
    private var unconfirmedHandBackSessionID: UInt64 = 0
    private var unconfirmedHandBackInFlight = false
    var isFanOwnerKnown: Bool { unconfirmedHandBack == nil }
    private static let maximumFailedReapplies = 3
    private var helperMigrationAttempted = false
    private var isMigratingHelper = false
    private let startupPresetRuntime: StartupPresetRuntime
    private let startupPresetDefaults: UserDefaults?
    private var startupPresetCoordinator = StartupPresetCoordinator()
    private var highTemperatureNotificationRequestID = 0
    private var thermalAlertMonitor = ThermalAlertMonitor(
        thresholdCelsius: ThermalAlertSettings.thresholdCelsius
    )
    private var thermalAlertSoundGate = ThermalAlertSoundGate()
    var memoryPressureNotificationRequestID = 0
    var memoryPressureDeliveryGeneration = 0
    var memoryPressureAlertMonitor = MemoryPressureAlertMonitor(
        sensitivity: MemoryPressureAlertSensitivity.load()
    )
    var memoryPressureAlertSoundGate = ThermalAlertSoundGate(
        cooldown: MemoryPressureAlertSettings.soundCooldown
    )
    var memoryPressureEventSource: MemoryPressureEventSource?
    var memoryBannerTopAppGeneration = 0
    var lastMemoryBannerTopAppRefresh: Date?
    let readTopMemoryApps: @Sendable () -> [TopMemoryApp]
    /// Optional for unit-test hosts that are not application bundles; the app
    /// always uses the system notification center through the default value.
    let notificationCenter: UNUserNotificationCenter?
    private let notificationDelegate = ThermalNotificationDelegate()
    private let fixedRPMDefaults: UserDefaults?
    private let automaticRestoreTestInterval: TimeInterval?
    // One hour of readings at the two-second refresh cadence used below.
    private let maximumTemperatureSamples = 2_000
    /// The full hour is about 1,800 samples, so persisting on every tick would rewrite
    /// the whole defaults entry every two seconds. Saving every 30 seconds loses at most
    /// that much history on a crash.
    private static let temperatureHistorySaveInterval: TimeInterval = 30
    private var lastTemperatureHistorySaveDate: Date?
    private let readUsage: () -> SystemUsage
    let readMemoryPressureUsage: (SystemUsage, MemoryPressureLevel, Date) -> SystemUsage
    private let topAppsReader = TopAppsReader()
    /// Enumerating processes takes milliseconds, so it stays off the main thread.
    let topAppsQueue = DispatchQueue(label: "local.fanbar.top-apps", qos: .utility)
    private var isSamplingTopApps = false
    /// Bumped on every start and stop, so a late result from an earlier session is dropped.
    private var topAppsGeneration = 0
    /// Sixty seconds at the two-second refresh cadence.
    nonisolated static let usageHistorySampleCount = 30

    private static func appendUsage(_ value: Double?, to history: inout [Double]) {
        guard let value else { return }
        history.append(value)
        if history.count > usageHistorySampleCount {
            history.removeFirst(history.count - usageHistorySampleCount)
        }
    }

    private let automaticRestorePreferenceKey = "fanbar.automaticRestoreDuration"
    private let helperBuildVersionPreferenceKey = "fanbar.helperBuildVersion"
    private let helperBundlePathPreferenceKey = "fanbar.helperBundlePath"
    private let helperBuildVersion: String
    private let helperBundlePath: String

    /// Drives the solid-hub menu bar glyph: any mode other than macOS's own
    /// automatic control counts as FanBar being in charge.
    var isManualStatus: Bool {
        mode != .automatic
    }

    /// Where refresh ticks publish the widget snapshot. A test run must pass
    /// `.disabled` (or a temporary directory): the default writes into the
    /// real `~/Library/Group Containers` App Group container, and `swift test`
    /// must not leave anything behind outside the build directory.
    enum WidgetSnapshotDestination {
        case sharedContainer
        case directory(URL)
        case disabled

        var usesSharedContainer: Bool {
            if case .sharedContainer = self { return true }
            return false
        }
    }

    // Initializes the existing controller dependency graph and restores version-scoped evidence.
    // swiftlint:disable:next function_body_length
    init(
        automaticRestoreTestInterval: TimeInterval? = nil,
        fixedRPMDefaults: UserDefaults? = .standard,
        notificationCenter: UNUserNotificationCenter? = UNUserNotificationCenter.current(),
        widgetSnapshotDestination: WidgetSnapshotDestination = .sharedContainer,
        makeReadingSource: @escaping () throws -> FanReadingSource = { try SMCClient() },
        makeDiagnosticSource: @escaping @Sendable () throws -> FanReadingSource = { try SMCClient() },
        queryRunningHelperBuild: @escaping @Sendable () async -> HelperBuildQuery = { await HelperClient.queryRunningBuild() },
        compatibilityHistoryStore: CompatibilityControlHistoryStore? = nil,
        readUsage: (() -> SystemUsage)? = nil,
        refreshInterval: TimeInterval? = 2,
        startupPresetRuntime: StartupPresetRuntime = StartupPresetRuntime(),
        helperClient: any FanControlClient = HelperClient(),
        systemPowerRuntime: SystemPowerRuntime? = nil,
        observeMemoryPressure: Bool = true,
        readTopMemoryApps: (@Sendable () -> [TopMemoryApp])? = nil
    ) {
        self.helperClient = helperClient
        externalDriveTemperature = ExternalDriveTemperatureMonitor(
            defaults: widgetSnapshotDestination.usesSharedContainer ? .standard : nil,
            observeTopology: widgetSnapshotDestination.usesSharedContainer
        )
        self.systemPowerRuntime = SystemPowerRuntime.resolved(
            explicit: systemPowerRuntime,
            liveByDefault: widgetSnapshotDestination.usesSharedContainer
        )
        let usageReaders = SystemUsageReaders.make(customReadUsage: readUsage)
        self.readUsage = usageReaders.readUsage
        readMemoryPressureUsage = usageReaders.readMemoryPressureUsage
        self.readTopMemoryApps = readTopMemoryApps ?? { TopAppsReader.topMemoryApps(limit: 2) }
        self.makeReadingSource = makeReadingSource
        self.makeDiagnosticSource = makeDiagnosticSource
        self.queryRunningHelperBuild = queryRunningHelperBuild
        self.startupPresetRuntime = startupPresetRuntime
        helperMigrationAttempted = startupPresetRuntime.skipHelperMigration
        startupPresetDefaults = StartupPresetPreferences.resolvedDefaults(
            explicit: startupPresetRuntime.defaults,
            persistToStandardDefaults: widgetSnapshotDestination.usesSharedContainer
        )
        if let compatibilityHistoryStore {
            self.compatibilityHistoryStore = compatibilityHistoryStore
        } else if case .sharedContainer = widgetSnapshotDestination {
            self.compatibilityHistoryStore = CompatibilityControlHistoryStore(defaults: .standard)
        } else {
            self.compatibilityHistoryStore = nil
        }
        self.fixedRPMDefaults = fixedRPMDefaults
        customFixedRPM = FixedRPMPreference.load(from: fixedRPMDefaults)
        self.automaticRestoreTestInterval = automaticRestoreTestInterval
        self.notificationCenter = notificationCenter
        self.widgetSnapshotDestination = widgetSnapshotDestination
        CoolingPresetPreferences.migrateIfNeeded()
        let curveSnapshot = FanCurvePreferences.load()
        curveProfile = curveSnapshot.profile
        curveCoolingPreset = curveSnapshot.selection
        curvePresetSlots = curveSnapshot.slots
        customPresets = curveSnapshot.customPresets
        let availablePresets = FanCoolingPreset.allCases.map { CoolingPresetID.builtIn($0) }
            + curveSnapshot.customPresets.map { CoolingPresetID.custom($0.id) }
        startupCoolingPreset = StartupPresetPreferences.load(
            available: availablePresets,
            defaults: self.startupPresetDefaults
        )
        highTemperatureNotificationsEnabled = UserDefaults.standard.bool(
            forKey: ThermalAlertSettings.notificationsEnabledKey
        )
        memoryPressureNotificationsEnabled = MemoryPressureAlertSettings.isEnabled()
        helperBuildVersion = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "unknown"
        helperBundlePath = Bundle.main.bundleURL
            .resolvingSymlinksInPath()
            .standardizedFileURL.path
        let historyDevice = CompatibilityDevice.current(helperVersion: helperBuildVersion)
        let recoversFromReceipts: Bool
        if case .sharedContainer = widgetSnapshotDestination {
            recoversFromReceipts = true
        } else {
            recoversFromReceipts = false
        }
        let savedHistory = self.compatibilityHistoryStore.flatMap { store in
            Self.loadControlHistory(for: historyDevice, store: store, recoversFromReceipts: recoversFromReceipts) {
                try CompatibilityReceiptStore().receipts()
            }
        }
        if let saved = savedHistory {
            manualControlFailure = saved.manualFailure
            curveControlFailure = saved.curveFailure
            manualControlEvidence = saved.manual
            curveControlEvidence = saved.curve
            controlEvidenceRecordedAt = saved.recordedAt
            manualControlUnsupported = saved.indicatesMissingFanModeKey
        }
        isLoadingControlHistory = false
        if case .disabled = widgetSnapshotDestination {
            temperatureHistory = []
        } else {
            temperatureHistory = TemperatureHistoryStore.load()
        }
        if let savedValue = UserDefaults.standard.object(
            forKey: automaticRestorePreferenceKey
        ) as? Int,
            let savedDuration = AutomaticRestoreDuration(rawValue: savedValue) {
            defaultAutomaticRestoreDuration = savedDuration
            automaticRestoreDuration = savedDuration
        }
        notificationCenter?.delegate = notificationDelegate
        notificationDelegate.onResponse = { [weak self] actionIdentifier, requestIdentifier, topAppPath in
            Task { @MainActor in
                self?.handleNotificationResponse(
                    action: actionIdentifier,
                    request: requestIdentifier,
                    topAppPath: topAppPath
                )
            }
        }
        if observeMemoryPressure, readUsage == nil, refreshInterval != nil {
            memoryPressureEventSource = MemoryPressureEventSource { [weak self] level in
                Task { @MainActor in
                    self?.handleKernelMemoryPressureEvent(level)
                }
            }
        }
        refreshHelperStatus()
        refreshLaunchAtLoginStatus()
        refresh()
        if let refreshInterval {
            let timer = Timer(timeInterval: refreshInterval, repeats: true) { [weak self] timer in
                guard let self else { return timer.invalidate() }
                // Not a Task: a dialog opened from the main queue would hold those back and then run them all at once.
                MainActor.assumeIsolated { self.refresh() }
            }
            // Common modes: the curve must keep reacting while a dialog or menu is open.
            RunLoop.main.add(timer, forMode: .common)
            refreshTimer = timer
        }
        helperClient.onConnectionReset = { [weak self] in
            Task { @MainActor in
                self?.handleHelperConnectionReset()
            }
        }
        powerObserver = self.systemPowerRuntime.startObserver { [weak self] event in
            self?.handleSystemPowerEvent(event)
        }
        localeObserver = NotificationObserverToken(
            name: NSLocale.currentLocaleDidChangeNotification
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshDisplayPreferences() }
        }
        externalDriveTemperatureObservation = externalDriveTemperature.$display.dropFirst().sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    /// Repaints controller-backed views and republishes the widget snapshot
    /// after language, temperature-unit or system-locale changes.
    func refreshDisplayPreferences() {
        objectWillChange.send()
        if isAvailable, let thermal = compatibilityObservation?.thermal ?? temperatureHistory.last {
            publishWidgetSnapshot(thermal: thermal)
        } else if !isAvailable {
            publishUnavailableWidgetSnapshot()
        }
    }

    func handleSystemPowerEvent(_ event: SystemPowerEvent) {
        guard !isShuttingDown else { return }
        externalDriveTemperature.handlePower(event)
        if case .willSleep = event {
            controlMonitor.interrupt()
            resetMemoryPressureMonitorForSleep()
        }
        let effect = sleepCoordinator.handle(
            event,
            automaticRestoreDeadline: automaticRestoreDeadline,
            now: systemPowerRuntime.now()
        )
        if effect.cancelReapply {
            reapplyTask?.cancel()
            reapplyTask = nil
            needsPendingReapply = false
        }
        if effect.clearPendingCurveApply {
            pendingCurveHardwareApply = false
        }
        if effect.pauseRestoreTimer {
            pauseAutomaticRestoreTasks()
        }
        if effect.scheduleReapply {
            // Reconcile a lost, disabled service before resuming the restore timer so an
            // expiring timer cannot announce normal macOS control without confirmation.
            refreshServiceStatus()
        }
        if let remaining = effect.resumeRestoreInterval {
            resumeAutomaticRestore(remaining: remaining)
        }
        if effect.restartLockoutRetrier {
            smcLockoutRetrier.restartAfterWake()
        }
        if effect.scheduleReapply {
            // The SMC may reset fan modes during sleep and answers slowly
            // right after wake; give it a moment before writing again.
            scheduleReapplyCurrentMode(after: systemPowerRuntime.reapplyDelay)
        }
    }

    private func pauseAutomaticRestoreTasks() {
        automaticRestoreTask?.cancel()
        automaticRestoreTask = nil
        // Rescheduled from the remaining time on wake, warning included.
        automaticRestoreWarningTask?.cancel()
        automaticRestoreWarningTask = nil
    }

    private func resumeAutomaticRestore(remaining: TimeInterval) {
        guard mode != .automatic, automaticRestoreDuration != .never else { return }
        scheduleAutomaticRestore(interval: remaining)
    }

    private func handleHelperConnectionReset() {
        guard !isShuttingDown else { return }
        controlMonitor.interrupt()
        failedReapplies = 0
        if mode == .temperatureCurve {
            forcedCurveWrite = .reestablish
        }
        refreshServiceStatus()
        scheduleReapplyCurrentMode(after: min(1, systemPowerRuntime.reapplyDelay))
    }

    /// Stop issuing manual targets. Retry only the release until the helper confirms it.
    private func endUnconfirmedSession(
        trigger: RestoreTrigger = .serviceStopped,
        issue: UnconfirmedHandBack.Issue = .serviceUnavailable
    ) {
        let resumable = currentResumableMode
        let sessionDuration = automaticRestoreDuration
        failedReapplies = 0
        needsPendingReapply = false
        reapplyTask?.cancel()
        reapplyTask = nil
        mode = .automatic
        clearTemperatureCurveState()
        clearAutomaticRestore()
        clearModeActionFeedback()
        unconfirmedHandBackSessionID += 1
        let attempted = issue == .unconfirmed ? systemPowerRuntime.now() : Date.distantPast
        unconfirmedHandBack = UnconfirmedHandBack(lastAttempt: attempted, issue: issue)
        messageText = issue.title
        if trigger == .controlLost {
            controlNotice = nil
            postUnconfirmedNotification(issue)
        } else {
            announceHandBack(of: resumable, trigger: trigger, duration: sessionDuration)
        }
        requestUnconfirmedHandBack()
    }

    private func needsUnconfirmedHandBack(for sessionID: UInt64) -> Bool {
        unconfirmedHandBack != nil && unconfirmedHandBackSessionID == sessionID
    }

    private func confirmUnconfirmedHandBack(for sessionID: UInt64) {
        guard needsUnconfirmedHandBack(for: sessionID) else { return }
        if compatibilityControlNeedsRestore { clearCompatibilityRestoreWarning() }
        unconfirmedHandBack = nil
        messageText = LocalizedControlText { fanBarText("由 macOS 自动管理", "Managed automatically by macOS") }
        removeDeliveredHandBackNotification(HandBackNotification.endedIdentifier)
        if modeActionFeedback?.unconfirmedHandBackSessionID == sessionID {
            clearModeActionFeedback()
        }
    }

    /// A crashed helper left the fans at their last target; a new one can still hand them back.
    /// Keeps at most one restore in flight and paces retries with the service-status check.
    private func requestUnconfirmedHandBack() {
        let now = systemPowerRuntime.now()
        guard !isShuttingDown, let last = unconfirmedHandBack?.lastAttempt,
              !unconfirmedHandBackInFlight,
              now.timeIntervalSince(last) >= Self.settledServiceStatusInterval,
              helperState == .enabled, mode == .automatic, !isPausedForSleep else { return }
        startUnconfirmedHandBack(sessionID: unconfirmedHandBackSessionID)
    }

    private func startUnconfirmedHandBack(sessionID: UInt64) {
        unconfirmedHandBackInFlight = true
        let previous = handBackTask
        handBackTask = Task { [weak self, helperClient] in
            await previous?.value
            guard let self else { return }
            defer { self.unconfirmedHandBackInFlight = false }
            guard self.needsUnconfirmedHandBack(for: sessionID),
                  !self.isShuttingDown,
                  self.mode == .automatic,
                  !self.isBusy,
                  !self.isPausedForSleep else { return }
            self.refreshHelperRegistration()
            guard self.helperState == .enabled else { return }
            self.unconfirmedHandBack?.lastAttempt = self.systemPowerRuntime.now()
            do {
                try await helperClient.restoreAutomatic()
                try await self.verifyCompatibilityReleaseIfNeeded()
                self.confirmUnconfirmedHandBack(for: sessionID)
            } catch {
                guard self.needsUnconfirmedHandBack(for: sessionID) else { return }
                let issue = self.handBackIssue(for: error)
                if self.fanControlIssue != issue, self.controlNotice == nil {
                    self.postUnconfirmedNotification(issue)
                }
                self.unconfirmedHandBack = UnconfirmedHandBack(lastAttempt: self.systemPowerRuntime.now(), issue: issue)
                self.messageText = issue.title
                if self.modeActionFeedback?.unconfirmedHandBackSessionID == sessionID {
                    self.reportRestoreFailure(error)
                }
            }
        }
    }

    /// A repeated manual target failed. While no helper can be reached, launchd may still be
    /// starting it, so try again a few times. A new helper that refuses the speed has left the
    /// fans with macOS. Returns false for a failure that leaves the session as it was.
    private func handleFailedRepeat(_ error: Error, serviceWasLost: Bool) -> Bool {
        let isUnreachable = helperSettingsActionNeeded(for: error)
        let isTimeout = (error as? HelperClientError)?.isTimeout == true
        guard !isTimeout, isUnreachable || serviceWasLost else { return false }
        clearModeActionFeedback()
        messageText = Self.unreachableServiceTitle
        // Waking repeats the mode, so an attempt cut short by sleep decides nothing.
        guard !isPausedForSleep else { return true }
        failedReapplies += 1
        if isUnreachable, failedReapplies < Self.maximumFailedReapplies {
            scheduleReapplyCurrentMode(after: systemPowerRuntime.reapplyDelay)
        } else {
            endUnconfirmedSession()
        }
        return true
    }

    private func handBackIssue(for error: Error) -> UnconfirmedHandBack.Issue {
        helperSettingsActionNeeded(for: error) || helperClient.isConnectionLost ? .serviceUnavailable : .unconfirmed
    }

    private func endSessionAfterFailedRestore(_ error: Error, trigger: RestoreTrigger) {
        // A sleeping helper explicitly rejects all switches until full wake.
        if trigger == .user, isPausedForSleep, (error as? HelperClientError)?.failure?.code == .systemSleeping { return }
        guard mode != .automatic || !isFanOwnerKnown else { return }
        let issue = handBackIssue(for: error)
        // Timer and missing-sensor notices describe successful releases.
        // On refusal, end the session and retry only the hand-back.
        let reason: RestoreTrigger = switch trigger {
        case .user, .controlLost: trigger
        default: issue == .serviceUnavailable ? .serviceStopped : .controlLost
        }
        endUnconfirmedSession(trigger: reason, issue: issue)
    }

    private func completeControlSwitch(resetsAutomaticRestore: Bool, startsSession: Bool) {
        // Set Active in the editor starts control without resetting the timer.
        // Repeating a fixed target after sleep or reconnect keeps the retry budget.
        if startsSession {
            controlMonitor = FanControlMonitor()
        } else {
            controlMonitor.interrupt()
        }
        if !isFanOwnerKnown { removeDeliveredHandBackNotification(HandBackNotification.endedIdentifier) }
        unconfirmedHandBack = nil
        needsPendingReapply = false
        reapplyTask?.cancel()
        reapplyTask = nil
        failedReapplies = 0
        let resumeInterval = sleepCoordinator.noteExplicitControlSwitchSucceeded(
            resetsAutomaticRestore: resetsAutomaticRestore
        )
        if resetsAutomaticRestore {
            scheduleAutomaticRestore()
        } else if let resumeInterval {
            resumeAutomaticRestore(remaining: resumeInterval)
        }
    }

    private func completeAutomaticRestoreSwitch(trigger: RestoreTrigger) {
        guard trigger == .user else { return }
        _ = sleepCoordinator.noteExplicitControlSwitchSucceeded(resetsAutomaticRestore: true)
    }

    private func scheduleReapplyCurrentMode(after delay: TimeInterval) {
        guard !isShuttingDown else { return }
        reapplyTask?.cancel()
        reapplyTask = nil
        guard mode != .automatic, !isPausedForSleep else {
            needsPendingReapply = false
            return
        }
        needsPendingReapply = true
        reapplyTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            self.reapplyTask = nil
            guard !self.isPausedForSleep else { return }
            // Waiting for an in-flight switch must not exhaust recovery; resume once it settles.
            guard !self.isBusy, self.curveUpdateTask == nil else { return }
            self.needsPendingReapply = false
            self.reapplyCurrentMode()
        }
    }

    private func resumePendingReapplyIfNeeded() {
        guard !isShuttingDown, !isBusy, curveUpdateTask == nil, !isPausedForSleep, mode != .automatic else { return }
        if helperClient.isConnectionLost, helperState != .enabled {
            endUnconfirmedSession()
            return
        }
        guard needsPendingReapply, reapplyTask == nil else { return }
        needsPendingReapply = false
        reapplyCurrentMode()
    }

    private func reapplyCurrentMode() {
        guard mode != .automatic, !releaseIfOverdue() else { return }
        refreshHelperRegistration()
        guard helperState == .enabled else {
            restoreAutomatic(trigger: .controlLost)
            return
        }
        switch mode {
        case .automatic:
            break
        case .temperatureCurve:
            forcedCurveWrite = .reestablish
            if let reading = latestThermalReading() {
                updateTemperatureCurve(using: reading, force: true)
            }
        case .fixed(let rpm):
            applyFixedRPM(rpm, resetsAutomaticRestore: false)
        }
    }

    /// Seconds between service-status checks once both services are settled.
    /// Each check is a synchronous XPC round trip to the system's service
    /// daemon on the main thread, so it is too costly for every 2 s tick.
    private static let settledServiceStatusInterval: TimeInterval = 30
    private var lastServiceStatusRefresh = Date.distantPast

    /// Re-reads the helper and login item status now, e.g. when the panel opens.
    func refreshServiceStatus() {
        refreshHelperStatus()
        refreshLaunchAtLoginStatus()
        lastServiceStatusRefresh = Date()
    }

    /// Enumerating processes costs several milliseconds, so it runs only while the panel is
    /// open with its CPU detail expanded. A first reading follows half a second after opening
    /// instead of waiting for the next two-second tick.
    func setTopAppsSampling(_ enabled: Bool) {
        guard enabled != isSamplingTopApps else { return }
        isSamplingTopApps = enabled
        topAppsGeneration += 1
        topApps = nil
        let reader = topAppsReader
        topAppsQueue.async {
            reader.reset()
            if enabled { _ = reader.sample() }
        }
        if enabled { sampleTopApps(after: 0.5) }
    }

    private func sampleTopApps(after delay: TimeInterval = 0) {
        let reader = topAppsReader
        let generation = topAppsGeneration
        topAppsQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let snapshot = reader.sample() else { return }
            Task { @MainActor in
                guard let self, self.isSamplingTopApps, self.topAppsGeneration == generation else { return }
                self.topApps = snapshot
            }
        }
    }

    private func refreshUsage() {
        // Usage comes from public system counters, so it still updates while the helper is unavailable.
        usage = readUsage()
        evaluateMemoryPressure(using: usage)
        Self.appendUsage(usage.cpuFraction, to: &cpuHistory)
        Self.appendUsage(usage.memoryFraction, to: &memoryHistory)
        Self.appendUsage(usage.gpuFraction, to: &gpuHistory)
        if isSamplingTopApps {
            sampleTopApps()
        }
    }

    func refresh() {
        guard !isShuttingDown else { return }
        controlSampleID &+= 1
        // Start any due background monitoring after the normal thermal and fan refresh.
        defer { externalDriveTemperature.poll() }
        // While a service still needs setup or approval, keep polling every
        // tick so approving it in System Settings shows up right away.
        let isSettled = helperState == .enabled && !launchAtLoginRequiresApproval
        if !isSettled
            || Date().timeIntervalSince(lastServiceStatusRefresh) >= Self.settledServiceStatusInterval {
            refreshServiceStatus()
        }
        // A switch in flight decides on its own who drives the fans.
        if !isBusy { requestUnconfirmedHandBack() }
        refreshUsage()
        if localClient == nil {
            do {
                localClient = try makeReadingSource()
            } catch {
                recordMissingFanSample()
                menuBarThermalResources.record(thermal: nil, fans: [])
                recordDiagnosticSample(error: error)
                compatibilityObservation = CompatibilityObservation(
                    sampledAt: Date(), thermal: nil, fanCount: nil, connectionFailed: true
                )
                isAvailable = false
                messageText = LocalizedControlText { error.localizedDescription }
                return
            }
        }
        guard let localClient else { return }
        let observedAt = systemPowerRuntime.now()
        let thermal = localClient.thermalReading()
        appendTemperature(thermal)
        do {
            fans = try localClient.fans()
            menuBarThermalResources.record(thermal: thermal, fans: fans)
            temperatureLog.record(thermal: thermal, fans: fans, mode: mode)
            recordDiagnosticSample(thermal: thermal, fanCount: fans.count)
            compatibilityObservation = CompatibilityObservation(
                sampledAt: thermal.sampledAt, thermal: thermal, fanCount: fans.count, connectionFailed: false
            )
            helperClient.setExpectedFanCount(fans.count)
            evaluateThermalAlerts(using: thermal)
            publishWidgetSnapshot(thermal: thermal)
            refreshControl(source: localClient, thermal: thermal, observedAt: observedAt)
            isAvailable = true
            if mode == .automatic {
                // Permission state has its own actionable row; keep the header focused on fan mode.
                messageText = fanControlIssue?.title
                    ?? LocalizedControlText { fanBarText("由 macOS 自动管理", "Managed automatically by macOS") }
            }
            applyStartupPresetIfNeeded()
        } catch {
            // Fanless Macs report no fan keys; the temperatures read above are still worth logging.
            menuBarThermalResources.record(thermal: thermal, fans: [])
            temperatureLog.record(thermal: thermal, fans: [], mode: mode)
            recordDiagnosticSample(thermal: thermal, error: error)
            compatibilityObservation = CompatibilityObservation(
                sampledAt: thermal.sampledAt, thermal: thermal, fanCount: nil, connectionFailed: false
            )
            recordMissingFanSample()
            // The IOKit connection can go stale across sleep; reopen next tick.
            self.localClient = nil
            isAvailable = false
            publishUnavailableWidgetSnapshot()
            messageText = LocalizedControlText { error.localizedDescription }
        }
    }

    /// The displayed deadline can be reached before the sleeping timer task
    /// wakes up, for example after a forward wall-clock change.
    private func releaseIfOverdue() -> Bool {
        guard !isShuttingDown, mode != .automatic, !isBusy, !isPausedForSleep,
              let deadline = automaticRestoreDeadline, deadline <= systemPowerRuntime.now() else { return false }
        restoreAutomaticAfterTimer()
        return true
    }

    private func prepareControlRefresh() -> Bool {
        !isShuttingDown && mode != .automatic && !isBusy && !isPausedForSleep
            && !releaseIfOverdue() && !needsPendingReapply && reapplyTask == nil
    }

    private func recordMissingFanSample() {
        guard prepareControlRefresh(), !isCurveWritePending, !helperClient.isConnectionLost else { return }
        if controlMonitor.observe(nil, count: 0, now: systemPowerRuntime.now()) == .handBack {
            restoreAutomatic(trigger: .controlLost)
        }
    }

    private func refreshControl(source: FanReadingSource, thermal: ThermalReading, observedAt: Date) {
        guard prepareControlRefresh(), !isCurveWritePending else { return }
        // The helper reconnect path may still need a forced write when
        // temperatures return. Let that write establish the connection first.
        // Registration status alone does not invalidate a live connection.
        // Keep regulating a verified manual session even if approval changed.
        if forcedCurveWrite != .reestablish || helperState != .enabled,
           !helperClient.isConnectionLost, let reader = source as? FanModeReading {
            let modes = fans.count == knownFanCount ? reader.fanModes(count: knownFanCount) : nil
            switch controlMonitor.observe(modes, count: knownFanCount, now: systemPowerRuntime.now()) {
            case .normal: break
            case .wait: return
            case .handBack:
                restoreAutomatic(trigger: .controlLost)
                return
            case .reapply:
                recoverFanControl(thermal: thermal, observedAt: observedAt)
                return
            }
        }
        if mode == .temperatureCurve { updateTemperatureCurve(using: thermal) }
    }

    /// Serialize with ordinary curve steps and user switches. A correction has
    /// no wake retries, preference writes, timer resets or explicit switch effects.
    private func recoverFanControl(thermal: ThermalReading, observedAt: Date) {
        let sampleID = controlSampleID
        curveUpdateTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.finishHardwareWrite() }
            guard !Task.isCancelled, self.prepareControlRefresh(), !self.helperClient.isConnectionLost else { return }
            // The normal registration check is cached for up to 30 seconds.
            // Recheck at the write boundary, including changes while queued.
            self.refreshHelperStatus()
            guard self.prepareControlRefresh(), !self.helperClient.isConnectionLost else { return }
            // Stale telemetry rules out a manual correction, never a safety release.
            guard self.helperState == .enabled, !self.isMigratingHelper,
                  [.nominal, .fair].contains(self.systemPowerRuntime.thermalState()) else {
                self.restoreAutomatic(trigger: .controlLost)
                return
            }
            let now = self.systemPowerRuntime.now()
            guard sampleID == self.controlSampleID, (0...2).contains(now.timeIntervalSince(observedAt)) else {
                if self.controlMonitor.discardUnsentRecovery(at: now) == .handBack {
                    self.restoreAutomatic(trigger: .controlLost)
                }
                return
            }
            do {
                switch self.mode {
                case .automatic: return
                case .fixed(let rpm):
                    try await self.helperClient.setAllFans(rpm: rpm, allowReconnect: false)
                case .temperatureCurve:
                    guard let temperature = self.controlTemperature(from: thermal),
                          self.curveProfile.fraction(at: temperature) > 0 else {
                        self.restoreAutomatic(trigger: .controlLost)
                        return
                    }
                    let fraction = self.curveProfile.fraction(at: temperature)
                    // The target includes all edits so far. Preserve edits arriving during the await.
                    self.pendingCurveHardwareApply = false
                    if self.forcedCurveWrite == .edit { self.forcedCurveWrite = nil }
                    try await self.helperClient.setCoolingFraction(fraction, allowReconnect: false)
                    self.curveTemperatureCelsius = temperature
                    self.curveMissingTemperatureSamples = 0
                    self.curveOutputFraction = fraction
                    self.curveLockoutBreaker.reset()
                    self.updateCurveMessage()
                }
            } catch {
                guard !self.isBusy, !self.isPausedForSleep, self.mode != .automatic else { return }
                self.restoreAutomatic(trigger: .controlLost)
            }
        }
    }

    /// Read-only diagnostic path: never refresh modes, register services or issue helper writes.
    func detectCompatibility() {
        do {
            if localClient == nil { localClient = try makeReadingSource() }
            guard let source = localClient else { return }
            let thermal = source.thermalReading()
            let count = try? source.fans().count
            compatibilityObservation = CompatibilityObservation(
                sampledAt: thermal.sampledAt, thermal: thermal, fanCount: count, connectionFailed: false
            )
            if count == nil { localClient = nil }
        } catch {
            compatibilityObservation = CompatibilityObservation(
                sampledAt: Date(), thermal: nil, fanCount: nil, connectionFailed: true
            )
        }
    }

    private func recordDiagnosticSample(thermal: ThermalReading? = nil, fanCount: Int? = nil, error: Error? = nil) {
        let code: Int32?
        if let smcError = error as? SMCError {
            switch smcError {
            case .unavailable(let value), .unsupportedKey(_, let value), .writeFailed(_, let value): code = value
            }
        } else {
            code = error == nil ? nil : -1
        }
        diagnosticSamples.append(DiagnosticSample(sampledAt: Date(), thermal: thermal,
            fanCount: fanCount, errorCode: code,
            stage: thermal == nil ? "connect" : fanCount == nil ? "fanRead" : "sample"))
        diagnosticSamples = Array(diagnosticSamples.suffix(30))
    }

    /// Explicit collection only. Does not call refresh(), change fan modes, or request authorization.
    /// Slow evidence is gathered off the main actor with a dedicated read-only SMC reader.
    func collectDiagnosticReport() async -> DiagnosticReport {
        let state: String
        switch helperState {
        case .enabled: state = "enabled"
        case .requiresApproval: state = "requiresApproval"
        case .notRegistered: state = "notRegistered"
        case .unavailable: state = "unavailable"
        }
        var report = DiagnosticReport(diagnosticID: UUID().uuidString.lowercased(),
            capturedAt: ISO8601DateFormatter().string(from: Date()), device: compatibilityDevice,
            helperState: state, probes: [])
        report.helperStateSource = "runtime"
        report.runtimeContext = DiagnosticRuntimeContext.current()
        report.recentSamples = diagnosticSamples.filter { Date().timeIntervalSince($0.sampledAt) <= 60 }
        let makeSource = makeDiagnosticSource
        async let backgroundEvidence = Task.detached(priority: .userInitiated) {
            DiagnosticBackgroundEvidence.collect(makeSource: makeSource)
        }.value
        report.runningHelper = await Self.runningHelper(state: helperState, query: queryRunningHelperBuild)
        let evidence = await backgroundEvidence
        report.runtimeEvents = RuntimeDiagnostics.shared.snapshot() + evidence.helperEvents
        report.helperLogAvailable = evidence.helperLogAvailable
        report.crashes = evidence.crashes
        report.crashLogAvailable = evidence.crashLogAvailable
        report.thermal = evidence.thermal
        report.fanCount = evidence.fanCount
        report.connectionErrorCode = evidence.connectionErrorCode
        report.probes = evidence.probes
        report.discovery = evidence.discovery
        return report
    }

    /// Saved control evidence for this device/version. Recovering it from report receipts reads
    /// the Keychain, so that is tried once per device/version, not on every launch.
    static func loadControlHistory(
        for device: CompatibilityDevice, store: CompatibilityControlHistoryStore, recoversFromReceipts: Bool,
        loadReceipts: () throws -> [CompatibilitySavedReceipt]
    ) -> CompatibilityControlHistory? {
        if let saved = store.load(for: device) { return saved }
        guard recoversFromReceipts, store.needsRecovery(for: device) else { return nil }
        store.markRecoveryAttempted(for: device)
        guard let receipts = try? loadReceipts(),
              let recovered = CompatibilityControlHistoryStore.recover(from: receipts, for: device) else { return nil }
        store.save(recovered)
        return recovered
    }

    /// Restoration failure outranks a control error, which outranks cancellation.
    static func compatibilityControlMessage(for result: CompatibilityControlTestResult) -> String {
        guard result.restored else {
            return fanBarFormat("恢复系统控制失败：%@。请点击“恢复系统控制”重试。",
                "Restoring system control failed: %@. Retry Restore System Control.",
                result.currentRestoreError ?? result.currentControlError ?? "unknown")
        }
        if let error = result.currentControlError {
            return fanBarFormat("控制测试失败：%@。已恢复系统自动控制。",
                "Control test failed: %@. System automatic control restored.", error)
        }
        if result.cancelled {
            return fanBarText("控制测试已取消，已恢复系统自动控制。", "Control test cancelled. System automatic control restored.")
        }
        return fanBarText("控制测试结束，已恢复系统自动控制。请查看各项结果。",
            "Control test finished; system automatic control restored. Review the results below.")
    }

    /// Ask only a registered, approved helper: diagnostics must never register or approve one.
    /// The query can make launchd start an enabled helper on demand, which changes no fan state.
    static func runningHelper(
        state: HelperState, query: @Sendable () async -> HelperBuildQuery
    ) async -> DiagnosticRunningHelper {
        DiagnosticRunningHelper(state == .enabled ? await query() : nil)
    }

    private func persistCompatibilityControlEvidence() {
        guard !isLoadingControlHistory, !isTestingCompatibilityControl, let compatibilityHistoryStore else { return }
        let record = CompatibilityControlHistory(device: compatibilityDevice, manual: manualControlEvidence,
            curve: curveControlEvidence, manualFailure: manualControlFailure, curveFailure: curveControlFailure,
            recordedAt: Date())
        compatibilityHistoryStore.save(record)
        controlEvidenceRecordedAt = record.recordedAt
    }

    /// Tests start only from system control, so restoration has one unambiguous target.
    func testCompatibilityControl() {
        guard !isShuttingDown, !isBusy, helperState == .enabled, mode == .automatic else { return }
        // The test drives the fans itself; neither a lockout retry nor a pending
        // startup preset may take over afterwards.
        smcLockoutRetrier.cancel()
        startupPresetCoordinator.cancel()
        isBusy = true
        isTestingCompatibilityControl = true
        compatibilityControlText = LocalizedControlText { fanBarText("正在测试控制能力并恢复系统控制…", "Testing control and restoring system control…") }
        compatibilityControlTask = Task {
            await finishPendingCurveUpdate()
            guard !isShuttingDown else { return }
            let fraction = latestThermalReading().flatMap { reading in
                controlTemperature(from: reading, profile: curveProfile).map { curveProfile.fraction(at: $0) }
            }
            let session = CompatibilityControlSession(
                client: helperClient,
                knownFanCount: { self.knownFanCount },
                isApproved: {
                    self.refreshHelperRegistration()
                    return self.helperState == .enabled
                }
            )
            let result = await CompatibilityControlTest.run(client: session, curveFraction: fraction)
            knownFanCount = max(knownFanCount, session.expectedCount)
            if !result.restored {
                compatibilityControlNeedsRestore = true
                endUnconfirmedSession(trigger: .controlLost, issue: .unconfirmed)
            } else if result.didConfirmRestore {
                confirmUnconfirmedHandBack(for: unconfirmedHandBackSessionID)
            }
            if !Task.isCancelled {
                if result.manual != .unverified {
                    manualControlFailure = result.manualFailure
                    manualControlEvidence = result.manual
                }
                if result.curve != .unverified {
                    curveControlFailure = result.curveFailure
                    curveControlEvidence = result.curve
                }
            }
            compatibilityControlText = LocalizedControlText { Self.compatibilityControlMessage(for: result) }
            isTestingCompatibilityControl = false
            if !Task.isCancelled, result.manual != .unverified || result.curve != .unverified {
                persistCompatibilityControlEvidence()
            }
            isBusy = false
            compatibilityControlTask = nil
            detectCompatibility()
        }
    }

    func cancelCompatibilityControlTest() {
        compatibilityControlTask?.cancel()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try loginItemService.register()
            } else {
                try loginItemService.unregister()
            }
            refreshLaunchAtLoginStatus()
            if launchAtLoginRequiresApproval {
                messageText = LocalizedControlText { fanBarText("请在“登录项与扩展”中允许 FanBar", "Allow FanBar in Login Items & Extensions") }
            }
        } catch {
            refreshLaunchAtLoginStatus()
            messageText = LocalizedControlText {
                fanBarFormat("无法更新登录项：%@", "Unable to update login item: %@", error.localizedDescription)
            }
        }
    }

    func openLoginItemSettings() {
        FanBarServiceManager.openLoginItemsSettings()
    }

    func enableHelper() {
        do {
            try helperService.register()
            refreshHelperStatus()
            if helperState == .requiresApproval {
                messageText = LocalizedControlText { fanBarText("请在“登录项与扩展”中允许 FanBar", "Allow FanBar in Login Items & Extensions") }
                helperService.openSettings()
            } else {
                messageText = LocalizedControlText { [state = helperState] in state.title }
            }
        } catch {
            refreshHelperStatus()
            messageText = LocalizedControlText {
                fanBarFormat("无法注册控制服务：%@", "Unable to register control service: %@", error.localizedDescription)
            }
            if helperState == .requiresApproval {
                helperService.openSettings()
            }
        }
    }

    func openHelperSettings() {
        helperService.openSettings()
    }

    static let fixedRPMPresets = [2500, 3500, 4500, 5500]

    /// The RPM range every fan can hold: from the highest fan minimum to the
    /// lowest fan maximum, so one target is valid for all fans. Nil until the
    /// fans have been read or when their ranges do not overlap.
    var fixedRPMRange: ClosedRange<Int>? {
        guard let lower = fans.map(\.minimumRPM).max(),
              let upper = fans.map(\.maximumRPM).min(),
              lower > 0, lower <= upper else { return nil }
        return lower...upper
    }

    func setFixedRPM(_ rpm: Int) {
        startupPresetCoordinator.cancel()
        controlNotice = nil
        applyFixedRPM(rpm, resetsAutomaticRestore: true)
    }

    /// Applies a hand-entered RPM. Values outside the hardware range are
    /// rejected here too, not only in the editor.
    func setCustomFixedRPM(_ rpm: Int) {
        guard let range = fixedRPMRange, range.contains(rpm) else {
            let failure = LocalizedControlText { fanBarText("转速超出风扇支持的范围", "That RPM is outside the fans' supported range") }
            messageText = failure
            let title = fixedRPMRange.map { range in
                LocalizedControlText {
                    fanBarFormat(
                        "转速需在 %@–%@ RPM 之间",
                        "Choose %@–%@ RPM",
                        FanBarNumberFormatter.grouped(range.lowerBound),
                        FanBarNumberFormatter.grouped(range.upperBound)
                    )
                }
            }
            modeActionFeedback = ModeActionFeedback(
                kind: .failure,
                localizedMessage: failure,
                title: title,
                safety: LocalizedControlText { fanBarText("风扇保持原转速", "Fans keep their current speed") }
            )
            return
        }
        setFixedRPM(rpm)
    }

    private func applyFixedRPM(_ rpm: Int, resetsAutomaticRestore: Bool) {
        guard !isShuttingDown, helperState == .enabled, !isBusy else {
            rejectSwitchBeforeRequest()
            return
        }
        isBusy = true
        if resetsAutomaticRestore { switchFeedback = .began }
        let progress = LocalizedControlText { fanBarFormat("正在切换到 %d RPM…", "Switching to %d RPM…", rpm) }
        messageText = progress
        beginModeAction(progress)
        Task {
            await finishPendingCurveUpdate()
            guard !isShuttingDown else { return }
            let serviceWasLost = helperClient.isConnectionLost
            do {
                let rememberedRPM = try await FixedRPMPreference.apply(rpm, to: fixedRPMDefaults) { target in
                    try await helperClient.setAllFans(rpm: target)
                }
                manualControlFailure = nil
                manualControlEvidence = .requestSucceeded
                mode = .fixed(rpm)
                // Remember the accepted target, including values that match a preset.
                customFixedRPM = rememberedRPM
                clearTemperatureCurveState()
                completeControlSwitch(resetsAutomaticRestore: resetsAutomaticRestore, startsSession: resetsAutomaticRestore)
                messageText = LocalizedControlText { fanBarFormat("固定目标：%d RPM", "Fixed target: %d RPM", rpm) }
                if let readings = try? await helperClient.fans() {
                    fans = readings
                }
                clearModeActionFeedback()
                if resetsAutomaticRestore { switchFeedback = .ended(successfully: true) }
            } catch where !resetsAutomaticRestore && handleFailedRepeat(error, serviceWasLost: serviceWasLost) {
                // Handled: the speed will be repeated, or the session has ended.
            } catch {
                // A failed repeat (sleep, helper restart) is not compatibility evidence.
                if resetsAutomaticRestore {
                    manualControlFailure = CompatibilityControlFailure(error: error)
                    manualControlEvidence = .requestFailed
                }
                let failure = LocalizedControlText {
                    fanBarFormat("控制失败：%@", "Control failed: %@", error.localizedDescription)
                }
                messageText = failure
                failSwitch(
                    error: error,
                    message: failure,
                    title: LocalizedControlText {
                        fanBarText("风扇没有响应，固定转速未生效", "The fans didn't respond; the fixed speed didn't apply")
                    },
                    retry: .fixed(rpm)
                )
                if resetsAutomaticRestore { switchFeedback = .ended(successfully: false) }
            }
            isBusy = false
            resumePendingReapplyIfNeeded()
        }
    }

    /// Activates a cooling preset by running its temperature curve (menu entry).
    func setCoolingPreset(_ preset: CoolingPresetID) {
        controlNotice = nil
        selectCoolingCurvePreset(preset, enableControl: true, resetsAutomaticRestore: true)
    }

    func setAutomatic() {
        startupPresetCoordinator.cancel()
        controlNotice = nil
        if let restoreOverride = startupPresetRuntime.restoreAutomatic {
            completeAutomaticRestoreSwitch(trigger: .user)
            restoreOverride()
            return
        }
        restoreAutomatic(trigger: .user)
    }

    /// Saves the preset to apply on future launches without changing the active mode now.
    func setStartupCoolingPreset(_ preset: CoolingPresetID?) {
        let validated = preset.flatMap { presetExists($0) ? $0 : nil }
        startupCoolingPreset = validated
        StartupPresetPreferences.save(validated, defaults: startupPresetDefaults)
        startupPresetCoordinator.cancelIfPending()
    }

    /// Arms the configured startup preset once per launch and applies it as soon
    /// as the helper and live sensor readings are ready.
    func beginStartupPresetApplication() {
        startupPresetCoordinator.arm(preset: startupCoolingPreset, at: startupPresetRuntime.now())
        applyStartupPresetIfNeeded()
    }

    private func applyStartupPresetIfNeeded() {
        guard !isPausedForSleep, let preset = startupPresetCoordinator.pendingPreset else { return }
        guard presetExists(preset) else {
            startupPresetCoordinator.cancel()
            return
        }
        let profile = curveProfile(for: preset)
        // Require a live reading from this session rather than disk-loaded history.
        let hasUsableTemperature = compatibilityObservation?.thermal.flatMap {
            controlTemperature(from: $0, profile: profile)
        } != nil
        let readiness = StartupPresetCoordinator.Readiness(
            helperEnabled: helperState == .enabled,
            helperMigrating: isMigratingHelper,
            hasFans: !fans.isEmpty,
            hasUsableTemperature: hasUsableTemperature,
            isBusy: isBusy,
            isAutomaticMode: mode == .automatic,
            manualControlUnsupported: manualControlUnsupported
        )
        guard let target = startupPresetCoordinator.consumePresetIfReady(
            readiness,
            at: startupPresetRuntime.now()
        ) else { return }
        if let applyOverride = startupPresetRuntime.applyPreset {
            applyOverride(self, target)
        } else {
            setCoolingPreset(target)
        }
    }

    // MARK: Notices and recovery

    func dismissControlNotice() {
        if case .handBackSoon = controlNotice {
            removeDeliveredHandBackNotification(HandBackNotification.soonIdentifier)
        }
        controlNotice = nil
    }

    /// Turns a handed-back mode on again for `duration`, as "Turn on again" and "Try again" do.
    func turnOnAgain(_ resumable: ResumableMode, for duration: AutomaticRestoreDuration) {
        guard mode == .automatic else { return }
        removeDeliveredHandBackNotification(HandBackNotification.endedIdentifier)
        automaticRestoreDuration = duration
        switch resumable {
        case .preset(let preset): setCoolingPreset(preset)
        case .fixed(let rpm):
            controlNotice = nil
            setFixedRPM(rpm)
        }
    }

    /// Runs the failure banner's button.
    func performRecovery(_ recovery: ModeActionFeedback.Recovery) {
        switch recovery {
        case .retry(.preset(let preset)): setCoolingPreset(preset)
        case .retry(.fixed(let rpm)): setFixedRPM(rpm)
        case .retry(.restore): setAutomatic()
        case .openHelperSettings: openHelperSettings()
        case .enableHelper: enableHelper()
        case .chooseTemperatureSource:
            // The source picker lives with the curve in Settings.
            clearModeActionFeedback()
            SettingsWindowPresenter.shared.show(controller: self)
        }
    }

    #if DEBUG
    /// Puts the panel into states that otherwise need real fans or a running timer.
    func setControlStateForTesting(
        notice: ControlNotice?,
        feedback: ModeActionFeedback? = nil,
        unsupported: Bool = false
    ) {
        controlNotice = notice
        modeActionFeedback = feedback
        manualControlUnsupported = unsupported
    }
    #endif

    func setPanelVisible(_ visible: Bool) {
        isPanelVisible = visible
        // Whatever the panel now shows needs no banner of its own.
        if visible {
            removeDeliveredHandBackNotification(HandBackNotification.soonIdentifier)
            refreshBannerTopMemoryAppIfNeeded(force: true)
        }
    }

    func setHandBackRemindersEnabled(_ enabled: Bool) {
        handBackRemindersEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: HandBackNotification.remindersEnabledKey)
        if enabled { requestHandBackNotificationPermissionIfNeeded(force: true) }
    }

    /// Asked when a timed manual mode starts, while the user is looking at
    /// FanBar, rather than in the middle of whatever they do next.
    private func requestHandBackNotificationPermissionIfNeeded(force: Bool = false) {
        guard handBackRemindersEnabled, let notificationCenter,
              force || !requestedHandBackNotificationPermission else { return }
        requestedHandBackNotificationPermission = true
        notificationCenter.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Posts a hand-back notice as a notification, only while the panel is closed.
    private func postHandBackNotification(_ notice: ControlNotice, identifier: String) {
        guard !isPanelVisible, handBackRemindersEnabled, let notificationCenter else { return }
        let sessionDuration: AutomaticRestoreDuration
        switch notice {
        case .handBackSoon(_, let duration, _), .handedBack(_, _, let duration, _):
            sessionDuration = duration
        }
        registerNotificationCategories(sessionDuration: sessionDuration)
        let request = UNNotificationRequest(
            identifier: identifier,
            content: ControlNoticeText.notificationContent(for: notice, controller: self),
            trigger: nil
        )
        notificationCenter.add(request) { error in
            if let error {
                NSLog("FanBar hand-back notification failed: %@", error.localizedDescription)
            }
        }
    }

    private func postUnconfirmedNotification(_ issue: UnconfirmedHandBack.Issue) {
        removeDeliveredHandBackNotification(HandBackNotification.endedIdentifier)
        guard !isPanelVisible, handBackRemindersEnabled, let notificationCenter else { return }
        let request = UNNotificationRequest(
            identifier: HandBackNotification.endedIdentifier,
            content: ControlNoticeText.unconfirmedNotification(issue),
            trigger: nil
        )
        notificationCenter.add(request, withCompletionHandler: nil)
    }

    private func removeDeliveredHandBackNotification(_ identifier: String) {
        notificationCenter?.removeDeliveredNotifications(withIdentifiers: [identifier])
        notificationCenter?.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    func handleNotificationResponse(action: String, request: String, topAppPath: String? = nil) {
        if request.hasPrefix(MemoryPressureAlertSettings.notificationIdentifierPrefix) {
            handleMemoryPressureNotificationResponse(action: action, topAppPath: topAppPath)
            return
        }
        guard request.hasPrefix(HandBackNotification.threadIdentifier) else { return }
        switch action {
        case HandBackNotification.keepSameAction:
            guard mode != .automatic else { return }
            setAutomaticRestoreDuration(automaticRestoreDuration)
        case HandBackNotification.keepOnAction:
            guard mode != .automatic else { return }
            setAutomaticRestoreDuration(.never)
        case HandBackNotification.turnOnAgainAction:
            guard case .handedBack(let resumable, _, let duration, _) = controlNotice else { return }
            turnOnAgain(resumable, for: duration)
        default:
            // A click on the notification itself opens the panel, where the notice waits.
            showPanel?()
        }
    }

    /// Enables smart curve control for the currently selected panel preset.
    func setTemperatureCurveEnabled(_ enabled: Bool) {
        if enabled {
            selectCoolingCurvePreset(
                curveCoolingPreset,
                enableControl: true,
                resetsAutomaticRestore: true
            )
        } else {
            setAutomatic()
        }
    }

    /// Updates the active panel preset’s curve in place and persists that slot.
    func setCurveProfile(_ profile: FanCurveProfile) {
        setCurveProfile(profile, for: curveCoolingPreset)
    }

    /// Returns a preset's latest curve without changing which preset is shown.
    func curveProfile(for preset: CoolingPresetID) -> FanCurveProfile {
        if preset == curveCoolingPreset {
            return curveProfile
        }
        return storedCurveProfile(for: preset)
    }

    private func storedCurveProfile(for preset: CoolingPresetID) -> FanCurveProfile {
        switch preset {
        case .builtIn(let builtIn):
            return (curvePresetSlots[builtIn] ?? builtIn.factoryCurve).sanitized()
        case .custom(let id):
            return customPresets.first { $0.id == id }?.curve
                ?? FanCoolingPreset.balanced.factoryCurve.sanitized()
        }
    }

    /// Writes a curve into its slot without touching the active selection.
    private func storeCurveProfile(_ profile: FanCurveProfile, for preset: CoolingPresetID) {
        switch preset {
        case .builtIn(let builtIn):
            curvePresetSlots[builtIn] = profile
        case .custom(let id):
            guard let index = customPresets.firstIndex(where: { $0.id == id }) else { return }
            customPresets[index].curve = profile
            CustomCoolingPresetStore.save(customPresets)
        }
    }

    /// Replaces one stored preset without unexpectedly switching the editor.
    /// This is used by Undo when the user has moved to another preset meanwhile.
    func setCurveProfile(_ profile: FanCurveProfile, for preset: CoolingPresetID) {
        guard presetExists(preset) else { return }
        let sanitized = profile.sanitized()
        storeCurveProfile(sanitized, for: preset)
        if preset == curveCoolingPreset {
            curveProfile = sanitized
        }
        FanCurvePreferences.save(slots: curvePresetSlots, selection: curveCoolingPreset)
        if preset == curveCoolingPreset {
            scheduleCurveHardwareApply()
        }
    }

    /// Applies a curve replacement and registers its inverse so the standard
    /// macOS Undo/Redo commands remain available after an automatic save.
    func replaceCurveProfile(
        _ profile: FanCurveProfile,
        for preset: CoolingPresetID,
        registeringUndoWith undoManager: UndoManager?,
        actionName: String
    ) {
        guard presetExists(preset) else { return }
        let previous = curveProfile(for: preset)
        let replacement = profile.sanitized()
        guard previous != replacement else { return }

        setCurveProfile(replacement, for: preset)
        guard let undoManager else { return }
        // NSUndoManager runs this @Sendable handler on the registering thread
        // (main for UI). Assume the main actor so Swift 6 accepts the hop.
        undoManager.registerUndo(withTarget: self) { target in
            MainActor.assumeIsolated {
                target.replaceCurveProfile(
                    previous,
                    for: preset,
                    registeringUndoWith: undoManager,
                    actionName: actionName
                )
            }
        }
        undoManager.setActionName(actionName)
    }

    /// Switch which panel preset’s curve is being edited (settings). Optionally start control.
    func selectCoolingCurvePreset(
        _ preset: CoolingPresetID,
        enableControl: Bool = false,
        resetsAutomaticRestore: Bool = false
    ) {
        if enableControl {
            startupPresetCoordinator.cancel()
        }
        guard presetExists(preset) else { return }
        let targetProfile = curveProfile(for: preset)
        if enableControl || mode == .temperatureCurve {
            enableTemperatureCurve(
                preset: preset,
                profile: targetProfile,
                resetsAutomaticRestore: resetsAutomaticRestore,
                startsSession: enableControl || preset != curveCoolingPreset
            )
        } else {
            completeCurveActivation(
                preset: preset,
                profile: targetProfile,
                succeeded: true
            )
        }
    }

    /// Commits a prepared curve selection only after its hardware activation
    /// succeeds. Kept internal so the transaction boundary remains testable.
    func completeCurveActivation(
        preset: CoolingPresetID,
        profile: FanCurveProfile,
        succeeded: Bool
    ) {
        guard succeeded, preset != curveCoolingPreset, presetExists(preset) else { return }
        storeCurveProfile(curveProfile.sanitized(), for: curveCoolingPreset)
        let sanitized = profile.sanitized()
        curveCoolingPreset = preset
        curveProfile = sanitized
        storeCurveProfile(sanitized, for: preset)
        FanCurvePreferences.save(slots: curvePresetSlots, selection: preset)
    }

    /// Restores the factory curve for the active panel preset only. Custom
    /// presets have no factory curve, so this does nothing for them.
    func resetActiveCurvePresetToFactory(
        undoManager: UndoManager? = nil,
        actionName: String = ""
    ) {
        guard let builtIn = curveCoolingPreset.builtInPreset else { return }
        replaceCurveProfile(
            curveProfile.resettingCurveToFactory(for: builtIn),
            for: curveCoolingPreset,
            registeringUndoWith: undoManager,
            actionName: actionName
        )
    }

    // MARK: - Preset catalog

    /// Built-ins first, then custom presets in creation order.
    var allPresets: [CoolingPresetSummary] {
        FanCoolingPreset.allCases.map {
            CoolingPresetSummary(id: .builtIn($0), title: $0.title, systemImage: $0.systemImage)
        } + customPresets.map {
            CoolingPresetSummary(id: .custom($0.id), title: $0.name, systemImage: $0.symbol.systemImage)
        }
    }

    func presetSummary(for preset: CoolingPresetID) -> CoolingPresetSummary {
        allPresets.first { $0.id == preset } ?? CoolingPresetSummary(
            id: .fallback,
            title: FanCoolingPreset.balanced.title,
            systemImage: FanCoolingPreset.balanced.systemImage
        )
    }

    func presetTitle(for preset: CoolingPresetID) -> String {
        presetSummary(for: preset).title
    }

    var canAddCustomPreset: Bool {
        customPresets.count < CustomPresetRules.maximumCount
    }

    private func presetExists(_ preset: CoolingPresetID) -> Bool {
        switch preset {
        case .builtIn: true
        case .custom(let id): customPresets.contains { $0.id == id }
        }
    }

    /// Names every other preset shows, for duplicate checks.
    func takenPresetNames(excluding preset: CoolingPresetID? = nil) -> [String] {
        allPresets.filter { $0.id != preset }.map(\.title)
    }

    func presetNameProblem(_ name: String, excluding preset: CoolingPresetID? = nil) -> CustomPresetRules.NameProblem? {
        CustomPresetRules.problem(with: name, takenNames: takenPresetNames(excluding: preset))
    }

    /// Creates a custom preset from another preset's curve and selects it for
    /// editing. Selecting never starts control on its own (same as a tile
    /// click), unless curve control is already running.
    @discardableResult
    func createCustomPreset(
        name: String,
        symbol: CustomPresetSymbol,
        copying source: CoolingPresetID
    ) -> CoolingPresetID? {
        guard canAddCustomPreset, presetNameProblem(name) == nil else { return nil }
        let preset = CustomCoolingPreset(
            name: CustomPresetRules.normalized(name),
            symbol: symbol,
            curve: curveProfile(for: source)
        )
        customPresets.append(preset)
        CustomCoolingPresetStore.save(customPresets)
        let id = CoolingPresetID.custom(preset.id)
        selectCoolingCurvePreset(id)
        return id
    }

    /// "Duplicate" / "Duplicate as Custom Preset": no dialog, a free copy name.
    @discardableResult
    func duplicatePreset(_ source: CoolingPresetID) -> CoolingPresetID? {
        guard presetExists(source) else { return nil }
        let summary = presetSummary(for: source)
        let symbol: CustomPresetSymbol
        if case .custom(let id) = source, let custom = customPresets.first(where: { $0.id == id }) {
            symbol = custom.symbol
        } else {
            symbol = .defaultSymbol
        }
        return createCustomPreset(
            name: CustomPresetRules.copyName(of: summary.title, takenNames: takenPresetNames()),
            symbol: symbol,
            copying: source
        )
    }

    /// Returns the problem when the name is rejected; the old name is kept.
    @discardableResult
    func renameCustomPreset(_ preset: CoolingPresetID, to name: String) -> CustomPresetRules.NameProblem? {
        guard case .custom(let id) = preset,
              let index = customPresets.firstIndex(where: { $0.id == id }) else { return nil }
        if let problem = presetNameProblem(name, excluding: preset) { return problem }
        customPresets[index].name = CustomPresetRules.normalized(name)
        CustomCoolingPresetStore.save(customPresets)
        if preset == curveCoolingPreset, mode == .temperatureCurve { updateCurveMessage() }
        return nil
    }

    func setCustomPresetSymbol(_ preset: CoolingPresetID, symbol: CustomPresetSymbol) {
        guard case .custom(let id) = preset,
              let index = customPresets.firstIndex(where: { $0.id == id }) else { return }
        customPresets[index].symbol = symbol
        CustomCoolingPresetStore.save(customPresets)
    }

    /// Deletes a custom preset. While it is running, control moves to Balanced
    /// and stays on curve control so the fans do not jump; while it is only
    /// selected, the preset before it is selected instead.
    func deleteCustomPreset(_ preset: CoolingPresetID) {
        // An activation can still commit this preset's output after the helper replies.
        guard !isBusy, case .custom(let id) = preset,
              let index = customPresets.firstIndex(where: { $0.id == id }) else { return }
        CoolingPresetPreferences.removing(preset)
        StartupPresetPreferences.removing(preset, defaults: startupPresetDefaults)
        if startupCoolingPreset == preset {
            startupCoolingPreset = nil
        }
        startupPresetCoordinator.cancelIfPending(matching: preset)
        if preset == curveCoolingPreset {
            let replacement: CoolingPresetID
            if mode == .temperatureCurve {
                replacement = .fallback
            } else {
                let ids = allPresets.map(\.id)
                let position = ids.firstIndex(of: preset) ?? 0
                replacement = ids[max(position - 1, 0)]
            }
            curveCoolingPreset = replacement
            curveProfile = storedCurveProfile(for: replacement)
        }
        customPresets.remove(at: index)
        CustomCoolingPresetStore.save(customPresets)
        FanCurvePreferences.save(slots: curvePresetSlots, selection: curveCoolingPreset)
        if mode == .temperatureCurve {
            updateCurveMessage()
            scheduleCurveHardwareApply()
        }
    }

    func setCurveHysteresisCelsius(_ value: Double) {
        var next = curveProfile
        next.hysteresisCelsius = value
        setCurveProfile(next)
    }

    func setCurveMaxFractionStep(_ value: Float) {
        var next = curveProfile
        next.maxFractionStepPerUpdate = value
        setCurveProfile(next)
    }

    private func scheduleCurveHardwareApply() {
        guard mode == .temperatureCurve, !isBusy, !isPausedForSleep else { return }
        if curveUpdateTask != nil {
            pendingCurveHardwareApply = true
            return
        }
        if let reading = latestThermalReading() {
            updateTemperatureCurve(using: reading, force: true)
        }
    }

    func setCurveSensor(_ sensor: FanCurveSensor) {
        var next = curveProfile
        next.sensor = sensor
        setCurveProfile(next)
    }

    func updateCurvePoint(id: UUID, celsius: Double? = nil, fraction: Float? = nil) {
        var next = curveProfile
        guard let index = next.points.firstIndex(where: { $0.id == id }) else { return }
        if let celsius { next.points[index].celsius = celsius }
        if let fraction { next.points[index].fraction = fraction }
        setCurveProfile(next)
    }

    /// Inserts a control point after `id` and returns the new point's id.
    @discardableResult
    func insertCurvePoint(after id: UUID) -> UUID? {
        guard let next = curveProfile.insertingPoint(after: id) else { return nil }
        let existing = Set(curveProfile.points.map(\.id))
        setCurveProfile(next)
        return next.points.first { !existing.contains($0.id) }?.id
    }

    func removeCurvePoint(id: UUID) {
        var next = curveProfile
        guard next.points.count > FanCurveProfile.minimumPointCount else { return }
        next.points.removeAll { $0.id == id }
        setCurveProfile(next)
    }

    func setHighTemperatureThreshold(_ celsius: Double) {
        let threshold = ThermalAlertSettings.clampedThreshold(celsius)
        guard threshold != highTemperatureThresholdCelsius else { return }
        highTemperatureThresholdCelsius = threshold
        UserDefaults.standard.set(threshold, forKey: ThermalAlertSettings.thresholdKey)
        // Keep the monitor's episode state: the slider calls this for every
        // degree while dragging, and resetting would re-alert at each step.
        // Re-checking drops sensors now below the threshold and alerts once
        // for sensors that newly exceed it.
        thermalAlertMonitor.thresholdCelsius = threshold
        if let latest = latestThermalReading() {
            evaluateThermalAlerts(using: latest)
        }
    }

    /// Choosing a system sound plays it, as the system Sound settings do.
    func setHighTemperatureAlertSound(_ sound: ThermalAlertSound) {
        highTemperatureAlertSound = sound
        if let storedValue = sound.storedValue {
            UserDefaults.standard.set(storedValue, forKey: ThermalAlertSettings.soundKey)
        } else {
            UserDefaults.standard.removeObject(forKey: ThermalAlertSettings.soundKey)
        }
        previewHighTemperatureAlertSound()
    }

    func previewHighTemperatureAlertSound() {
        if let name = highTemperatureAlertSound.systemSoundName {
            ThermalAlertSoundPlayer.play(name)
        }
    }

    func setUsage(_ latest: SystemUsage) {
        usage = latest
    }

    func setNotificationPermissionDeniedMessage() {
        messageText = LocalizedControlText {
            fanBarText(
                "未获得通知权限，请在系统设置中允许 FanBar 发送通知",
                "Notification permission was not granted. Allow FanBar notifications in System Settings."
            )
        }
    }

    func setHighTemperatureNotificationsEnabled(_ enabled: Bool) {
        highTemperatureNotificationRequestID += 1
        let requestID = highTemperatureNotificationRequestID

        guard enabled else {
            highTemperatureNotificationsEnabled = false
            isRequestingHighTemperatureNotificationPermission = false
            thermalAlertMonitor.reset()
            UserDefaults.standard.set(
                false,
                forKey: ThermalAlertSettings.notificationsEnabledKey
            )
            return
        }

        isRequestingHighTemperatureNotificationPermission = true
        guard let notificationCenter else {
            isRequestingHighTemperatureNotificationPermission = false
            highTemperatureNotificationsEnabled = false
            return
        }
        notificationCenter.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            Task { @MainActor [weak self] in
                guard let self, requestID == self.highTemperatureNotificationRequestID else { return }
                self.isRequestingHighTemperatureNotificationPermission = false

                guard granted else {
                    self.highTemperatureNotificationsEnabled = false
                    UserDefaults.standard.set(
                        false,
                        forKey: ThermalAlertSettings.notificationsEnabledKey
                    )
                    self.setNotificationPermissionDeniedMessage()
                    return
                }

                self.highTemperatureNotificationsEnabled = true
                self.thermalAlertMonitor.reset()
                // The first alert after switching on should be heard.
                self.thermalAlertSoundGate.reset()
                UserDefaults.standard.set(
                    true,
                    forKey: ThermalAlertSettings.notificationsEnabledKey
                )
                if let latest = self.latestThermalReading() {
                    self.evaluateThermalAlerts(using: latest)
                }
            }
        }
    }

    private func enableTemperatureCurve(
        preset: CoolingPresetID,
        profile: FanCurveProfile,
        resetsAutomaticRestore: Bool,
        startsSession: Bool
    ) {
        guard !isShuttingDown, helperState == .enabled, !isBusy else {
            rejectSwitchBeforeRequest()
            return
        }
        guard let reading = latestThermalReading(),
              let temperature = controlTemperature(from: reading, profile: profile) else {
            failMissingTemperature(for: preset, profile: profile)
            return
        }

        // Initial activation intentionally skips hysteresis and rate limiting.
        let fraction = profile.fraction(at: temperature)
        isBusy = true
        if resetsAutomaticRestore { switchFeedback = .began }
        let progress = LocalizedControlText { [weak self = self] in
            guard let self else { return "" }
            return fanBarFormat("正在切换到%@温控…", "Switching to %@ curve…", self.presetTitle(for: preset))
        }
        messageText = progress
        beginModeAction(progress)
        Task {
            do {
                await finishPendingCurveUpdate()
                guard !isShuttingDown else { return }
                try await helperClient.setCoolingFraction(fraction)
                curveControlFailure = nil
                curveControlEvidence = .requestSucceeded
                completeCurveActivation(
                    preset: preset,
                    profile: profile,
                    succeeded: true
                )
                mode = .temperatureCurve
                curveTemperatureCelsius = temperature
                curveOutputFraction = fraction
                forcedCurveWrite = nil
                completeControlSwitch(resetsAutomaticRestore: resetsAutomaticRestore, startsSession: startsSession)
                updateCurveMessage()
                if let readings = try? await helperClient.fans() {
                    fans = readings
                }
                clearModeActionFeedback()
                if resetsAutomaticRestore { switchFeedback = .ended(successfully: true) }
            } catch {
                curveControlFailure = CompatibilityControlFailure(error: error)
                curveControlEvidence = .requestFailed
                clearTemperatureCurveState()
                failCurveActivation(error: error, preset: preset)
                if resetsAutomaticRestore { switchFeedback = .ended(successfully: false) }
            }
            isBusy = false
            resumePendingReapplyIfNeeded()
        }
    }

    private func updateTemperatureCurve(using reading: ThermalReading, force: Bool = false) {
        if force, mode == .temperatureCurve, forcedCurveWrite == nil {
            forcedCurveWrite = .edit
        }
        guard mode == .temperatureCurve,
              !isShuttingDown, !isBusy,
              !isPausedForSleep,
              curveUpdateTask == nil else { return }
        guard let temperature = controlTemperature(from: reading) else {
            recordMissingCurveTemperature()
            return
        }
        curveMissingTemperatureSamples = 0

        let shouldForce = forcedCurveWrite != nil
        let fraction = targetCurveFraction(for: temperature, force: shouldForce)
        curveTemperatureCelsius = temperature
        guard FanCurveControlTarget.shouldApply(
            targetFraction: fraction,
            previousFraction: curveOutputFraction,
            profile: curveProfile,
            force: shouldForce
        ) else {
            updateCurveMessage()
            return
        }

        // Consume once, even on refusal. A failure cannot silence the monitor
        // or clear a newer re-establishment request received during the write.
        let reestablishing = forcedCurveWrite == .reestablish
        forcedCurveWrite = nil
        startCurveHardwareWrite(fraction, reestablishing: reestablishing)
    }

    private func recordMissingCurveTemperature() {
        curveMissingTemperatureSamples += 1
        // Idle GPUs briefly drop out of the sensor list; only give up
        // after ~30 s with no usable chip temperature at all.
        guard curveMissingTemperatureSamples >= 15 else { return }
        messageText = LocalizedControlText {
            fanBarText("温度传感器不可用，正在恢复系统控制…", "Temperature sensor unavailable; restoring system control…")
        }
        restoreAutomatic(trigger: .missingTemperature(curveProfile.sensor))
    }

    private func finishHardwareWrite() {
        curveUpdateTask = nil
        if pendingCurveHardwareApply {
            pendingCurveHardwareApply = false
            scheduleCurveHardwareApply()
        }
        resumePendingReapplyIfNeeded()
    }

    // A switch can start before the queued task runs or while the helper is replying.
    // In either case the old step must not write, change session state or arm a retry.
    private func curveStepIsCurrent() -> Bool {
        !Task.isCancelled && mode == .temperatureCurve && prepareControlRefresh()
    }

    private func startCurveHardwareWrite(_ fraction: Float, reestablishing: Bool) {
        curveUpdateTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.finishHardwareWrite() }
            guard self.curveStepIsCurrent() else { return }
            // Only a scheduled reapply may reconnect. A normal step belongs to the live session.
            if reestablishing {
                self.refreshHelperRegistration()
                guard self.helperState == .enabled else {
                    self.restoreAutomatic(trigger: .controlLost)
                    return
                }
            }
            let serviceWasLost = self.helperClient.isConnectionLost
            do {
                try await self.helperClient.setCoolingFraction(fraction, allowReconnect: reestablishing)
                guard self.curveStepIsCurrent() else { return }
                self.failedReapplies = 0
                self.controlMonitor.clearLossEvidence()
                self.curveLockoutBreaker.reset()
                self.curveOutputFraction = fraction
                self.updateCurveMessage()
            } catch {
                // A transient failure (sleep, helper restart) is not compatibility evidence.
                guard self.curveStepIsCurrent() else { return }
                if reestablishing, self.handleFailedRepeat(error, serviceWasLost: serviceWasLost) { return }
                // A failed write leaves the fans with macOS (the helper rolls back), so
                // the old output is no base for the next step's rate limit.
                self.curveOutputFraction = nil
                if self.curveLockoutBreaker.recordFailure(error) {
                    self.stopControlForSMCLockout()
                    return
                }
                self.messageText = LocalizedControlText {
                    fanBarFormat("智能温控更新失败：%@", "Smart cooling update failed: %@", error.localizedDescription)
                }
            }
        }
    }

    /// Applies persistent falling-edge hysteresis, then rate-limits the step.
    /// `force` skips both for profile edits and wake re-application.
    private func targetCurveFraction(for temperature: Double, force: Bool) -> Float {
        FanCurveControlTarget.fraction(
            profile: curveProfile,
            temperature: temperature,
            previousFraction: curveOutputFraction,
            force: force
        )
    }

    private func controlTemperature(
        from reading: ThermalReading,
        profile: FanCurveProfile? = nil
    ) -> Double? {
        (profile ?? curveProfile).sensor.temperature(in: reading)
    }

    private func evaluateThermalAlerts(using reading: ThermalReading) {
        guard highTemperatureNotificationsEnabled,
              !isRequestingHighTemperatureNotificationPermission else {
            thermalAlertMonitor.reset()
            return
        }

        let alerts = thermalAlertMonitor.alerts(for: reading)
        guard !alerts.isEmpty else { return }

        let content = UNMutableNotificationContent()
        content.title = fanBarText("FanBar 高温预警", "FanBar High Temperature Warning")
        content.body = ThermalAlertFormatting.notificationBody(
            alerts: alerts,
            thresholdCelsius: highTemperatureThresholdCelsius
        )
        let sound = highTemperatureAlertSound
        if sound != .silent, thermalAlertSoundGate.allowsSound(at: Date()) {
            content.sound = sound.deliver(playing: ThermalAlertSoundPlayer.play)
        }

        let request = UNNotificationRequest(
            identifier: "\(ThermalAlertSettings.notificationIdentifierPrefix).\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        notificationCenter?.add(request) { error in
            if let error {
                NSLog("FanBar high-temperature notification failed: %@", error.localizedDescription)
            }
        }
    }

    private func latestThermalReading() -> ThermalReading? {
        // Chart history omits empty samples and may even predate this launch.
        compatibilityObservation?.thermal
    }

    private func updateCurveMessage() {
        guard let temperature = curveTemperatureCelsius,
              let fraction = curveOutputFraction else { return }
        messageText = LocalizedControlText { [weak self = self] in
            guard let self else { return "" }
            return FanCurveDisplayFormatting.curveStatusMessage(
                presetTitle: self.presetTitle(for: curveCoolingPreset),
                temperatureCelsius: temperature,
                fraction: fraction
            )
        }
    }

    /// Every write that changes the mode waits here first, so it never overlaps
    /// a curve step, a lockout retry or a hand-back that is still with the helper.
    private func finishPendingCurveUpdate() async {
        let pending = curveUpdateTask
        pending?.cancel()
        await pending?.value
        curveUpdateTask = nil
        await smcLockoutRetrier.finishInFlightWrite()
        await handBackTask?.value
    }

    private func clearTemperatureCurveState() {
        curveTemperatureCelsius = nil
        curveOutputFraction = nil
        curveMissingTemperatureSamples = 0
        forcedCurveWrite = nil
        curveLockoutBreaker.reset()
    }

    /// The SMC keeps refusing fan-mode writes. Stop steering and ask the helper
    /// to hand back (clearing the unlock key works even when the mode key
    /// refuses), then try the same mode again in the background: the refusal
    /// often clears by itself minutes after wake.
    private func stopControlForSMCLockout() {
        let resumable = currentResumableMode
        let sessionDuration = automaticRestoreDuration
        mode = .automatic
        clearTemperatureCurveState()
        clearAutomaticRestore()
        messageText = LocalizedControlText {
            fanBarText("SMC 暂时拒绝风扇写入，FanBar 会自动重试", "The SMC is refusing fan writes for now; FanBar will keep retrying")
        }
        announceHandBack(of: resumable, trigger: .smcRejectingWrites, duration: sessionDuration)
        handBackInBackground()
        guard let resumable else { return }
        smcLockoutRetrier.start(resumable, duration: sessionDuration)
    }

    var canAttemptSMCLockoutRecovery: Bool {
        !isShuttingDown && mode == .automatic
            && helperState == .enabled
            && !isBusy
            && curveUpdateTask == nil
            && !isPausedForSleep
    }

    private func makeSMCLockoutRetrier() -> SMCLockoutRetrier {
        let retrier = SMCLockoutRetrier()
        retrier.isReady = { [weak self] in
            self?.canAttemptSMCLockoutRecovery ?? false
        }
        retrier.resolveWrite = { [weak self] in self?.smcLockoutRecoveryWrite(for: $0) }
        retrier.perform = { [weak self, helperClient] write in
            // Never let the retry overtake the hand-back it follows.
            await self?.handBackTask?.value
            guard self?.isShuttingDown == false else { throw CancellationError() }
            switch write {
            case .fixedRPM(let rpm): try await helperClient.setAllFans(rpm: rpm)
            case .coolingFraction(let fraction): try await helperClient.setCoolingFraction(fraction)
            }
        }
        retrier.onRecovered = { [weak self] in self?.resumeAfterSMCLockout($0) }
        retrier.onGaveUp = { [weak self] reason in
            self?.messageText = reason.message
        }
        return retrier
    }

    private func resumeAfterSMCLockout(_ recovery: SMCLockoutRecovery) {
        guard mode == .automatic else { return }
        turnOnAgain(recovery.mode, for: recovery.duration)
        guard !isBusy else { return }
        // The switch did not start, so nothing else will move the fans off the retry's write.
        handBackInBackground()
    }

    private func handBackInBackground() {
        let previous = handBackTask
        handBackTask = Task { [helperClient] in
            await previous?.value
            try? await helperClient.restoreAutomatic()
        }
    }

    private func smcLockoutRecoveryWrite(for resumable: ResumableMode) -> SMCLockoutRecovery.Write? {
        var profile: FanCurveProfile?
        if case .preset(let preset) = resumable, presetExists(preset) {
            profile = curveProfile(for: preset)
        }
        return SMCLockoutRecovery.write(for: resumable, profile: profile, reading: latestThermalReading())
    }

    /// Changes the default from Settings and applies it to any in-progress
    /// manual session.
    func setDefaultAutomaticRestoreDuration(_ duration: AutomaticRestoreDuration) {
        defaultAutomaticRestoreDuration = duration
        UserDefaults.standard.set(duration.rawValue, forKey: automaticRestorePreferenceKey)
        // "Never" must mean never, including the session already running.
        setAutomaticRestoreDuration(duration)
    }

    /// Adjusts only the current manual session from the panel.
    func setAutomaticRestoreDuration(_ duration: AutomaticRestoreDuration) {
        automaticRestoreDuration = duration
        if mode != .automatic {
            scheduleAutomaticRestore()
        }
    }

    /// Why control is returning to macOS; only the user's own choice goes unannounced.
    enum RestoreTrigger: Equatable {
        case user
        case timer
        case missingTemperature(FanCurveSensor)
        case smcRejectingWrites
        case serviceStopped
        case controlLost

        var handBackReason: HandBackReason? {
            switch self {
            case .user: nil
            case .timer: .timer
            case .missingTemperature(let sensor): .missingTemperature(sensor)
            case .smcRejectingWrites: .smcRejectingWrites
            case .serviceStopped: .serviceStopped
            case .controlLost: .controlLost
            }
        }
    }

    /// The manual mode running now, in a form "Turn on again" can repeat.
    private var currentResumableMode: ResumableMode? {
        switch mode {
        case .automatic: nil
        case .temperatureCurve: .preset(curveCoolingPreset)
        case .fixed(let rpm): .fixed(rpm)
        }
    }

    private func reportRestoreFailure(_ error: Error) {
        let failure = LocalizedControlText {
            fanBarFormat("恢复失败：%@", "Restore failed: %@", error.localizedDescription)
        }
        messageText = failure
        if compatibilityControlMessage != nil { compatibilityControlText = failure }
        let isConnection = handBackIssue(for: error) == .serviceUnavailable
        let feedbackSessionID = unconfirmedHandBack == nil ? nil : unconfirmedHandBackSessionID
        modeActionFeedback = ModeActionFeedback(
            kind: .failure,
            localizedMessage: failure,
            title: isConnection
                ? Self.unreachableServiceTitle
                : LocalizedControlText { fanBarText("没能交回 macOS", "Couldn't hand back to macOS") },
            safety: safetyLine(),
            isRisk: true,
            recovery: isConnection ? .openHelperSettings : .retry(.restore),
            detail: error.localizedDescription,
            unconfirmedHandBackSessionID: feedbackSessionID
        )
    }

    /// The caller can release through a live connection even when the
    /// registration status no longer permits opening a new one.
    private func shouldRequestRestore(_ trigger: RestoreTrigger) -> Bool {
        guard helperState != .enabled else { return true }
        if mode == .automatic, isFanOwnerKnown {
            clearTemperatureCurveState()
            clearAutomaticRestore()
            completeAutomaticRestoreSwitch(trigger: trigger)
            messageText = LocalizedControlText { [state = helperState] in state.title }
            controlNotice = nil
            return false
        }
        guard !helperClient.isConnectionLost else {
            endUnconfirmedSession(trigger: trigger == .user ? .user : .serviceStopped)
            completeAutomaticRestoreSwitch(trigger: trigger)
            return false
        }
        return true
    }

    private func completeHandBack(
        trigger: RestoreTrigger,
        resumable: ResumableMode?,
        sessionDuration: AutomaticRestoreDuration,
        releaseOnly: Bool
    ) async {
        mode = .automatic
        if !isFanOwnerKnown { removeDeliveredHandBackNotification(HandBackNotification.endedIdentifier) }
        unconfirmedHandBack = nil
        needsPendingReapply = false
        reapplyTask?.cancel()
        reapplyTask = nil
        failedReapplies = 0
        clearTemperatureCurveState()
        clearAutomaticRestore()
        completeAutomaticRestoreSwitch(trigger: trigger)
        messageText = LocalizedControlText {
            trigger == .timer
                ? fanBarText("定时结束，已恢复 macOS 自动控制", "Timer ended; macOS automatic control restored")
                : fanBarText("已恢复 macOS 自动控制", "macOS automatic control restored")
        }
        refreshHelperRegistration()
        if !releaseOnly, !compatibilityControlNeedsRestore, helperState == .enabled, let readings = try? await helperClient.fans() {
            fans = readings
        }
        clearCompatibilityRestoreWarning()
        clearModeActionFeedback()
        announceHandBack(of: resumable, trigger: trigger, duration: sessionDuration)
        switchFeedback = .ended(successfully: true)
    }

    private func verifyCompatibilityReleaseIfNeeded() async throws {
        guard compatibilityControlNeedsRestore else { return }
        let readings = try await helperClient.fans(allowReconnect: false)
        guard CompatibilityControlSession.confirmsAutomatic(readings, expectedCount: knownFanCount) else {
            throw HelperClientError(message: UnconfirmedHandBack.Issue.unconfirmed.title.text)
        }
        fans = readings
    }

    private func clearCompatibilityRestoreWarning() {
        compatibilityControlNeedsRestore = false
        if compatibilityControlMessage != nil {
            compatibilityControlText = LocalizedControlText { fanBarText("已恢复 macOS 自动控制", "macOS automatic control restored") }
        }
    }

    private func restoreAutomatic(trigger: RestoreTrigger) {
        let triggeredByTimer = trigger == .timer
        guard !isShuttingDown else { return }
        guard !isBusy else {
            if triggeredByTimer {
                scheduleAutomaticRestoreRetry(after: 1)
            }
            return
        }
        // The periodic status cache can outlive approval. Keep the more
        // restrictive route if registration changes while work is queued.
        refreshHelperRegistration()
        guard shouldRequestRestore(trigger) else { return }
        let releaseOnly = helperState != .enabled
        // Captured before the session is cleared, so the notice can offer the same mode back.
        let resumable = currentResumableMode
        let sessionDuration = automaticRestoreDuration
        if trigger != .user {
            controlNotice = nil
            unconfirmedHandBack = UnconfirmedHandBack(lastAttempt: systemPowerRuntime.now(), issue: .unconfirmed)
        }
        // Automatic was explicitly requested: cancel any queued reapply of the old manual mode
        // so a failed restore (e.g. SMC refusal after wake) never replays the prior speed.
        needsPendingReapply = false
        reapplyTask?.cancel()
        reapplyTask = nil
        isBusy = true
        switchFeedback = .began
        let progress = LocalizedControlText { fanBarText("正在恢复系统控制…", "Restoring system control…") }
        messageText = progress
        beginModeAction(progress)
        Task {
            await finishPendingCurveUpdate()
            guard !isShuttingDown else { return }
            refreshHelperRegistration()
            let existingConnectionOnly = releaseOnly || helperState != .enabled
            do {
                if existingConnectionOnly {
                    try await helperClient.restoreAutomaticIfConnected()
                } else {
                    try await helperClient.restoreAutomatic()
                }
                try await verifyCompatibilityReleaseIfNeeded()
                await completeHandBack(
                    trigger: trigger, resumable: resumable, sessionDuration: sessionDuration, releaseOnly: existingConnectionOnly
                )
            } catch {
                endSessionAfterFailedRestore(error, trigger: trigger)
                reportRestoreFailure(error)
                switchFeedback = .ended(successfully: false)
            }
            isBusy = false
            resumePendingReapplyIfNeeded()
        }
    }

    /// Records a hand-back the user did not ask for, and tells them about it:
    /// in the panel when it is open, otherwise as a notification.
    private func announceHandBack(
        of resumable: ResumableMode?,
        trigger: RestoreTrigger,
        duration: AutomaticRestoreDuration
    ) {
        removeDeliveredHandBackNotification(HandBackNotification.soonIdentifier)
        guard let resumable, let reason = trigger.handBackReason else {
            controlNotice = nil
            return
        }
        let notice = ControlNotice.handedBack(mode: resumable, reason: reason, duration: duration, at: Date())
        controlNotice = notice
        postHandBackNotification(notice, identifier: HandBackNotification.endedIdentifier)
    }

    private func scheduleAutomaticRestore(interval overrideInterval: TimeInterval? = nil) {
        automaticRestoreTask?.cancel()
        cancelHandBackWarning()
        sleepCoordinator.clearSavedRestoreRemaining()
        guard mode != .automatic, automaticRestoreDuration != .never else {
            automaticRestoreDeadline = nil
            automaticRestoreTask = nil
            return
        }

        requestHandBackNotificationPermissionIfNeeded()
        let interval = overrideInterval
            ?? automaticRestoreTestInterval
            ?? TimeInterval(automaticRestoreDuration.rawValue)
        let deadline = systemPowerRuntime.now().addingTimeInterval(interval)
        automaticRestoreDeadline = deadline
        automaticRestoreTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.restoreAutomaticAfterTimer()
        }
        if let warningDelay = HandBackWarning.delay(untilDeadline: interval) {
            automaticRestoreWarningTask = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(nanoseconds: UInt64(warningDelay * 1_000_000_000))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                self?.warnBeforeHandBack(deadline: deadline)
            }
        }
    }

    /// The last minute: offer to extend before the fans go back to macOS.
    private func warnBeforeHandBack(deadline: Date) {
        guard mode != .automatic, automaticRestoreDeadline == deadline,
              let resumable = currentResumableMode else { return }
        let notice = ControlNotice.handBackSoon(mode: resumable, duration: automaticRestoreDuration, deadline: deadline)
        controlNotice = notice
        postHandBackNotification(notice, identifier: HandBackNotification.soonIdentifier)
    }

    /// Ends a pending warning: the session was extended, changed or is over.
    private func cancelHandBackWarning() {
        automaticRestoreWarningTask?.cancel()
        automaticRestoreWarningTask = nil
        if case .handBackSoon = controlNotice { controlNotice = nil }
        removeDeliveredHandBackNotification(HandBackNotification.soonIdentifier)
    }

    private func restoreAutomaticAfterTimer() {
        guard mode != .automatic else {
            clearAutomaticRestore()
            return
        }
        restoreAutomatic(trigger: .timer)
    }

    private func scheduleAutomaticRestoreRetry(after interval: TimeInterval) {
        automaticRestoreTask?.cancel()
        automaticRestoreTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.restoreAutomaticAfterTimer()
        }
    }

    private func clearAutomaticRestore() {
        automaticRestoreTask?.cancel()
        cancelHandBackWarning()
        sleepCoordinator.clearSavedRestoreRemaining()
        automaticRestoreTask = nil
        automaticRestoreDeadline = nil
        // Back in Automatic: the next manual session starts from the default.
        automaticRestoreDuration = defaultAutomaticRestoreDuration
    }

    static let unreachableServiceTitle = LocalizedControlText {
        fanBarText("连不上控制服务", "Can't reach the control service")
    }

    /// The failure banner's second line: who is driving the fans after the request failed.
    /// Nil while that is unknown.
    private func safetyLine() -> LocalizedControlText? {
        switch mode {
        case .automatic where !isFanOwnerKnown:
            return nil
        case .automatic:
            return LocalizedControlText { fanBarText("风扇仍由 macOS 控制", "macOS is still controlling the fans") }
        case .fixed(let rpm):
            return LocalizedControlText {
                fanBarFormat("风扇仍保持 %@ RPM", "Fans are still held at %@ RPM", FanBarNumberFormatter.grouped(rpm))
            }
        case .temperatureCurve:
            let preset = curveCoolingPreset
            return LocalizedControlText { [weak self = self] in
                guard let self else { return "" }
                return fanBarFormat("风扇仍按%@运行", "Fans still follow %@", self.presetTitle(for: preset))
            }
        }
    }

    /// The helper refused to start a preset's curve.
    private func failCurveActivation(error: Error, preset: CoolingPresetID) {
        let failure = LocalizedControlText { [weak self = self] in
            guard let self else { return "" }
            return fanBarFormat(
                "%@温控开启失败：%@",
                "Unable to enable %@ curve: %@",
                self.presetTitle(for: preset),
                error.localizedDescription
            )
        }
        messageText = failure
        failSwitch(
            error: error,
            message: failure,
            title: LocalizedControlText { [weak self = self] in
                guard let self else { return "" }
                return fanBarFormat(
                    "风扇没有响应，%@未开启",
                    "The fans didn't respond; %@ didn't start",
                    self.presetTitle(for: preset)
                )
            },
            retry: .preset(preset)
        )
    }

    /// A curve that cannot start because its temperature source reads nothing.
    private func failMissingTemperature(for preset: CoolingPresetID, profile: FanCurveProfile) {
        let failure = LocalizedControlText {
            fanBarFormat("未读取到可用于%@温控的温度来源", "No temperature is available for %@ curve control", profile.sensor.title)
        }
        messageText = failure
        let sensor = profile.sensor
        modeActionFeedback = ModeActionFeedback(
            kind: .failure,
            localizedMessage: failure,
            title: LocalizedControlText { [weak self = self] in
                guard let self else { return "" }
                return fanBarFormat(
                    "读不到 %@ 温度，无法开启%@",
                    "Can't read the %@ temperature, so %@ can't start",
                    sensor.shortName,
                    self.presetTitle(for: preset)
                )
            },
            safety: safetyLine(),
            recovery: .chooseTemperatureSource
        )
    }

    /// A switch the controller refused before asking the helper.
    private func rejectSwitchBeforeRequest() {
        let failure = LocalizedControlText {
            fanBarText("请先启用并批准控制服务", "Enable and approve the control service first")
        }
        messageText = failure
        let title: LocalizedControlText
        let recovery: ModeActionFeedback.Recovery?
        if helperState == .enabled {
            // Only reachable while another switch is still in flight.
            title = LocalizedControlText { fanBarText("上一次切换还没完成", "The last switch hasn't finished yet") }
            recovery = nil
        } else {
            title = LocalizedControlText { fanBarText("控制服务未启用", "The control service is off") }
            switch helperState {
            case .notRegistered: recovery = .enableHelper
            case .requiresApproval: recovery = .openHelperSettings
            case .enabled, .unavailable: recovery = nil
            }
        }
        modeActionFeedback = ModeActionFeedback(
            kind: .failure,
            localizedMessage: failure,
            title: title,
            safety: safetyLine(),
            recovery: recovery
        )
    }

    /// Reports a helper request that failed, or marks the Mac as unable to
    /// take manual control at all when that is what the helper said.
    private func failSwitch(
        error: Error,
        message: LocalizedControlText,
        title: LocalizedControlText,
        retry: ModeActionFeedback.RetryTarget
    ) {
        if (error as? HelperClientError)?.indicatesMissingFanModeKey == true {
            // A permanent hardware limit, not a failed attempt: the panel
            // disables the mode strip and explains instead of failing each time.
            manualControlUnsupported = true
            clearModeActionFeedback()
            return
        }
        // A failed start from Automatic leaves no session whose duration to keep.
        if mode == .automatic { automaticRestoreDuration = defaultAutomaticRestoreDuration }
        let isConnection = helperSettingsActionNeeded(for: error)
        modeActionFeedback = ModeActionFeedback(
            kind: .failure,
            localizedMessage: message,
            title: isConnection ? Self.unreachableServiceTitle : title,
            safety: safetyLine(),
            recovery: isConnection ? .openHelperSettings : .retry(retry),
            detail: error.localizedDescription
        )
    }

    /// Starts/replaces local mode feedback so a second attempt immediately
    /// supersedes an older error instead of stacking transient banners.
    func beginModeAction(_ message: String) {
        modeActionFeedback = ModeActionFeedback(kind: .inProgress, message: message)
    }

    func failModeAction(_ message: String, offersHelperSettings: Bool = false) {
        modeActionFeedback = ModeActionFeedback(
            kind: .failure,
            message: message,
            offersHelperSettings: offersHelperSettings
        )
    }

    /// Only transport failures point to authorization. SMC validation errors
    /// remain ordinary failures and should not send users to System Settings.
    private func helperSettingsActionNeeded(for error: Error) -> Bool {
        (error as? HelperClientError)?.isConnectionFailure == true
    }

    private func beginModeAction(_ message: LocalizedControlText) {
        // Every mode switch starts here; once one is under way, stop retrying the refused mode.
        smcLockoutRetrier.cancel()
        modeActionFeedback = ModeActionFeedback(kind: .inProgress, localizedMessage: message)
    }

    private func failModeAction(_ message: LocalizedControlText, offersHelperSettings: Bool = false) {
        modeActionFeedback = ModeActionFeedback(kind: .failure, localizedMessage: message, offersHelperSettings: offersHelperSettings)
    }

    func clearModeActionFeedback() {
        modeActionFeedback = nil
    }

    func quit() {
        quit { NSApplication.shared.terminate(nil) }
    }

    func quit(timeout: UInt64 = 2_000_000_000, terminate: @escaping @MainActor @Sendable () -> Void) {
        guard !isShuttingDown else { return }
        isShuttingDown = true
        refreshTimer?.invalidate()
        refreshTimer = nil
        startupPresetCoordinator.cancel()
        pauseAutomaticRestoreTasks()
        reapplyTask?.cancel()
        needsPendingReapply = false
        pendingCurveHardwareApply = false
        smcLockoutRetrier.cancel()
        compatibilityControlTask?.cancel()
        curveUpdateTask?.cancel()

        // Disconnect still releases the fans if the helper does not reply in time.
        var completion: (@MainActor () -> Void)? = terminate
        let finish = { @MainActor in
            let action = completion
            completion = nil
            action?()
        }
        let fallback = Task {
            try await Task.sleep(nanoseconds: timeout)
            finish()
        }
        Task {
            await finishPendingCurveUpdate()
            await compatibilityControlTask?.value
            refreshHelperRegistration()
            if helperState == .enabled {
                try? await helperClient.restoreAutomatic()
            } else if mode != .automatic || !isFanOwnerKnown {
                try? await helperClient.restoreAutomaticIfConnected()
            }
            fallback.cancel()
            finish()
        }
    }

    private func currentHelperStatus() -> FanBarServiceStatus {
        if let readHelperStatus = startupPresetRuntime.readHelperStatus {
            return readHelperStatus()
        }
        helperService.refresh()
        return helperService.status
    }

    private func refreshHelperRegistration() {
        switch currentHelperStatus() {
        case .enabled:
            helperState = .enabled
        case .requiresApproval:
            helperState = .requiresApproval
        case .notRegistered:
            helperState = .notRegistered
        case .unavailable:
            helperState = .unavailable
        }
    }

    private func refreshHelperStatus() {
        refreshHelperRegistration()
        if helperState == .enabled { migrateHelperIfNeeded() }
        // The status alone says nothing about a helper that still answers.
        if helperClient.isConnectionLost, helperState != .enabled, mode != .automatic, !isBusy, !isPausedForSleep {
            endUnconfirmedSession()
        }
    }

    /// Re-registers the bundled daemon once after an app overwrite so the running
    /// XPC service uses the same protocol version as the visible UI.
    private func migrateHelperIfNeeded() {
        guard !helperMigrationAttempted else { return }
        guard helperBuildVersion != "unknown" else {
            helperMigrationAttempted = true
            return
        }
        let savedVersion = UserDefaults.standard.string(forKey: helperBuildVersionPreferenceKey)
        let savedBundlePath = UserDefaults.standard.string(
            forKey: helperBundlePathPreferenceKey
        )
        guard HelperMigrationPolicy.requiresMigration(
            currentBuildVersion: helperBuildVersion,
            currentBundlePath: helperBundlePath,
            savedBuildVersion: savedVersion,
            savedBundlePath: savedBundlePath
        ) else {
            helperMigrationAttempted = true
            return
        }

        // Legacy launchd registration already required an administrator prompt.
        // Do not immediately ask for a second prompt on the first Big Sur setup;
        // later bundle-version changes still take the migration path below.
        if LegacyHelperDaemon.isUsed(on: ProcessInfo.processInfo.operatingSystemVersion), savedVersion == nil {
            UserDefaults.standard.set(
                helperBuildVersion,
                forKey: helperBuildVersionPreferenceKey
            )
            UserDefaults.standard.set(
                helperBundlePath,
                forKey: helperBundlePathPreferenceKey
            )
            helperMigrationAttempted = true
            return
        }

        helperMigrationAttempted = true
        isMigratingHelper = true
        Task { @MainActor [weak self] in
            await self?.runHelperMigration()
        }
    }

    func runHelperMigration(reRegister: (@MainActor () async throws -> Void)? = nil) async {
        isMigratingHelper = true
        defer {
            isMigratingHelper = false
            applyStartupPresetIfNeeded()
        }
        do {
            if let reRegister {
                try await reRegister()
            } else {
                try await reRegisterHelper()
            }
            guard currentHelperStatus() == .enabled else {
                messageText = LocalizedControlText {
                    fanBarText("请在系统设置中批准新版控制服务", "Approve the updated control service in System Settings")
                }
                refreshHelperStatus()
                return
            }
            UserDefaults.standard.set(
                helperBuildVersion,
                forKey: helperBuildVersionPreferenceKey
            )
            UserDefaults.standard.set(
                helperBundlePath,
                forKey: helperBundlePathPreferenceKey
            )
            refreshHelperStatus()
        } catch {
            // Keep the actionable permission state visible; never apply a startup
            // preset to an unmigrated helper or overwrite this message.
            startupPresetCoordinator.cancel()
            messageText = LocalizedControlText {
                fanBarText("控制服务更新失败，请重新打开 FanBar", "Control service update failed; reopen FanBar")
            }
            refreshHelperStatus()
        }
    }

    private func reRegisterHelper() async throws {
        try await helperService.unregister()
        // launchd needs a short moment to remove the old submission before the
        // same daemon label can be registered again.
        for attempt in 0..<3 {
            do {
                try helperService.register()
                return
            } catch {
                guard attempt < 2 else { throw error }
                try await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    private func refreshLaunchAtLoginStatus() {
        loginItemService.refresh()
        launchAtLoginEnabled = loginItemService.status == .enabled
        launchAtLoginRequiresApproval = loginItemService.status == .requiresApproval
    }

    /// Shared by `publishWidgetSnapshot` and `publishUnavailableWidgetSnapshot`
    /// so the fan-mode -> widget-mode mapping only lives in one place.
    private func widgetSnapshotMode(for mode: Mode) -> FanBarWidgetSnapshot.Mode {
        if let fanControlIssue {
            return fanControlIssue == .serviceUnavailable ? .serviceUnavailable : .unconfirmed
        }
        switch mode {
        case .automatic:
            return .automatic
        case .temperatureCurve:
            return .temperatureCurve
        case .fixed:
            return .fixed
        }
    }

    private func publishWidgetSnapshot(thermal: ThermalReading) {
        let snapshot = FanBarWidgetSnapshot(
            updatedAt: thermal.sampledAt,
            fans: fans.map {
                FanBarWidgetSnapshot.Fan(
                    index: $0.index,
                    currentRPM: $0.currentRPM,
                    minimumRPM: $0.minimumRPM,
                    maximumRPM: $0.maximumRPM,
                    isManual: $0.isManual
                )
            },
            cpuCelsius: thermal.cpuDisplayCelsius,
            mode: widgetSnapshotMode(for: mode),
            isAvailable: true,
            language: FanBarLanguage.current,
            temperatureUnit: FanBarTemperatureUnit.current
        )
        publishWidgetSnapshotIfNeeded(snapshot)
    }

    private func publishUnavailableWidgetSnapshot() {
        let snapshot = FanBarWidgetSnapshot(
            fans: fans.map {
                FanBarWidgetSnapshot.Fan(
                    index: $0.index,
                    currentRPM: $0.currentRPM,
                    minimumRPM: $0.minimumRPM,
                    maximumRPM: $0.maximumRPM,
                    isManual: $0.isManual
                )
            },
            cpuCelsius: temperatureHistory.last?.cpuDisplayCelsius,
            mode: widgetSnapshotMode(for: mode),
            isAvailable: false,
            language: FanBarLanguage.current,
            temperatureUnit: FanBarTemperatureUnit.current
        )
        publishWidgetSnapshotIfNeeded(snapshot)
    }

    /// The snapshot file must be current at the instant WidgetKit reloads the
    /// timeline, so the write is deliberately NOT tied to the reload cadence:
    /// gating both on the same multi-minute window made the widget render data
    /// that was already one full window old, which reads as "the RPM is stuck".
    /// The write is a ~300-byte atomic file write, so a short floor is enough
    /// to keep the 2s refresh timer from rewriting on every tick; only
    /// `reloadTimelines` stays throttled, because it draws on a WidgetKit
    /// budget. Availability transitions bypass the floor entirely.
    private static let widgetSnapshotMinimumWriteInterval: TimeInterval = 5
    /// While FanBar is running, ask WidgetKit to render a fresh snapshot at a
    /// useful telemetry cadence. WidgetKit may still coalesce requests, but a
    /// one-minute floor avoids the previous five-minute lag without sending a
    /// reload for every two-second sensor sample.
    private static let widgetTimelineMinimumReloadInterval: TimeInterval = 60

    private func publishWidgetSnapshotIfNeeded(_ snapshot: FanBarWidgetSnapshot) {
        if case .disabled = widgetSnapshotDestination { return }

        let previous = lastPublishedWidgetSnapshot
        let isAvailabilityTransition = previous?.isAvailable != snapshot.isAvailable
        let isDisplayPreferenceChange = previous?.language != snapshot.language
            || previous?.temperatureUnit != snapshot.temperatureUnit
        let modeChanged = previous?.mode != snapshot.mode
        let contentUnchanged = previous?.hasSameDisplayContent(as: snapshot) ?? false

        guard isAvailabilityTransition || isDisplayPreferenceChange || !contentUnchanged else { return }

        if !isAvailabilityTransition, !modeChanged,
            !isDisplayPreferenceChange,
            let lastPublish = lastWidgetSnapshotPublishDate,
            Date().timeIntervalSince(lastPublish) < Self.widgetSnapshotMinimumWriteInterval {
            return
        }

        do {
            switch widgetSnapshotDestination {
            case .sharedContainer:
                try snapshot.save()
            case .directory(let containerDirectory):
                try snapshot.save(containerDirectory: containerDirectory)
            case .disabled:
                return
            }
        } catch {
            NSLog("FanBar widget snapshot save failed: %@", String(describing: error))
            return
        }
        lastPublishedWidgetSnapshot = snapshot
        lastWidgetSnapshotPublishDate = Date()
        if case .sharedContainer = widgetSnapshotDestination {
            let shouldReloadImmediately = previous == nil
                || isAvailabilityTransition
                || isDisplayPreferenceChange
                || modeChanged
            requestWidgetTimelineReloadIfNeeded(force: shouldReloadImmediately)
        }
    }

    private func requestWidgetTimelineReloadIfNeeded(force: Bool = false) {
#if canImport(WidgetKit)
        let now = Date()
        guard force
            || lastWidgetTimelineReloadDate == nil
            || now.timeIntervalSince(lastWidgetTimelineReloadDate!)
                >= Self.widgetTimelineMinimumReloadInterval else {
            return
        }
        lastWidgetTimelineReloadDate = now
        WidgetCenter.shared.reloadTimelines(ofKind: FanBarWidgetSnapshot.kind)
#endif
    }

    private func appendTemperature(_ reading: ThermalReading) {
        guard reading.cpuCelsius != nil
            || reading.gpuCelsius != nil
            || reading.ssdCelsius != nil
            || reading.batteryCelsius != nil else { return }
        temperatureHistory.append(reading)
        let earliestSampleDate = reading.sampledAt.addingTimeInterval(-TemperatureChartTimeAxis.retainedDuration)
        temperatureHistory.removeAll { $0.sampledAt < earliestSampleDate }
        if temperatureHistory.count > maximumTemperatureSamples {
            temperatureHistory.removeFirst(temperatureHistory.count - maximumTemperatureSamples)
        }
        persistTemperatureHistoryIfNeeded()
    }

    private func persistTemperatureHistoryIfNeeded(now: Date = Date()) {
        if case .disabled = widgetSnapshotDestination { return }
        if let lastSave = lastTemperatureHistorySaveDate,
           now.timeIntervalSince(lastSave) < Self.temperatureHistorySaveInterval {
            return
        }
        lastTemperatureHistorySaveDate = now
        TemperatureHistoryStore.save(temperatureHistory)
    }
}
