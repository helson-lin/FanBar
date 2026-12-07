import FanBarShared
import Foundation
import XCTest
@testable import FanBar

final class StartupPresetLifecycleTests: XCTestCase {
    private struct HelperMigrationTestError: Error {}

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

    @MainActor
    func testControllerAppliesStartupPresetOnceAndDoesNotReapplyAfterSwitchingToAutomatic() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var applied: [CoolingPresetID] = []
        var automaticRestores = 0
        let controller = StartupPresetTestFixture.makeController(
            defaults: defaults,
            onApply: { applied.append($0) },
            onRestoreAutomatic: { automaticRestores += 1 }
        )

        XCTAssertEqual(controller.startupCoolingPreset, .builtIn(.performance))
        XCTAssertTrue(applied.isEmpty)

        controller.beginStartupPresetApplication()
        XCTAssertEqual(applied, [.builtIn(.performance)])

        // Repeated launches/ticks and returning to Automatic never re-trigger.
        controller.beginStartupPresetApplication()
        controller.refresh()
        controller.setAutomatic()
        controller.refresh()
        XCTAssertEqual(automaticRestores, 1)
        XCTAssertEqual(applied, [.builtIn(.performance)])
        XCTAssertEqual(controller.startupCoolingPreset, .builtIn(.performance))
    }

    @MainActor
    func testControllerDoesNotApplyOrShowFailureBannerWhenHelperIsUnavailableAtLaunch() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.extreme), defaults: defaults)
        var helperStatus = FanBarServiceStatus.requiresApproval
        var applied: [CoolingPresetID] = []
        let controller = StartupPresetTestFixture.makeController(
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

        let source = StartupPresetTestFixture.ConfigurableReadingSource(
            readings: [],
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 52, gpuCelsius: 48, ssdCelsius: nil)
        )
        var applied: [CoolingPresetID] = []
        let controller = StartupPresetTestFixture.makeController(
            defaults: defaults,
            source: source,
            onApply: { applied.append($0) }
        )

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
        let firstLaunch = StartupPresetTestFixture.makeController(
            defaults: defaults,
            onApply: { firstLaunchApplied.append($0) }
        )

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
        let secondLaunch = StartupPresetTestFixture.makeController(
            defaults: defaults,
            onApply: { secondLaunchApplied.append($0) }
        )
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
        let controller = StartupPresetTestFixture.makeController(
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
        let second = StartupPresetTestFixture.makeController(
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
        let controller = StartupPresetTestFixture.makeController(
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
        let relaunched = StartupPresetTestFixture.makeController(defaults: defaults, onApply: { applied.append($0) })
        XCTAssertNil(relaunched.startupCoolingPreset)
        XCTAssertNil(defaults.object(forKey: StartupPresetPreferences.preferenceKey))
        relaunched.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)
    }

    @MainActor
    func testFailedHelperMigrationCancelsStartupPresetAndKeepsFailureMessage() async throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var applied: [CoolingPresetID] = []
        let controller = StartupPresetTestFixture.makeController(
            defaults: defaults,
            onApply: { applied.append($0) }
        )

        await controller.runHelperMigration {
            controller.beginStartupPresetApplication()
            XCTAssertTrue(applied.isEmpty)
            throw HelperMigrationTestError()
        }

        XCTAssertTrue(applied.isEmpty)
        XCTAssertEqual(
            controller.message,
            fanBarText("控制服务更新失败，请重新打开 FanBar", "Control service update failed; reopen FanBar")
        )
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)
    }

    @MainActor
    func testHelperMigrationRequiringApprovalDefersStartupPresetUntilApproved() async throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var helperStatus = FanBarServiceStatus.enabled
        var applied: [CoolingPresetID] = []
        let controller = StartupPresetTestFixture.makeController(
            defaults: defaults,
            helperStatus: { helperStatus },
            onApply: { applied.append($0) }
        )

        await controller.runHelperMigration {
            controller.beginStartupPresetApplication()
            helperStatus = .requiresApproval
        }

        XCTAssertEqual(controller.helperState, .requiresApproval)
        XCTAssertTrue(applied.isEmpty)

        helperStatus = .enabled
        controller.refresh()
        XCTAssertEqual(applied, [.builtIn(.performance)])
    }

    @MainActor
    func testStartupPresetIgnoresStaleTemperatureHistoryWhenLiveReadingIsMissing() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var helperStatus = FanBarServiceStatus.requiresApproval
        let source = StartupPresetTestFixture.ConfigurableReadingSource(
            readings: FakeFanReadingSource().readings,
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 55, gpuCelsius: 49, ssdCelsius: 40)
        )
        var applied: [CoolingPresetID] = []
        let controller = StartupPresetTestFixture.makeController(
            defaults: defaults,
            source: source,
            helperStatus: { helperStatus },
            onApply: { applied.append($0) }
        )

        XCTAssertFalse(controller.temperatureHistory.isEmpty)
        controller.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)

        // Live sensor drops to all-nil while temperatureHistory still retains the earlier sample.
        source.thermal = ThermalReading(sampledAt: Date(), cpuCelsius: nil, gpuCelsius: nil, ssdCelsius: nil)
        helperStatus = .enabled
        controller.refresh()
        XCTAssertFalse(controller.temperatureHistory.isEmpty)
        XCTAssertTrue(applied.isEmpty)

        // Once a fresh live reading returns, startup preset applies once.
        source.thermal = ThermalReading(sampledAt: Date(), cpuCelsius: 54, gpuCelsius: 48, ssdCelsius: 40)
        controller.refresh()
        XCTAssertEqual(applied, [.builtIn(.performance)])
    }

    @MainActor
    func testControllerDoesNotApplyExpiredStartupPresetAfterLaunchWindow() throws {
        let defaults = try makeTemporaryDefaults()
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)
        var helperStatus = FanBarServiceStatus.requiresApproval
        var currentTime = Date(timeIntervalSince1970: 1_700_000_000)
        var applied: [CoolingPresetID] = []
        let controller = StartupPresetTestFixture.makeController(
            defaults: defaults,
            helperStatus: { helperStatus },
            now: { currentTime },
            onApply: { applied.append($0) }
        )

        controller.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)

        currentTime = currentTime.addingTimeInterval(StartupPresetCoordinator.launchWindow + 5)
        helperStatus = .enabled
        controller.refresh()
        XCTAssertTrue(applied.isEmpty)
    }

    @MainActor
    func testPersistedMissingFanModeKeyBlocksStartupPresetOnNextLaunch() throws {
        let defaults = try makeTemporaryDefaults()
        let historyDefaults = try makeTemporaryDefaults()
        let historyStore = CompatibilityControlHistoryStore(defaults: historyDefaults)
        StartupPresetPreferences.save(.builtIn(.performance), defaults: defaults)

        let probe = StartupPresetTestFixture.makeController(
            defaults: defaults,
            compatibilityHistoryStore: historyStore
        )
        let missingKeyHistory = CompatibilityControlHistory(
            device: probe.compatibilityDevice,
            manual: .unverified,
            curve: .requestFailed,
            manualFailure: nil,
            curveFailure: CompatibilityControlFailure(code: .modeKeyMissing),
            recordedAt: Date()
        )
        XCTAssertTrue(missingKeyHistory.indicatesMissingFanModeKey)
        historyStore.save(missingKeyHistory)

        var applied: [CoolingPresetID] = []
        let relaunched = StartupPresetTestFixture.makeController(
            defaults: defaults,
            compatibilityHistoryStore: historyStore,
            onApply: { applied.append($0) }
        )
        XCTAssertTrue(relaunched.manualControlUnsupported)
        relaunched.beginStartupPresetApplication()
        XCTAssertTrue(applied.isEmpty)

        let recoveredHistory = CompatibilityControlHistory(
            device: probe.compatibilityDevice,
            manual: .requestSucceeded,
            curve: .requestFailed,
            manualFailure: nil,
            curveFailure: CompatibilityControlFailure(code: .modeKeyMissing),
            recordedAt: Date()
        )
        XCTAssertFalse(recoveredHistory.indicatesMissingFanModeKey)
    }
}
