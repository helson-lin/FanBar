import AppKit
import FanBarShared
import SwiftUI
import UserNotifications
import XCTest
@testable import FanBar

final class MemoryPressureAssessmentTests: XCTestCase {
    private let gibibyte: UInt64 = 1_073_741_824

    private func makeUsage(
        usedGiB: UInt64 = 8,
        totalGiB: UInt64 = 16,
        swapGiB: UInt64? = 0,
        pressure: MemoryPressureLevel? = .normal,
        startupDiskFreeGiB: UInt64? = 100,
        startupDiskTotalGiB: UInt64 = 512
    ) -> SystemUsage {
        let memory = MemoryBreakdown(
            appBytes: usedGiB * gibibyte,
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: totalGiB * gibibyte,
            swapUsedBytes: swapGiB.map { $0 * gibibyte },
            pressureLevel: pressure
        )
        let disks: [DiskVolumeUsage] = startupDiskFreeGiB.map { free in
            let total = max(startupDiskTotalGiB, free)
            return [DiskVolumeUsage(
                id: "/",
                name: "Macintosh HD",
                isInternal: true,
                usedBytes: (total - free) * gibibyte,
                totalBytes: total * gibibyte
            )]
        } ?? []
        return SystemUsage(memory: memory, disks: disks)
    }

    func testKernelLevelMappingCoversKnownAndUnknownValues() {
        XCTAssertEqual(MemoryPressureLevel(kernelLevel: 1), .normal)
        XCTAssertEqual(MemoryPressureLevel(kernelLevel: 2), .warning)
        XCTAssertEqual(MemoryPressureLevel(kernelLevel: 4), .critical)
        XCTAssertNil(MemoryPressureLevel(kernelLevel: 0))
        XCTAssertNil(MemoryPressureLevel(kernelLevel: 3))
        XCTAssertTrue(MemoryPressureLevel.normal < .warning)
        XCTAssertTrue(MemoryPressureLevel.warning < .critical)
    }

    func testDispatchSourceEventMappingPrioritizesHighestSeverity() {
        XCTAssertEqual(MemoryPressureEventSource.level(for: .normal), .normal)
        XCTAssertEqual(MemoryPressureEventSource.level(for: .warning), .warning)
        XCTAssertEqual(MemoryPressureEventSource.level(for: .critical), .critical)
        XCTAssertEqual(MemoryPressureEventSource.level(for: [.warning, .critical]), .critical)
    }

    func testNormalPressureWithHealthyDiskProducesNoAlertEvenWithLargeSwap() {
        let usage = makeUsage(swapGiB: 16, pressure: .normal, startupDiskFreeGiB: 80)
        XCTAssertNil(MemoryPressureAssessment.assess(usage: usage))
    }

    func testKernelPressureMapsDirectlyToWarningAndCritical() {
        let warning = MemoryPressureAssessment.assess(usage: makeUsage(pressure: .warning))
        XCTAssertEqual(warning?.severity, .warning)
        XCTAssertEqual(warning?.reason, .kernelPressure(.warning))
        XCTAssertEqual(warning?.isCritical, false)

        let critical = MemoryPressureAssessment.assess(usage: makeUsage(pressure: .critical))
        XCTAssertEqual(critical?.severity, .critical)
        XCTAssertEqual(critical?.reason, .kernelPressure(.critical))
        XCTAssertEqual(critical?.isCritical, true)
    }

