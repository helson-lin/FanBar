import FanBarShared
import XCTest
@testable import FanBar

final class MenuBarThermalResourceTests: XCTestCase {
    private var savedLanguage: Any?
    private var defaults = UserDefaults.standard

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "MenuBarThermalResourceTests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        try super.tearDownWithError()
    }

    func testThermalFixtureInitializerKeepsExplicitSampleValues() {
        let thermal = MenuBarThermalResources(
            cpuCelsius: 67,
            averageFanRPM: 1200,
            temperatureHistory: [0.5],
            fanHistory: [0.3]
        )
        XCTAssertEqual(thermal.cpuCelsius, 67)
        XCTAssertEqual(thermal.averageFanRPM, 1200)
        XCTAssertEqual(thermal.temperatureHistory, [0.5])
        XCTAssertEqual(thermal.fanHistory, [0.3])
    }

    func testThermalResourcesUseTemperatureUnitsAndLiveTrendsInTheSharedStyles() {
        var thermal = MenuBarThermalResources()
        let fan = FanReading(index: 0, minimumRPM: 1_000, currentRPM: 3_000, maximumRPM: 6_000, isManual: false)
        thermal.record(thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 50, gpuCelsius: nil, cpuHottestCelsius: 65), fans: [fan])
        let snapshot = MenuBarResourceSnapshot(thermal: thermal, temperatureUnit: .fahrenheit)
        let temperature = MenuBarResourceItemContent.make(.cpuTemperature, snapshot: snapshot, style: .sparkline)
        let fanSpeed = MenuBarResourceItemContent.make(.fanSpeed, snapshot: snapshot, style: .sparkline)

        XCTAssertEqual(temperature.title, "149°")
        XCTAssertEqual(temperature.accessibilityTitle, "CPU highest temperature, 149°F")
        XCTAssertEqual(temperature.sparklineSamples, [65.0 / 120])
        XCTAssertEqual(fanSpeed.title, "3,000")
        XCTAssertEqual(fanSpeed.accessibilityTitle, "Fan speed, 3,000 RPM")
        XCTAssertEqual(fanSpeed.sparklineSamples, [0.5])
    }

    func testThermalTrendsResetAcrossGapsAndRespectTheSampleLimit() {
        var thermal = MenuBarThermalResources()
        let start = Date(timeIntervalSince1970: 1_000)
        let fan = FanReading(index: 0, minimumRPM: 1_000, currentRPM: 4_000, maximumRPM: 5_000, isManual: false)
        for tick in 0...MenuBarResourceSnapshot.historySampleCount {
            let sample = ThermalReading(
                sampledAt: start.addingTimeInterval(Double(tick * 2)), cpuCelsius: nil,
                gpuCelsius: nil, cpuHottestCelsius: 72
            )
            thermal.record(thermal: sample, fans: [fan])
        }
        XCTAssertEqual(thermal.temperatureHistory.count, MenuBarResourceSnapshot.historySampleCount)
        XCTAssertEqual(thermal.fanHistory.count, MenuBarResourceSnapshot.historySampleCount)

        let afterPause = ThermalReading(
            sampledAt: start.addingTimeInterval(Double(MenuBarResourceSnapshot.historySampleCount * 2) + 12),
            cpuCelsius: nil, gpuCelsius: nil, cpuHottestCelsius: 72
        )
        thermal.record(thermal: afterPause, fans: [fan])
        XCTAssertEqual(thermal.temperatureHistory.count, MenuBarResourceSnapshot.historySampleCount)
        XCTAssertEqual(thermal.fanHistory.count, MenuBarResourceSnapshot.historySampleCount)

        let afterWake = ThermalReading(
            sampledAt: start.addingTimeInterval(600), cpuCelsius: nil, gpuCelsius: nil, cpuHottestCelsius: 60
        )
        thermal.record(thermal: afterWake, fans: [])
        XCTAssertEqual(thermal.temperatureHistory, [0.5])
        XCTAssertTrue(thermal.fanHistory.isEmpty)
        XCTAssertEqual(MenuBarResourceSnapshot(thermal: thermal).valueText(for: .fanSpeed, compact: false), "—")
    }

    func testFittedSymbolRectRejectsZeroOrNonFiniteSizesAndCentersValidSymbols() {
        XCTAssertNil(MenuBarResource.fittedSymbolRect(for: .zero))
        XCTAssertNil(MenuBarResource.fittedSymbolRect(for: NSSize(width: -1, height: 10)))
        XCTAssertNil(MenuBarResource.fittedSymbolRect(for: NSSize(width: CGFloat.nan, height: 10)))
        XCTAssertNil(MenuBarResource.fittedSymbolRect(for: NSSize(width: CGFloat.infinity, height: 10)))
        XCTAssertEqual(
            MenuBarResource.fittedSymbolRect(for: NSSize(width: 26, height: 13)),
            NSRect(x: 0.5, y: 3.75, width: 13, height: 6.5)
        )
    }

    func testLegacyThermalModesMigrateToResourceSwitchesWithoutChangingSharedPreferences() {
        let modes: [(String, Set<MenuBarResource>)] = [
            ("iconOnly", []),
            ("cpuTemperature", [.cpuTemperature]),
            ("fanSpeed", [.fanSpeed]),
            ("temperatureAndFanSpeed", [.cpuTemperature, .fanSpeed]),
            ("temperatureOverFanSpeed", [.cpuTemperature, .fanSpeed]),
        ]
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(MenuBarResourceStyle.sparkline.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        for (rawMode, enabled) in modes {
            defaults.set(rawMode, forKey: MenuBarDisplayMode.preferenceKey)
            let thermalResources: [MenuBarResource] = [.cpuTemperature, .fanSpeed]
            for resource in thermalResources {
                defaults.removeObject(forKey: resource.preferenceKey)
            }
            XCTAssertEqual(preferences.fanItemDisplayMode().rawValue, rawMode)

            preferences.persistMigrationIfNeeded()
            XCTAssertEqual(Set(thermalResources.filter { preferences.isEnabled($0) }), enabled)
            XCTAssertEqual(preferences.fanItemDisplayMode(), .iconOnly)
            XCTAssertEqual(defaults.string(forKey: MenuBarDisplayMode.preferenceKey), rawMode)
            XCTAssertEqual(preferences.arrangement(), .merged)
            XCTAssertEqual(preferences.style(.cpuTemperature), .sparkline)
            XCTAssertEqual(preferences.style(.fanSpeed), .sparkline)
        }
    }

    func testAnExplicitlyDisabledThermalResourceStaysOffWhenMigrationRunsAgain() {
        defaults.set("temperatureOverFanSpeed", forKey: MenuBarDisplayMode.preferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        preferences.persistMigrationIfNeeded()
        defaults.set(false, forKey: MenuBarResource.cpuTemperature.preferenceKey)

        preferences.persistMigrationIfNeeded()
        XCTAssertFalse(preferences.isEnabled(.cpuTemperature))
        XCTAssertTrue(preferences.isEnabled(.fanSpeed))
        XCTAssertEqual(preferences.fanItemDisplayMode(), .iconOnly)
    }

    @MainActor
    func testMergedLayoutDrawsThermalReadingsInTheSharedStyle() throws {
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        defaults.set(true, forKey: MenuBarResource.cpuTemperature.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.fanSpeed.preferenceKey)
        defaults.set(MenuBarResourceStyle.stacked.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        var thermal = MenuBarThermalResources()
        thermal.record(
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 50, gpuCelsius: nil, cpuHottestCelsius: 62),
            fans: [FanReading(index: 0, minimumRPM: 1_000, currentRPM: 2_000, maximumRPM: 6_000, isManual: false)]
        )
        let snapshot = MenuBarResourceSnapshot(thermal: thermal)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: .iconOnly, reading: nil)
        let merged = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly, composition: composition, isManual: false, snapshot: snapshot, preferences: preferences
        ))
        XCTAssertEqual(merged.items.map(\.resource), [.cpuTemperature, .fanSpeed])
        XCTAssertEqual(merged.items.map(\.style), [.stacked, .stacked])
        XCTAssertEqual(merged.items.map(\.valueText), ["62°", "2,000"])
    }

    @MainActor
    func testLabelStyleUsesCompactThermalLabelsAndOmitsRedundantFanUnit() {
        var thermal = MenuBarThermalResources()
        thermal.record(
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 50, gpuCelsius: nil, cpuHottestCelsius: 65),
            fans: [FanReading(index: 0, minimumRPM: 1_000, currentRPM: 2_000, maximumRPM: 6_000, isManual: false)]
        )
        let snapshot = MenuBarResourceSnapshot(thermal: thermal, temperatureUnit: .celsius)

        let englishTemp = MenuBarResourceItemContent.make(.cpuTemperature, snapshot: snapshot, style: .label)
        let englishFan = MenuBarResourceItemContent.make(.fanSpeed, snapshot: snapshot, style: .label)
        XCTAssertEqual(englishTemp.title, "TEMP 65°C")
        XCTAssertEqual(englishTemp.slotBudgetValueText, "99°C")
        XCTAssertEqual(englishFan.title, "FAN 2,000")
        XCTAssertEqual(englishFan.widestTitle, "FAN 99,999")
        XCTAssertEqual(englishFan.slotBudgetValueText, "9,999")
        XCTAssertEqual(englishFan.accessibilityTitle, "Fan speed, 2,000 RPM")

        let iconFan = MenuBarResourceItemContent.make(.fanSpeed, snapshot: snapshot, style: .icon)
        XCTAssertEqual(iconFan.title, "2,000")
        XCTAssertEqual(iconFan.widestTitle, "99,999")
        XCTAssertEqual(iconFan.slotBudgetValueText, "9,999")
        XCTAssertEqual(iconFan.accessibilityTitle, "Fan speed, 2,000 RPM")
        XCTAssertLessThan(
            MenuBarResourceRenderer.slotWidth(for: .fanSpeed, style: .icon),
            MenuBarResourceRenderer.slotWidth(for: .cpu, style: .icon) + 12
        )

        UserDefaults.standard.set(FanBarLanguage.chinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        let chineseTemp = MenuBarResourceItemContent.make(.cpuTemperature, snapshot: snapshot, style: .label)
        let chineseFan = MenuBarResourceItemContent.make(.fanSpeed, snapshot: snapshot, style: .label)
        XCTAssertEqual(chineseTemp.title, "温度 65°C")
        XCTAssertEqual(chineseFan.title, "风扇 2,000")

        UserDefaults.standard.set(FanBarLanguage.french.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(MenuBarResource.cpuTemperature.label, "TEMP")
        XCTAssertEqual(MenuBarResource.fanSpeed.label, "VENT")

        UserDefaults.standard.set(FanBarLanguage.russian.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(MenuBarResource.cpuTemperature.label, "Темп.")
        XCTAssertEqual(MenuBarResource.fanSpeed.label, "Вент.")

        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        var hotThermal = MenuBarThermalResources()
        hotThermal.record(
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 90, gpuCelsius: nil, cpuHottestCelsius: 105),
            fans: []
        )
        let hotSnapshot = MenuBarResourceSnapshot(thermal: hotThermal, temperatureUnit: .celsius)
        let hotTemp = MenuBarResourceItemContent.make(.cpuTemperature, snapshot: hotSnapshot, style: .label)
        XCTAssertEqual(hotTemp.slotBudgetValueText, "150°C")
        XCTAssertGreaterThan(
            MenuBarResourceRenderer.slotWidth(for: hotTemp),
            MenuBarResourceRenderer.slotWidth(for: englishTemp)
        )
    }

    func testExternalDriveSlotBudgetUsesTwoDigitsUntilTheReadingNeedsThree() {
        var snapshot = MenuBarResourceSnapshot(temperatureUnit: .celsius)
        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(41), history: [0.3])
        let everyday = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .label)
        XCTAssertEqual(everyday.slotBudgetValueText, "99°C")
        XCTAssertEqual(everyday.widestTitle, "SSD -101°C")

        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(105), history: [0.8])
        let hot = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .label)
        XCTAssertEqual(hot.slotBudgetValueText, "150°C")

        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(-15), history: [])
        let cold = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .label)
        XCTAssertEqual(cold.slotBudgetValueText, "-101°C")

        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .failed)
        let missing = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .label)
        XCTAssertEqual(missing.slotBudgetValueText, "99°C")
        XCTAssertEqual(missing.valueText, "—")
    }
}
