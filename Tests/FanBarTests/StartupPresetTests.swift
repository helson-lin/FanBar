import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

enum StartupPresetTestFixture {
    static let touchedStandardKeys = [
        CustomCoolingPresetStore.preferenceKey,
        CoolingPresetPreferences.preferenceKey,
        CoolingPresetPreferences.legacyPreferenceKey,
        FanCurvePreferences.selectionKey,
        FanCurvePreferences.selectionTokenKey,
        FanCurvePreferences.slotsKey,
        FanCurvePreferences.legacyProfileKey
    ]

    static func saveAndClearStandardDefaults() -> [String: Any] {
        let defaults = UserDefaults.standard
        var saved: [String: Any] = [:]
        for key in touchedStandardKeys {
            if let value = defaults.object(forKey: key) { saved[key] = value }
            defaults.removeObject(forKey: key)
        }
        return saved
    }

    static func restoreStandardDefaults(_ saved: [String: Any]) {
        let defaults = UserDefaults.standard
        for key in touchedStandardKeys {
            if let value = saved[key] {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }

    static func makeTemporaryDefaults(for testCase: XCTestCase) throws -> UserDefaults {
        let suite = "StartupPresetTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        testCase.addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }

    final class ConfigurableReadingSource: FanReadingSource {
        var readings: [FanReading]
        var thermal: ThermalReading

        init(readings: [FanReading], thermal: ThermalReading) {
            self.readings = readings
            self.thermal = thermal
        }

        func fans() throws -> [FanReading] {
            readings
        }

        func thermalReading(at date: Date) -> ThermalReading {
            thermal
        }
    }

    @MainActor
    static func makeController(
        defaults: UserDefaults,
        source: FanReadingSource = FakeFanReadingSource(),
        helperStatus: @escaping () -> FanBarServiceStatus = { .enabled },
        compatibilityHistoryStore: CompatibilityControlHistoryStore? = nil,
        now: @escaping () -> Date = Date.init,
        onApply: @escaping (CoolingPresetID) -> Void = { _ in },
        onRestoreAutomatic: @escaping () -> Void = {}
    ) -> FanController {
        FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            compatibilityHistoryStore: compatibilityHistoryStore,
            readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(
                defaults: defaults,
                readHelperStatus: helperStatus,
                skipHelperMigration: true,
                applyPreset: { _, preset in onApply(preset) },
                restoreAutomatic: onRestoreAutomatic,
                now: now
            )
        )
    }
}

final class StartupPresetTests: XCTestCase {
    private var savedStandardDefaults: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        savedStandardDefaults = StartupPresetTestFixture.saveAndClearStandardDefaults()
    }

    override func tearDown() {
        StartupPresetTestFixture.restoreStandardDefaults(savedStandardDefaults)
        super.tearDown()
    }

    private func makeTemporaryDefaults() throws -> UserDefaults {
        try StartupPresetTestFixture.makeTemporaryDefaults(for: self)
    }

    // MARK: - Preferences

    func testPreferencesDefaultAndRoundTripBuiltInAndCustomPresets() throws {
        let defaults = try makeTemporaryDefaults()
        let customID = CoolingPresetID.custom(UUID())
        let available = FanCoolingPreset.allCases.map { CoolingPresetID.builtIn($0) } + [customID]

        XCTAssertNil(StartupPresetPreferences.load(available: available, defaults: defaults))

        for builtIn in FanCoolingPreset.allCases {
            let preset = CoolingPresetID.builtIn(builtIn)
            StartupPresetPreferences.save(preset, defaults: defaults)
            XCTAssertEqual(StartupPresetPreferences.load(available: available, defaults: defaults), preset)
        }

        StartupPresetPreferences.save(customID, defaults: defaults)
        XCTAssertEqual(StartupPresetPreferences.load(available: available, defaults: defaults), customID)

        StartupPresetPreferences.save(nil, defaults: defaults)
        XCTAssertNil(StartupPresetPreferences.load(available: available, defaults: defaults))
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))

        // Nil defaults never read or write UserDefaults.standard.
        XCTAssertNil(StartupPresetPreferences.load(available: available, defaults: nil))
        StartupPresetPreferences.save(.builtIn(.performance), defaults: nil)
        XCTAssertFalse(StartupPresetPreferences.removing(.builtIn(.performance), defaults: nil))