    func testSwapAndLowStartupDiskTriggersPrecursorWarningAndCritical() {
        // 4 GiB swap + 12 GiB free -> warning precursor.
        let warnUsage = makeUsage(swapGiB: 4, pressure: .normal, startupDiskFreeGiB: 12)
        let warn = MemoryPressureAssessment.assess(usage: warnUsage)
        XCTAssertEqual(warn?.severity, .warning)
        XCTAssertEqual(warn?.reason, .swapAndLowDisk(swapUsedBytes: 4 * gibibyte, startupDiskFreeBytes: 12 * gibibyte))

        // 4 GiB swap + 4 GiB free -> critical even when kernel level is still normal.
        let lowDiskUsage = makeUsage(swapGiB: 4, pressure: .normal, startupDiskFreeGiB: 4)
        let lowDisk = MemoryPressureAssessment.assess(usage: lowDiskUsage)
        XCTAssertEqual(lowDisk?.severity, .critical)
        XCTAssertEqual(lowDisk?.reason, .swapAndLowDisk(swapUsedBytes: 4 * gibibyte, startupDiskFreeBytes: 4 * gibibyte))

        // 8 GiB swap + 9 GiB free -> critical.
        let heavySwapUsage = makeUsage(swapGiB: 8, pressure: .normal, startupDiskFreeGiB: 9)
        let heavySwap = MemoryPressureAssessment.assess(usage: heavySwapUsage)
        XCTAssertEqual(heavySwap?.severity, .critical)
        XCTAssertEqual(heavySwap?.reason, .swapAndLowDisk(swapUsedBytes: 8 * gibibyte, startupDiskFreeBytes: 9 * gibibyte))

        // Low startup disk without significant swap stays out of memory alerts.
        let smallSwapUsage = makeUsage(swapGiB: 2, pressure: .normal, startupDiskFreeGiB: 3)
        XCTAssertNil(MemoryPressureAssessment.assess(usage: smallSwapUsage))

        // When both kernel critical and swap/disk exhaustion occur, report swap/disk exhaustion.
        let combined = MemoryPressureAssessment.assess(usage: makeUsage(swapGiB: 6, pressure: .critical, startupDiskFreeGiB: 3))
        XCTAssertEqual(combined?.severity, .critical)
        XCTAssertEqual(combined?.reason, .swapAndLowDisk(swapUsedBytes: 6 * gibibyte, startupDiskFreeBytes: 3 * gibibyte))
    }

    func testDiskRefreshIntervalAcceleratesUnderPressureOrHeavySwap() {
        XCTAssertEqual(SystemUsageReader.diskRefreshInterval(for: nil), SystemUsageReader.diskRefreshInterval)

        let calm = MemoryBreakdown(
            appBytes: 0, cachedBytes: 0, compressedBytes: 0, totalBytes: 16 * gibibyte,
            swapUsedBytes: 1 * gibibyte, pressureLevel: .normal
        )
        XCTAssertEqual(SystemUsageReader.diskRefreshInterval(for: calm), SystemUsageReader.diskRefreshInterval)

        var warning = calm
        warning.pressureLevel = .warning
        XCTAssertEqual(SystemUsageReader.diskRefreshInterval(for: warning), SystemUsageReader.pressureDiskRefreshInterval)

        var heavySwap = calm
        heavySwap.swapUsedBytes = 4 * gibibyte
        XCTAssertEqual(SystemUsageReader.diskRefreshInterval(for: heavySwap), SystemUsageReader.pressureDiskRefreshInterval)
    }

    func testStartupDiskFreeBytesClampsOverflowAndHandlesMissingRoot() {
        let missing = SystemUsage(disks: [
            DiskVolumeUsage(id: "/Volumes/Data", name: "Data", isInternal: false, usedBytes: 10, totalBytes: 100),
        ])
        XCTAssertNil(missing.startupDiskFreeBytes)

        let overflow = SystemUsage(disks: [
            DiskVolumeUsage(id: "/", name: "Macintosh HD", isInternal: true, usedBytes: 200, totalBytes: 100),
        ])
        XCTAssertEqual(overflow.startupDiskFreeBytes, 0)
    }

    func testTopMemoryAppsSampleRanksUserAppsAndComputesRevealPaths() {
        XCTAssertTrue(TopAppsReader.topMemoryApps(limit: 0).isEmpty)
        let apps = TopAppsReader.topMemoryApps(limit: 3)
        XCTAssertFalse(apps.isEmpty)
        XCTAssertLessThanOrEqual(apps.count, 3)
        XCTAssertEqual(apps.map(\.bytes), apps.map(\.bytes).sorted(by: >))
        XCTAssertTrue(apps.allSatisfy { $0.bytes > 0 })

        let bundled = TopMemoryApp(id: "/Applications/Safari.app", name: "Safari", bundlePath: "/Applications/Safari.app", bytes: 100)
        XCTAssertEqual(bundled.revealPath, "/Applications/Safari.app")
        let binary = TopMemoryApp(id: "/usr/bin/swift", name: "swift", bundlePath: nil, bytes: 100)
        XCTAssertEqual(binary.revealPath, "/usr/bin/swift")
        let fallback = TopMemoryApp(id: "pid:42", name: "42", bundlePath: nil, bytes: 100)
        XCTAssertNil(fallback.revealPath)
    }
}

final class MemoryPressureAlertMonitorTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 10_000)

    private var warning: MemoryPressureAssessment {
        MemoryPressureAssessment(severity: .warning, reason: .kernelPressure(.warning), memory: nil)
    }

    private var critical: MemoryPressureAssessment {
        MemoryPressureAssessment(severity: .critical, reason: .kernelPressure(.critical), memory: nil)
    }

    func testWarningRequiresSustainedPressureAndFiresOncePerEpisode() {
        var monitor = MemoryPressureAlertMonitor(sensitivity: .warningAndCritical, warningDebounceInterval: 12, recoveryInterval: 30)

        // Brief 6 s spike returns to normal and never fires.
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base))
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(6)))
        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(8)))

        // A sustained warning fires once at 12 s, not again at 20 s.
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(10)))
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(21)))
        XCTAssertEqual(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(22))?.severity, .warning)
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(30)))
    }

    func testWarningEscalatesImmediatelyToCriticalAndSuppressesDowngrade() {
        var monitor = MemoryPressureAlertMonitor(sensitivity: .warningAndCritical, warningDebounceInterval: 0, recoveryInterval: 30)

        XCTAssertEqual(monitor.evaluate(assessment: warning, at: base)?.severity, .warning)
        // Escalation to critical fires right away.
        XCTAssertEqual(monitor.evaluate(assessment: critical, at: base.addingTimeInterval(2))?.severity, .critical)
        // Staying critical or dropping back to warning does not re-alert.
        XCTAssertNil(monitor.evaluate(assessment: critical, at: base.addingTimeInterval(4)))
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(6)))
    }

    func testCriticalOnlyIgnoresWarningsAndFiresCriticalImmediately() {
        var monitor = MemoryPressureAlertMonitor(sensitivity: .criticalOnly, warningDebounceInterval: 12, recoveryInterval: 30)

        XCTAssertNil(monitor.evaluate(assessment: warning, at: base))
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(60)))
        XCTAssertEqual(monitor.evaluate(assessment: critical, at: base.addingTimeInterval(62))?.severity, .critical)
    }

    func testRecoveryWindowPreventsFlappingBeforeResettingEpisode() {
        var monitor = MemoryPressureAlertMonitor(sensitivity: .warningAndCritical, warningDebounceInterval: 0, recoveryInterval: 30)

        XCTAssertEqual(monitor.evaluate(assessment: critical, at: base)?.severity, .critical)
        // 15 s of normal is too short to reset.
        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(5)))
        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(20)))
        XCTAssertNil(monitor.evaluate(assessment: critical, at: base.addingTimeInterval(22)))

        // 30 s of continuous normal resets the episode.
        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(30)))
        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(60)))
        XCTAssertNil(monitor.alertedSeverity)
        XCTAssertEqual(monitor.evaluate(assessment: critical, at: base.addingTimeInterval(62))?.severity, .critical)
    }

    func testClockMovingBackwardsDoesNotFreezeDebounceOrRecovery() {
        var monitor = MemoryPressureAlertMonitor(sensitivity: .warningAndCritical, warningDebounceInterval: 10, recoveryInterval: 30)

        XCTAssertNil(monitor.evaluate(assessment: warning, at: base))
        // Clock jumps backwards: restarts debounce cleanly.
        XCTAssertNil(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(-5)))
        XCTAssertEqual(monitor.evaluate(assessment: warning, at: base.addingTimeInterval(5))?.severity, .warning)

        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(10)))
        // Clock jumps backwards during recovery: ends recovery window instead of blocking forever.
        XCTAssertNil(monitor.evaluate(assessment: nil, at: base.addingTimeInterval(5)))
        XCTAssertNil(monitor.alertedSeverity)

        monitor.reset()
        XCTAssertNil(monitor.alertedSeverity)
    }
}

