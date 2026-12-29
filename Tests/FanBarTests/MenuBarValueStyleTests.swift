import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

final class MenuBarValueStyleTests: XCTestCase {
    private var savedLanguage: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        try super.tearDownWithError()
    }

    func testValueStyleFormatsReadingsWithoutIconOrLabel() throws {
        let suite = try XCTUnwrap(UserDefaults(suiteName: "MenuBarValueStyleTests.\(UUID().uuidString)"))
        suite.set(MenuBarResourceStyle.value.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let preferences = MenuBarResourcePreferences(defaults: suite)
        XCTAssertEqual(preferences.unifiedStyle(), .value)
        XCTAssertEqual(preferences.style(.cpu), .value)

        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        let snapshot = MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: 26),
            thermal: MenuBarThermalResources(cpuCelsius: 62, averageFanRPM: 2_000)
        )
        let powerValue = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .value)
        XCTAssertEqual(powerValue.title, "26 W")
        XCTAssertEqual(powerValue.valueText, "26 W")
        XCTAssertEqual(powerValue.widestTitle, "500 W")
        XCTAssertEqual(powerValue.slotBudgetValueText, "99 W")
        XCTAssertFalse(powerValue.showsIcon)
        XCTAssertTrue(powerValue.sparklineSamples.isEmpty)
        XCTAssertEqual(powerValue.accessibilityTitle, "Power 26 watts")

        let cpuValue = MenuBarResourceItemContent.make(.cpu, snapshot: snapshot, style: .value)
        XCTAssertEqual(cpuValue.title, "24%")
        XCTAssertEqual(cpuValue.widestTitle, "100%")
        XCTAssertEqual(cpuValue.slotBudgetValueText, "99%")

        let tempValue = MenuBarResourceItemContent.make(.cpuTemperature, snapshot: snapshot, style: .value)
        XCTAssertEqual(tempValue.title, "62°C")

        let fanValue = MenuBarResourceItemContent.make(.fanSpeed, snapshot: snapshot, style: .value)
        XCTAssertEqual(fanValue.title, "2,000")
    }

    func testValueStyleSlotWidthIsNarrowerThanIconAndLabelForEveryResource() {
        for resource in MenuBarResource.allCases {
            let valueWidth = MenuBarResourceRenderer.slotWidth(for: resource, style: .value)
            let iconWidth = MenuBarResourceRenderer.slotWidth(for: resource, style: .icon)
            let labelWidth = MenuBarResourceRenderer.slotWidth(for: resource, style: .label)
            XCTAssertGreaterThan(valueWidth, 0, "\(resource)")
            XCTAssertLessThan(valueWidth, iconWidth, "\(resource)")
            XCTAssertLessThan(valueWidth, labelWidth, "\(resource)")
        }
    }

    func testValueStyleStackedRowOmitsLeadingLabelAndIcon() {
        var usage = SystemUsage()
        usage.cpuFraction = 0.42
        let snapshot = MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: 32),
            thermal: MenuBarThermalResources(cpuCelsius: 64, averageFanRPM: 1_800)
        )
        for resource in [MenuBarResource.cpu, .power, .cpuTemperature, .fanSpeed] {
            let valueContent = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: .value)
            let iconContent = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: .icon)
            let labelContent = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: .label)
            XCTAssertLessThan(
                MenuBarStackedPairRenderer.rowWidth(for: valueContent),
                MenuBarStackedPairRenderer.rowWidth(for: iconContent),
                "\(resource)"
            )
            XCTAssertLessThan(
                MenuBarStackedPairRenderer.rowWidth(for: valueContent),
                MenuBarStackedPairRenderer.rowWidth(for: labelContent),
                "\(resource)"
            )
        }
    }

    @MainActor
    func testStyleStripFitsWithinSettingsCardWidthAcrossAllLanguages() {
        let cardWidth = SettingsChrome.contentWidth - SettingsChrome.horizontalPadding * 2
        for language in FanBarLanguage.allCases {
            UserDefaults.standard.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            let host = NSHostingView(
                rootView: MenuBarResourceStyleStrip(
                    selectedStyle: .value,
                    onSelect: { _ in }
                )
                .frame(width: cardWidth)
            )
            host.layoutSubtreeIfNeeded()
            XCTAssertLessThanOrEqual(
                host.fittingSize.width,
                cardWidth + 1,
                "Style strip overflowed settings card in \(language.rawValue)"
            )
        }
    }
}