        XCTAssertTrue(StartupPresetPreferences.resolvedDefaults(explicit: defaults, persistToStandardDefaults: false) === defaults)
        XCTAssertTrue(StartupPresetPreferences.resolvedDefaults(explicit: nil, persistToStandardDefaults: true) === UserDefaults.standard)
        XCTAssertNil(StartupPresetPreferences.resolvedDefaults(explicit: nil, persistToStandardDefaults: false))
    }

    func testPreferencesCleanUpMalformedAndDeletedCustomTokens() throws {
        let defaults = try makeTemporaryDefaults()
        let builtIns = FanCoolingPreset.allCases.map { CoolingPresetID.builtIn($0) }
        let deleted = CoolingPresetID.custom(UUID())
        let surviving = CoolingPresetID.custom(UUID())

        defaults.set("", forKey: StartupPresetPreferences.preferenceKey)
        XCTAssertNil(StartupPresetPreferences.load(available: builtIns, defaults: defaults))
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))

        defaults.set(42, forKey: StartupPresetPreferences.preferenceKey)
        XCTAssertNil(StartupPresetPreferences.load(available: builtIns, defaults: defaults))
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))

        defaults.set("builtin:99", forKey: StartupPresetPreferences.preferenceKey)
        XCTAssertNil(StartupPresetPreferences.load(available: builtIns, defaults: defaults))
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))

        StartupPresetPreferences.save(deleted, defaults: defaults)
        XCTAssertNil(StartupPresetPreferences.load(available: builtIns + [surviving], defaults: defaults))
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))

        StartupPresetPreferences.save(surviving, defaults: defaults)
        XCTAssertFalse(StartupPresetPreferences.removing(deleted, defaults: defaults))
        XCTAssertEqual(StartupPresetPreferences.load(available: builtIns + [surviving], defaults: defaults), surviving)
        XCTAssertTrue(StartupPresetPreferences.removing(surviving, defaults: defaults))
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))
    }

    // MARK: - Coordinator

    func testCoordinatorEnforcesOneShotLifecycle() {
        let ready = StartupPresetCoordinator.Readiness(
            helperEnabled: true,
            helperMigrating: false,
            hasFans: true,
            hasUsableTemperature: true,
            isBusy: false,
            isAutomaticMode: true,
            manualControlUnsupported: false
        )

        var disabledCoordinator = StartupPresetCoordinator()
        XCTAssertEqual(disabledCoordinator.state, .idle)
        XCTAssertNil(disabledCoordinator.pendingPreset)
        disabledCoordinator.arm(preset: nil)
        XCTAssertEqual(disabledCoordinator.state, .completed)
        disabledCoordinator.arm(preset: .builtIn(.extreme))
        XCTAssertNil(disabledCoordinator.consumePresetIfReady(ready))

        var coordinator = StartupPresetCoordinator()
        coordinator.arm(preset: .builtIn(.performance))
        coordinator.arm(preset: .builtIn(.silent))
        XCTAssertEqual(coordinator.pendingPreset, .builtIn(.performance))

        XCTAssertEqual(coordinator.consumePresetIfReady(ready), .builtIn(.performance))
        XCTAssertEqual(coordinator.state, .completed)
        XCTAssertNil(coordinator.pendingPreset)
        XCTAssertNil(coordinator.consumePresetIfReady(ready))

        var cancelled = StartupPresetCoordinator()
        cancelled.arm(preset: .builtIn(.balanced))
        cancelled.cancel()
        XCTAssertEqual(cancelled.state, .completed)
        XCTAssertNil(cancelled.consumePresetIfReady(ready))

        // cancelIfPending leaves .idle armed-capable, while cancelling .pending.
        var idleEdited = StartupPresetCoordinator()
        idleEdited.cancelIfPending()
        XCTAssertEqual(idleEdited.state, .idle)
        idleEdited.arm(preset: .builtIn(.silent))
        idleEdited.cancelIfPending(matching: .builtIn(.performance))
        XCTAssertEqual(idleEdited.pendingPreset, .builtIn(.silent))
        idleEdited.cancelIfPending(matching: .builtIn(.silent))
        XCTAssertEqual(idleEdited.state, .completed)
    }

    func testCoordinatorExpiresPendingPresetAfterLaunchWindow() {
        let ready = StartupPresetCoordinator.Readiness(
            helperEnabled: true,
            helperMigrating: false,
            hasFans: true,
            hasUsableTemperature: true,
            isBusy: false,
            isAutomaticMode: true,
            manualControlUnsupported: false
        )
        let launchTime = Date(timeIntervalSince1970: 1_700_000_000)

        var withinWindow = StartupPresetCoordinator()
        withinWindow.arm(preset: .builtIn(.performance), at: launchTime)
        XCTAssertEqual(
            withinWindow.consumePresetIfReady(ready, at: launchTime.addingTimeInterval(StartupPresetCoordinator.launchWindow)),
            .builtIn(.performance)
        )

        var expired = StartupPresetCoordinator()
        expired.arm(preset: .builtIn(.performance), at: launchTime)
        let afterWindow = launchTime.addingTimeInterval(StartupPresetCoordinator.launchWindow + 1)
        XCTAssertNil(expired.consumePresetIfReady(ready, at: afterWindow))
        XCTAssertEqual(expired.state, .completed)
        XCTAssertNil(expired.consumePresetIfReady(ready, at: launchTime))
    }

    func testCoordinatorReadinessBlocksWhenAnyGuardFails() {
        var coordinator = StartupPresetCoordinator()
        coordinator.arm(preset: .builtIn(.performance))

        let blockedStates = [
            StartupPresetCoordinator.Readiness(
                helperEnabled: false, helperMigrating: false, hasFans: true,
                hasUsableTemperature: true, isBusy: false, isAutomaticMode: true, manualControlUnsupported: false
            ),
            StartupPresetCoordinator.Readiness(
                helperEnabled: true, helperMigrating: true, hasFans: true,
                hasUsableTemperature: true, isBusy: false, isAutomaticMode: true, manualControlUnsupported: false
            ),
            StartupPresetCoordinator.Readiness(
                helperEnabled: true, helperMigrating: false, hasFans: false,
                hasUsableTemperature: true, isBusy: false, isAutomaticMode: true, manualControlUnsupported: false
            ),
            StartupPresetCoordinator.Readiness(
                helperEnabled: true, helperMigrating: false, hasFans: true,
                hasUsableTemperature: false, isBusy: false, isAutomaticMode: true, manualControlUnsupported: false
            ),
            StartupPresetCoordinator.Readiness(
                helperEnabled: true, helperMigrating: false, hasFans: true,
                hasUsableTemperature: true, isBusy: true, isAutomaticMode: true, manualControlUnsupported: false
            ),
            StartupPresetCoordinator.Readiness(
                helperEnabled: true, helperMigrating: false, hasFans: true,
                hasUsableTemperature: true, isBusy: false, isAutomaticMode: false, manualControlUnsupported: false
            ),
            StartupPresetCoordinator.Readiness(
                helperEnabled: true, helperMigrating: false, hasFans: true,
                hasUsableTemperature: true, isBusy: false, isAutomaticMode: true, manualControlUnsupported: true
            ),
        ]

        for blocked in blockedStates {
            XCTAssertFalse(blocked.canApply)
            XCTAssertNil(coordinator.consumePresetIfReady(blocked))
            XCTAssertEqual(coordinator.pendingPreset, .builtIn(.performance))
        }
    }

    // MARK: - Deletion copy & UI rendering

    func testDeletionConfirmationMentionsStartupPresetWhenApplicable() {
        let plain = CustomPresetDeletion.informativeText(isRunning: false, isStartupPreset: false)
        let runningOnly = CustomPresetDeletion.informativeText(isRunning: true, isStartupPreset: false)
        let startupOnly = CustomPresetDeletion.informativeText(isRunning: false, isStartupPreset: true)
        let both = CustomPresetDeletion.informativeText(isRunning: true, isStartupPreset: true)

        XCTAssertTrue(runningOnly.count > plain.count)
        XCTAssertTrue(startupOnly.count > plain.count)
        XCTAssertTrue(both.count > runningOnly.count)
        XCTAssertTrue(both.count > startupOnly.count)
    }

    func testStartupPresetCopyTranslatesAcrossEveryLanguage() {
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: FanBarLanguage.preferenceKey)
        defer {
            if let saved {
                defaults.set(saved, forKey: FanBarLanguage.preferenceKey)
            } else {
                defaults.removeObject(forKey: FanBarLanguage.preferenceKey)
            }
        }

        let pairs: [(String, String)] = [
            ("启动预设", "Startup preset"),
            ("每次启动 FanBar 时自动应用", "Applied each time FanBar starts"),
            ("之后切换其他模式不会改掉这项设置。", "Switching modes later won't change this setting."),
            ("无（自动）", "None (Automatic)"),
            ("启动预设也会重置为“无（自动）”。", "Startup preset will also reset to None (Automatic)."),
        ]
        for language in [FanBarLanguage.chinese, .traditionalChinese, .japanese, .russian, .french, .korean] {
            defaults.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            for (chinese, english) in pairs {
                let translated = fanBarText(chinese, english)
                XCTAssertFalse(translated.isEmpty, "\(language) missing \(english)")
                XCTAssertNotEqual(translated, english, "\(language) fell back to English for \(english)")
            }
        }
    }

    @MainActor
    func testStartupPresetRowRendersWithBuiltInAndCustomPresets() throws {
        let defaults = try makeTemporaryDefaults()
        let controller = StartupPresetTestFixture.makeController(defaults: defaults)

        func renderRow() throws {
            let host = NSHostingView(
                rootView: StartupPresetRow(controller: controller)
                    .frame(width: SettingsChrome.contentWidth)
                    .background(Color(NSColor.windowBackgroundColor))
            )
            host.frame.size = host.fittingSize
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            XCTAssertGreaterThan(host.bounds.height, 0)
        }

        try renderRow()
        controller.setStartupCoolingPreset(.builtIn(.performance))
        try renderRow()
        let custom = try XCTUnwrap(controller.createCustomPreset(name: "Night", symbol: .moon, copying: .fallback))
        controller.setStartupCoolingPreset(custom)
        try renderRow()
    }
}