final class MemoryPressureAlertCopyTests: XCTestCase {
    private let gibibyte: UInt64 = 1_073_741_824
    private var savedLanguage: Any?

    override func setUp() {
        super.setUp()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
    }

    override func tearDown() {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        super.tearDown()
    }

    func testPressureBannerAndNotificationUseTheSameInstalledMemoryReadingAsTheMenuBar() throws {
        let usage = SystemUsage.memoryReportSample(pressure: .critical)
        let assessment = try XCTUnwrap(MemoryPressureAssessment.assess(usage: usage))
        XCTAssertTrue(MemoryPressureAlertCopy.panelDetail(for: assessment).contains("16.6 GB used"))
        XCTAssertTrue(MemoryPressureAlertCopy.notificationBody(for: assessment, topApps: []).contains("16.6 GB used"))
    }

    func testNotificationContentIncludesSwapTopAppsAndRevealCategory() {
        let memory = MemoryBreakdown(
            appBytes: 12 * gibibyte, cachedBytes: 1 * gibibyte, compressedBytes: 2 * gibibyte,
            totalBytes: 16 * gibibyte, swapUsedBytes: 5 * gibibyte, pressureLevel: .critical
        )
        let topApps = [
            TopMemoryApp(id: "/Applications/Google Chrome.app", name: "Google Chrome",
                         bundlePath: "/Applications/Google Chrome.app", bytes: 9 * gibibyte),
            TopMemoryApp(id: "/Applications/Xcode.app", name: "Xcode",
                         bundlePath: "/Applications/Xcode.app", bytes: 3 * gibibyte),
        ]

        let critical = MemoryPressureAssessment(severity: .critical, reason: .kernelPressure(.critical), memory: memory)
        let content = MemoryPressureAlertCopy.notificationContent(for: critical, topApps: topApps)
        XCTAssertEqual(content.title, "FanBar Critical Memory Pressure")
        XCTAssertEqual(content.categoryIdentifier, MemoryPressureAlertSettings.notificationRevealCategoryIdentifier)
        XCTAssertEqual(
            content.userInfo[MemoryPressureAlertSettings.topAppPathUserInfoKey] as? String,
            "/Applications/Google Chrome.app"
        )
        XCTAssertTrue(content.body.contains("14.0 GB used, 5.0 GB swap"))
        XCTAssertTrue(content.body.contains("Google Chrome (9.0 GB), Xcode (3.0 GB)"))

        // Without top apps or notable swap, omit swap and reveal action.
        let minimalMemory = MemoryBreakdown(
            appBytes: 10 * gibibyte, cachedBytes: 0, compressedBytes: 0,
            totalBytes: 16 * gibibyte, swapUsedBytes: 10_000_000, pressureLevel: .warning
        )
        let warning = MemoryPressureAssessment(severity: .warning, reason: .kernelPressure(.warning), memory: minimalMemory)
        let warnContent = MemoryPressureAlertCopy.notificationContent(for: warning, topApps: [])
        XCTAssertEqual(warnContent.title, "FanBar High Memory Pressure")
        XCTAssertEqual(warnContent.categoryIdentifier, MemoryPressureAlertSettings.notificationCategoryIdentifier)
        XCTAssertTrue(warnContent.body.contains("10.0 GB used"))
        XCTAssertFalse(warnContent.body.contains("swap"))
    }

