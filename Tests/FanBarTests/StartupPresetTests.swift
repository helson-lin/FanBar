import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

final class StartupPresetTests: XCTestCase {
    private static let touchedStandardKeys = [
        CustomCoolingPresetStore.preferenceKey,
        CoolingPresetPreferences.preferenceKey,
        CoolingPresetPreferences.legacyPreferenceKey,
        FanCurvePreferences.selectionKey,
        FanCurvePreferences.selectionTokenKey,
        FanCurvePreferences.slotsKey,
        FanCurvePreferences.legacyProfileKey
    ]
    private var savedStandardDefaults: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        let defaults = UserDefaults.standard
        savedStandardDefaults = [:]
        for key in Self.touchedStandardKeys {
            if let value = defaults.object(forKey: key) { savedStandardDefaults[key] = value }
            defaults.removeObject(forKey: key)
        }
    }

    override func tearDown() {
        let defaults = UserDefaults.standard
        for key in Self.touchedStandardKeys {
            if let value = savedStandardDefaults[key] {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
        super.tearDown()
    }

    private func makeTemporaryDefaults() throws -> UserDefaults {
        let suite = "StartupPresetTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }

    private final class ConfigurableReadingSource: FanReadingSource {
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
    private func makeController(
        defaults: UserDefaults,
        source: FanReadingSource = FakeFanReadingSource(),
        helperStatus: @escaping () -> FanBarServiceStatus = { .enabled },
        onApply: @escaping (CoolingPresetID) -> Void = { _ in }
    ) -> FanController {
        FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetDefaults: defaults,
            readHelperStatus: helperStatus,
            applyStartupPreset: { _, preset in onApply(preset) }
        )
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

        XCTAssertTrue(StartupPresetPreferences.resolvedDefaults(explicit: defaults, usesSharedContainer: false) === defaults)
        XCTAssertTrue(StartupPresetPreferences.resolvedDefaults(explicit: nil, usesSharedContainer: true) === UserDefaults.standard)
        XCTAssertNil(StartupPresetPreferences.resolvedDefaults(explicit: nil, usesSharedContainer: false))
    }

    func testPreferencesCleanUpMalformedAndDeletedCustomTokens() throws {
        let defaults = try makeTemporaryDefaults()
        let builtIns = FanCoolingPreset.allCases.map { CoolingPresetID.builtIn($0) }
        let deleted = CoolingPresetID.custom(UUID())
        let surviving = CoolingPresetID.custom(UUID())

        defaults.set("", forKey: StartupPresetPreferences.preferenceKey)
        XCTAssertNil(StartupPresetPreferences.load(available: builtIns, defaults: defaults))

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

    // MARK: - Controller lifecycle

    @MainActor
    func testControllerAppliesStartupPresetOnceAndDoesNotReapplyAfterSwitchingToAutomatic() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var applied: [CoolingPresetID] = []
        let controller = makeController(defaults: defaults, onApply: { applied.append($0) })

        XCTAssertEqual(controller.startupCoolingPreset, .builtIn(.performance))
        XCTAssertTrue(applied.isEmpty)

        controller.beginStartupPresetApplication()
        XCTAssertEqual(applied, [.builtIn(.performance)])

        // Repeated launches/ticks and returning to Automatic never re-trigger.
        controller.beginStartupPresetApplication()
        controller.refresh()
        controller.setAutomatic()
        controller.refresh()
        XCTAssertEqual(applied, [.builtIn(.performance)])
        XCTAssertEqual(controller.startupCoolingPreset, .builtIn(.performance))
    }

    @MainActor
    func testControllerDoesNotApplyOrShowFailureBannerWhenHelperIsUnavailableAtLaunch() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.extreme), defaults: defaults)
        var helperStatus = FanBarServiceStatus.requiresApproval
        var applied: [CoolingPresetID] = []
        let controller = makeController(
            defaults: defaults,
            helperStatus: { helperStatus },
            onApply: { applied.append($0) }
        )

        controller.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)
        XCTAssertEqual(controller.mode, .automatic)
        XCTAssertNil(controller.modeActionFeedback)

        for status in [FanBarServiceStatus.notRegistered, .unavailable, .requiresApproval] {
            helperStatus = status
            controller.refresh()
            XCTAssertTrue(applied.isEmpty)
            XCTAssertNil(controller.modeActionFeedback)
        }

        // Approving the helper during launch allows the pending startup preset to apply once.
        helperStatus = .enabled
        controller.refresh()
        XCTAssertEqual(applied, [.builtIn(.extreme)])

        controller.refresh()
        XCTAssertEqual(applied, [.builtIn(.extreme)])
    }

    @MainActor
    func testControllerWaitsForFansAndStartupPresetSensorTemperature() throws {
        let defaults = try makeTemporaryDefaults()
        let ssdPreset = CustomCoolingPreset(
            name: "SSD Cool",
            symbol: .snow,
            curve: FanCurveProfile(
                sensor: .ssd,
                points: FanCoolingPreset.balanced.factoryCurve.points
            )
        )
        CustomCoolingPresetStore.save([ssdPreset])
        let customID = CoolingPresetID.custom(ssdPreset.id)
        StartupPresetPreferences.save(customID, defaults: defaults)

        let source = ConfigurableReadingSource(
            readings: [],
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 52, gpuCelsius: 48, ssdCelsius: nil)
        )
        var applied: [CoolingPresetID] = []
        let controller = makeController(defaults: defaults, source: source, onApply: { applied.append($0) })

        // Fanless / missing SSD temperature: stays quiet and does not apply.
        controller.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)
        XCTAssertNil(controller.modeActionFeedback)

        // Fans appear, but SSD sensor still reads nil.
        source.readings = FakeFanReadingSource().readings
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)
        XCTAssertNil(controller.modeActionFeedback)

        // SSD reading arrives: startup preset applies once.
        source.thermal = ThermalReading(sampledAt: Date(), cpuCelsius: 52, gpuCelsius: 48, ssdCelsius: 41)
        controller.refresh()
        XCTAssertEqual(applied, [customID])

        controller.refresh()
        XCTAssertEqual(applied, [customID])
    }

    @MainActor
    func testStartupPresetStaysIndependentOfDayToDayPresetSwitchingAcrossLaunches() throws {
        let defaults = try makeTemporaryDefaults()
        var firstLaunchApplied: [CoolingPresetID] = []
        let firstLaunch = makeController(defaults: defaults, onApply: { firstLaunchApplied.append($0) })

        // Default is off: launching applies nothing.
        firstLaunch.beginStartupPresetApplication()
        XCTAssertTrue(firstLaunchApplied.isEmpty)

        // Choosing Performance in Settings persists for future launches without applying now.
        firstLaunch.setStartupCoolingPreset(.builtIn(.performance))
        firstLaunch.refresh()
        XCTAssertTrue(firstLaunchApplied.isEmpty)
        XCTAssertEqual(firstLaunch.startupCoolingPreset, .builtIn(.performance))

        // Switching the editor or mode during the day leaves Startup preset untouched.
        firstLaunch.selectCoolingCurvePreset(.builtIn(.silent), enableControl: false)
        firstLaunch.setAutomatic()
        XCTAssertEqual(firstLaunch.curveCoolingPreset, .builtIn(.silent))
        XCTAssertEqual(firstLaunch.startupCoolingPreset, .builtIn(.performance))

        // Next launch applies Performance again even though Silent was last selected.
        var secondLaunchApplied: [CoolingPresetID] = []
        let secondLaunch = makeController(defaults: defaults, onApply: { secondLaunchApplied.append($0) })
        XCTAssertEqual(secondLaunch.curveCoolingPreset, .builtIn(.silent))
        XCTAssertEqual(secondLaunch.startupCoolingPreset, .builtIn(.performance))
        secondLaunch.beginStartupPresetApplication()
        XCTAssertEqual(secondLaunchApplied, [.builtIn(.performance)])
    }

    @MainActor
    func testUserModeOrSettingChangeCancelsPendingStartupPreset() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var helperStatus = FanBarServiceStatus.notRegistered
        var applied: [CoolingPresetID] = []
        let controller = makeController(
            defaults: defaults,
            helperStatus: { helperStatus },
            onApply: { applied.append($0) }
        )

        controller.beginStartupPresetApplication()
        controller.setStartupCoolingPreset(nil)
        helperStatus = .enabled
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)
        XCTAssertNil(controller.startupCoolingPreset)

        // Setting a missing custom preset normalizes to nil.
        controller.setStartupCoolingPreset(.custom(UUID()))
        XCTAssertNil(controller.startupCoolingPreset)

        // Manual mode action before helper becomes ready also cancels pending startup preset.
        StartupPresetPreferences.save(.builtIn(.silent), defaults: defaults)
        helperStatus = .notRegistered
        let second = makeController(
            defaults: defaults,
            helperStatus: { helperStatus },
            onApply: { applied.append($0) }
        )
        second.beginStartupPresetApplication()
        second.setAutomatic()
        helperStatus = .enabled
        second.refresh()
        XCTAssertTrue(applied.isEmpty)
    }

    @MainActor
    func testDeletingCustomStartupPresetResetsPreferenceAndCancelsPending() throws {
        let defaults = try makeTemporaryDefaults()
        var helperStatus = FanBarServiceStatus.requiresApproval
        var applied: [CoolingPresetID] = []
        let controller = makeController(
            defaults: defaults,
            helperStatus: { helperStatus },
            onApply: { applied.append($0) }
        )
        let night = try XCTUnwrap(controller.createCustomPreset(name: "Night", symbol: .moon, copying: .builtIn(.silent)))
        let gaming = try XCTUnwrap(controller.createCustomPreset(name: "Gaming", symbol: .gamecontroller, copying: .builtIn(.extreme)))
        controller.setStartupCoolingPreset(night)
        controller.beginStartupPresetApplication()

        // Deleting an unrelated custom preset keeps the startup preset.
        controller.deleteCustomPreset(gaming)
        XCTAssertEqual(controller.startupCoolingPreset, night)

        // Deleting the chosen startup preset clears preference and cancels pending launch apply.
        controller.deleteCustomPreset(night)
        XCTAssertNil(controller.startupCoolingPreset)
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))

        helperStatus = .enabled
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)

        // Launching with a dangling custom preset UUID clears it back to nil.
        StartupPresetPreferences.save(.custom(UUID()), defaults: defaults)
        let relaunched = makeController(defaults: defaults, onApply: { applied.append($0) })
        XCTAssertNil(relaunched.startupCoolingPreset)
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))
        relaunched.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)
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
        let controller = makeController(defaults: defaults)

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