    func testSwapAndDiskCopyAndPanelDetailsCoverEveryVariant() {
        let memoryWithSwap = MemoryBreakdown(
            appBytes: 11 * gibibyte, cachedBytes: 0, compressedBytes: 2 * gibibyte,
            totalBytes: 16 * gibibyte, swapUsedBytes: 6 * gibibyte, pressureLevel: .warning
        )
        let warnKernelWithSwap = MemoryPressureAssessment(severity: .warning, reason: .kernelPressure(.warning), memory: memoryWithSwap)
        XCTAssertTrue(MemoryPressureAlertCopy.notificationBody(for: warnKernelWithSwap, topApps: []).contains("6.0 GB swap"))

        let critKernelNoSwap = MemoryPressureAssessment(severity: .critical, reason: .kernelPressure(.critical), memory: nil)
        XCTAssertTrue(MemoryPressureAlertCopy.notificationBody(for: critKernelNoSwap, topApps: []).contains("— used"))
        XCTAssertTrue(MemoryPressureAlertCopy.panelDetail(for: critKernelNoSwap).contains("— used"))

        let critKernelWithSwap = MemoryPressureAssessment(severity: .critical, reason: .kernelPressure(.critical), memory: memoryWithSwap)
        XCTAssertTrue(MemoryPressureAlertCopy.panelDetail(for: critKernelWithSwap).contains("13.0 GB used, 6.0 GB swap"))

        let swapWarn = MemoryPressureAssessment(
            severity: .warning,
            reason: .swapAndLowDisk(swapUsedBytes: 5 * gibibyte, startupDiskFreeBytes: 11 * gibibyte),
            memory: memoryWithSwap
        )
        XCTAssertTrue(MemoryPressureAlertCopy.notificationBody(for: swapWarn, topApps: []).contains("5.0 GB"))
        XCTAssertTrue(MemoryPressureAlertCopy.notificationBody(for: swapWarn, topApps: []).contains("11.0 GB"))

        let swapCrit = MemoryPressureAssessment(
            severity: .critical,
            reason: .swapAndLowDisk(swapUsedBytes: 8 * gibibyte, startupDiskFreeBytes: 3 * gibibyte),
            memory: memoryWithSwap
        )
        XCTAssertTrue(MemoryPressureAlertCopy.notificationBody(for: swapCrit, topApps: []).contains("run out of application memory"))
        XCTAssertTrue(MemoryPressureAlertCopy.panelDetail(for: swapCrit).contains("8.0 GB"))
        XCTAssertTrue(MemoryPressureAlertCopy.panelDetail(for: swapCrit).contains("3.0 GB"))

        let app = TopMemoryApp(id: "/Applications/Safari.app", name: "Safari", bundlePath: "/Applications/Safari.app", bytes: 4 * gibibyte)
        XCTAssertEqual(MemoryPressureAlertCopy.topAppLine(for: app), "Top app: Safari (4.0 GB)")
    }

    func testCategoriesAndSensitivityMetadataFollowLanguage() {
        let categories = MemoryPressureAlertSettings.categories()
        XCTAssertEqual(categories.count, 2)
        let revealCategory = categories.first { $0.identifier == MemoryPressureAlertSettings.notificationRevealCategoryIdentifier }
        XCTAssertEqual(
            revealCategory?.actions.map(\.identifier),
            [MemoryPressureAlertSettings.openActivityMonitorAction, MemoryPressureAlertSettings.revealTopAppAction]
        )

        XCTAssertEqual(MemoryPressureAlertSensitivity.warningAndCritical.title, "High & critical")
        XCTAssertEqual(MemoryPressureAlertSensitivity.criticalOnly.title, "Critical only")
        XCTAssertFalse(MemoryPressureAlertSensitivity.warningAndCritical.detail.isEmpty)
        XCTAssertFalse(MemoryPressureAlertSensitivity.criticalOnly.detail.isEmpty)

        UserDefaults.standard.set(FanBarLanguage.chinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(MemoryPressureAlertSensitivity.warningAndCritical.title, "偏高与严重")
        XCTAssertEqual(MemoryPressureAlertSensitivity.criticalOnly.title, "仅严重")
    }
}

@MainActor
final class MemoryPressureControllerAndUITests: XCTestCase {
    private let gibibyte: UInt64 = 1_073_741_824
    private let persistedKeys = [
        MemoryPressureAlertSettings.notificationsEnabledKey,
        MemoryPressureAlertSettings.sensitivityKey,
        MemoryPressureAlertSettings.soundKey,
        FanBarLanguage.preferenceKey,
    ]
    private var savedValues: [String: Any] = [:]

    override func setUp() async throws {
        try await super.setUp()
        for key in persistedKeys {
            savedValues[key] = UserDefaults.standard.object(forKey: key)
        }
        UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
        UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.sensitivityKey)
        UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.soundKey)
    }

    override func tearDown() async throws {
        for key in persistedKeys {
            if let value = savedValues[key] {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        try await super.tearDown()
    }

    private func makeController(
        usage: @escaping () -> SystemUsage = { SystemUsage() },
        topApps: @escaping @Sendable () -> [TopMemoryApp] = { [] }
    ) -> FanController {
        FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { FakeFanReadingSource() },
            readUsage: usage,
            refreshInterval: nil,
            observeMemoryPressure: false,
            readTopMemoryApps: topApps
        )
    }

    func testSettingsPersistenceDefaultsOffAndSavesSensitivityAndSound() {
        let controller = makeController()
        XCTAssertFalse(controller.memoryPressureNotificationsEnabled)
        XCTAssertEqual(controller.memoryPressureAlertSensitivity, .warningAndCritical)
        XCTAssertEqual(controller.memoryPressureAlertSound, .notificationDefault)

        controller.setMemoryPressureAlertSensitivity(.criticalOnly)
        XCTAssertEqual(controller.memoryPressureAlertSensitivity, .criticalOnly)
        XCTAssertEqual(MemoryPressureAlertSensitivity.load(), .criticalOnly)

        controller.setMemoryPressureAlertSound(.silent)
        XCTAssertEqual(controller.memoryPressureAlertSound, .silent)
        XCTAssertEqual(UserDefaults.standard.string(forKey: MemoryPressureAlertSettings.soundKey), "none")

        controller.setMemoryPressureAlertSound(.system("Tink"))
        XCTAssertEqual(MemoryPressureAlertSettings.sound(), .system("Tink"))

        controller.setMemoryPressureAlertSound(.notificationDefault)
        XCTAssertNil(UserDefaults.standard.object(forKey: MemoryPressureAlertSettings.soundKey))
        controller.previewMemoryPressureAlertSound()

        // Enabling without a notification center cleanly stays off; disabling resets state.
        controller.setMemoryPressureNotificationsEnabled(true)
        XCTAssertFalse(controller.memoryPressureNotificationsEnabled)
        XCTAssertFalse(controller.isRequestingMemoryAlertPermission)
        controller.setMemoryPressureNotificationsEnabled(false)
        XCTAssertFalse(MemoryPressureAlertSettings.isEnabled())
    }

    func testCriticalBannerTracksLiveStateEvenWithNotificationsOffAndLoadsTopAppWhenOpen() {
        let chrome = TopMemoryApp(
            id: "/Applications/Google Chrome.app",
            name: "Google Chrome",
            bundlePath: "/Applications/Google Chrome.app",
            bytes: 11 * gibibyte
        )
        var current = SystemUsage(
            memory: MemoryBreakdown(
                appBytes: 12 * gibibyte, cachedBytes: 0, compressedBytes: 2 * gibibyte,
                totalBytes: 16 * gibibyte, swapUsedBytes: 2 * gibibyte, pressureLevel: .normal
            )
        )
        let controller = makeController(usage: { current }, topApps: { [chrome] })
        XCTAssertNil(controller.criticalMemoryPressureAlert)

        // Kernel critical event promotes state immediately even with notifications off.
        controller.handleKernelMemoryPressureEvent(.critical)
        XCTAssertEqual(controller.criticalMemoryPressureAlert?.severity, .critical)
        XCTAssertNil(controller.topMemoryAppForBanner, "Top app lookup waits until the panel is visible")

        // Opening the panel fetches the top memory app off the main thread.
        controller.setPanelVisible(true)
        let deadline = Date().addingTimeInterval(2)
        while controller.topMemoryAppForBanner == nil, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(controller.topMemoryAppForBanner, chrome)

        // Returning to normal clears both banner and cached top app.
        current.memory?.pressureLevel = .normal
        controller.refresh()
        XCTAssertNil(controller.criticalMemoryPressureAlert)
        XCTAssertNil(controller.topMemoryAppForBanner)
        controller.resetMemoryPressureMonitorForSleep()
    }

    func testNotificationResponsesRouteToActivityMonitorFinderAndPanel() {
        let controller = makeController()
        var openedMonitor = 0
        var revealedPaths: [String] = []
        var openedPanel = 0
        controller.onOpenActivityMonitor = { openedMonitor += 1 }
        controller.onRevealInFinder = { revealedPaths.append($0) }
        controller.showPanel = { openedPanel += 1 }

        let request = "\(MemoryPressureAlertSettings.notificationIdentifierPrefix).123"
        controller.handleNotificationResponse(
            action: MemoryPressureAlertSettings.openActivityMonitorAction,
            request: request
        )
        XCTAssertEqual(openedMonitor, 1)

        controller.handleNotificationResponse(
            action: MemoryPressureAlertSettings.revealTopAppAction,
            request: request,
            topAppPath: "/Applications/Safari.app"
        )
        XCTAssertEqual(revealedPaths, ["/Applications/Safari.app"])

        // Missing path falls back safely to Activity Monitor.
        controller.handleNotificationResponse(
            action: MemoryPressureAlertSettings.revealTopAppAction,
            request: request,
            topAppPath: nil
        )
        XCTAssertEqual(openedMonitor, 2)

        // Clicking the notification banner opens the panel.
        controller.handleNotificationResponse(
            action: UNNotificationDefaultActionIdentifier,
            request: request
        )
        XCTAssertEqual(openedPanel, 1)
    }

    func testEnabledMemoryAlertEvaluatesNotificationDeliveryAndSoundGate() {
        UserDefaults.standard.set(true, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
        let topApp = TopMemoryApp(
            id: "/Applications/Xcode.app",
            name: "Xcode",
            bundlePath: "/Applications/Xcode.app",
            bytes: 12 * gibibyte
        )
        let criticalUsage = SystemUsage(
            memory: MemoryBreakdown(
                appBytes: 14 * gibibyte, cachedBytes: 0, compressedBytes: 1 * gibibyte,
                totalBytes: 16 * gibibyte, swapUsedBytes: 5 * gibibyte, pressureLevel: .critical
            )
        )
        let controller = makeController(usage: { criticalUsage }, topApps: { [topApp] })
        XCTAssertTrue(controller.memoryPressureNotificationsEnabled)

        let deadline = Date().addingTimeInterval(2)
        while controller.topMemoryAppForBanner == nil, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(controller.topMemoryAppForBanner, topApp)
        XCTAssertEqual(controller.memoryPressureAlertMonitor.alertedSeverity, .critical)

        // Event source subscribes and cancels cleanly without side effects.
        let source = MemoryPressureEventSource { _ in }
        source.stop()
    }

    func testFanMenuRendersCriticalMemoryBannerWithinPanelWidth() {
        let topApp = TopMemoryApp(
            id: "/Applications/Google Chrome.app",
            name: "Google Chrome",
            bundlePath: "/Applications/Google Chrome.app",
            bytes: 11 * gibibyte
        )
        let criticalUsage = SystemUsage(
            memory: MemoryBreakdown(
                appBytes: 13 * gibibyte, cachedBytes: 0, compressedBytes: 2 * gibibyte,
                totalBytes: 16 * gibibyte, swapUsedBytes: 6 * gibibyte, pressureLevel: .critical
            ),
            disks: [
                DiskVolumeUsage(
                    id: "/", name: "Macintosh HD", isInternal: true,
                    usedBytes: 509 * gibibyte, totalBytes: 512 * gibibyte
                ),
            ]
        )
        let controller = makeController(usage: { criticalUsage }, topApps: { [topApp] })
        controller.setPanelVisible(true)
        let deadline = Date().addingTimeInterval(2)
        while controller.topMemoryAppForBanner == nil, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        for scheme in [ColorScheme.light, .dark] {
            let host = NSHostingView(rootView: FanMenu(controller: controller).environment(\.colorScheme, scheme))
            host.frame = NSRect(x: 0, y: 0, width: FanMenu.panelWidth, height: 640)
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.fittingSize.width, FanMenu.panelWidth, accuracy: 0.5)
            XCTAssertGreaterThan(host.fittingSize.height, 240)
        }
    }

    func testPanelMemoryLevelCombinesCapacityPressureAndSwapRisk() {
        func memoryLevel(_ memory: MemoryBreakdown?, freeDiskGiB: UInt64 = 100) -> ResourceLevel {
            let disk = DiskVolumeUsage(
                id: "/", name: "Macintosh HD", isInternal: true,
                usedBytes: (512 - freeDiskGiB) * gibibyte, totalBytes: 512 * gibibyte
            )
            let view = PanelResourceList(
                usage: SystemUsage(memory: memory, disks: [disk]),
                thermal: nil, cpuHistory: [], gpuHistory: [],
                animates: false, expanded: .constant(nil)
            )
            return view.memoryLevel
        }

        let calm = MemoryBreakdown(
            appBytes: 8 * gibibyte, cachedBytes: 0, compressedBytes: 0,
            totalBytes: 16 * gibibyte, swapUsedBytes: 0, pressureLevel: .normal
        )
        XCTAssertEqual(memoryLevel(calm), .normal)

        var warn = calm
        warn.pressureLevel = .warning
        XCTAssertEqual(memoryLevel(warn), .elevated)

        var critical = calm
        critical.pressureLevel = .critical
        XCTAssertEqual(memoryLevel(critical), .critical)

        var swapRisk = calm
        swapRisk.swapUsedBytes = 5 * gibibyte
        XCTAssertEqual(memoryLevel(swapRisk, freeDiskGiB: 4), .critical)

        let full = MemoryBreakdown(
            appBytes: 15 * gibibyte, cachedBytes: 0, compressedBytes: 0,
            totalBytes: 16 * gibibyte, swapUsedBytes: 0, pressureLevel: .normal
        )
        XCTAssertEqual(memoryLevel(full), .critical)
    }

    func testBannerAndSettingsSectionFitWidthAcrossLanguagesAndAppearances() {
        let controller = makeController()
        let memory = MemoryBreakdown(
            appBytes: 13 * gibibyte, cachedBytes: 0, compressedBytes: 2 * gibibyte,
            totalBytes: 16 * gibibyte, swapUsedBytes: 7 * gibibyte, pressureLevel: .critical
        )
        let assessment = MemoryPressureAssessment(
            severity: .critical,
            reason: .swapAndLowDisk(swapUsedBytes: 7 * gibibyte, startupDiskFreeBytes: 3 * gibibyte),
            memory: memory
        )
        let topApp = TopMemoryApp(
            id: "/Applications/Google Chrome.app",
            name: "Google Chrome",
            bundlePath: "/Applications/Google Chrome.app",
            bytes: 10 * gibibyte
        )

        for language in [FanBarLanguage.chinese, .english, .russian, .french, .japanese, .korean, .german] {
            UserDefaults.standard.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            for scheme in [ColorScheme.light, .dark] {
                let banner = MemoryPressureBannerView(
                    assessment: assessment,
                    topApp: topApp,
                    onOpenActivityMonitor: {},
                    onRevealInFinder: { _ in }
                )
                .frame(width: 336)
                .environment(\.colorScheme, scheme)
                let bannerHost = NSHostingView(rootView: banner)
                bannerHost.layoutSubtreeIfNeeded()
                XCTAssertEqual(bannerHost.fittingSize.width, 336, accuracy: 0.5, "\(language) \(scheme)")
                XCTAssertGreaterThan(bannerHost.fittingSize.height, 60)
                XCTAssertLessThan(bannerHost.fittingSize.height, 200)

                let settings = MemoryPressureAlertSettingsSection(controller: controller)
                    .frame(width: 480)
                    .environment(\.colorScheme, scheme)
                let settingsHost = NSHostingView(rootView: settings)
                settingsHost.layoutSubtreeIfNeeded()
                XCTAssertEqual(settingsHost.fittingSize.width, 480, accuracy: 0.5, "\(language) \(scheme)")
                XCTAssertGreaterThan(settingsHost.fittingSize.height, 44)
                XCTAssertLessThan(settingsHost.fittingSize.height, 360)
            }
        }
    }
}
