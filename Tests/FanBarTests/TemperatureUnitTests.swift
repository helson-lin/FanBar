import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

final class TemperatureUnitTests: XCTestCase {
    private var savedLanguage: Any?
    private var savedUnit: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        savedUnit = UserDefaults.standard.object(forKey: FanBarTemperatureUnit.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarTemperatureUnit.celsius.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        if let savedUnit {
            UserDefaults.standard.set(savedUnit, forKey: FanBarTemperatureUnit.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarTemperatureUnit.preferenceKey)
        }
        try super.tearDownWithError()
    }

    // MARK: - Conversions

    func testAbsoluteAndDeltaConversionsMatchPhysics() {
        XCTAssertEqual(FanBarTemperatureUnit.celsius.value(fromCelsius: 65), 65, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.celsius.celsius(fromValue: 65), 65, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.celsius.delta(fromCelsius: 2), 2, accuracy: 0.0001)

        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.value(fromCelsius: 0), 32, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.value(fromCelsius: 30), 86, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.value(fromCelsius: 65), 149, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.value(fromCelsius: 90), 194, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.value(fromCelsius: 100), 212, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.value(fromCelsius: 105), 221, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.celsius(fromValue: 194), 90, accuracy: 0.0001)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.celsius(fromValue: 212), 100, accuracy: 0.0001)

        // Cooling buffer / hysteresis is a delta, never offset by 32 °F.
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: 0), 0)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: 1), 2)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: 2), 4)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: 3), 5)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: 4), 7)
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: 5), 9)
    }

    func testWholeCelsiusStepsRemainStrictlyMonotonicInFahrenheit() {
        for range in [30...100, 60...105] {
            var previous = Int.min
            for celsius in range {
                let displayed = FanBarTemperatureUnit.fahrenheit.roundedDegrees(fromCelsius: Double(celsius))
                XCTAssertGreaterThan(displayed, previous, "stepper stalled at \(celsius) °C")
                previous = displayed
            }
        }
        var previousDelta = Int.min
        for delta in 0...5 {
            let displayed = FanBarTemperatureUnit.fahrenheit.roundedDelta(fromCelsius: Double(delta))
            XCTAssertGreaterThan(displayed, previousDelta, "buffer stepper stalled at \(delta) °C")
            previousDelta = displayed
        }
    }

    // MARK: - System locale & OS branch resolution

    func testSystemUnitFollowsLocaleAndTemperatureOverrideOnMacOS13AndLater() {
        let macOS13 = OperatingSystemVersion(majorVersion: 13, minorVersion: 0, patchVersion: 0)
        XCTAssertEqual(FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_US"), on: macOS13), .fahrenheit)
        XCTAssertEqual(FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_US@mu=celsius"), on: macOS13), .celsius)
        XCTAssertEqual(FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_GB"), on: macOS13), .celsius)
        XCTAssertEqual(FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_GB@mu=fahrenhe"), on: macOS13), .fahrenheit)
        XCTAssertEqual(FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "zh_CN"), on: macOS13), .celsius)
        XCTAssertEqual(FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "ja_JP"), on: macOS13), .celsius)
    }

    func testSystemUnitFallsBackToAppleTemperatureUnitAndFormatterOnMacOS11And12() {
        for major in [11, 12] {
            let os = OperatingSystemVersion(majorVersion: major, minorVersion: 0, patchVersion: 0)
            XCTAssertEqual(
                FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "zh_CN"), appleTemperatureUnit: "Fahrenheit", on: os),
                .fahrenheit
            )
            XCTAssertEqual(
                FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_US"), appleTemperatureUnit: "Celsius", on: os),
                .celsius
            )
            XCTAssertEqual(
                FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_US"), appleTemperatureUnit: nil, on: os),
                .fahrenheit
            )
            XCTAssertEqual(
                FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "zh_CN"), appleTemperatureUnit: nil, on: os),
                .celsius
            )
            XCTAssertEqual(
                FanBarTemperatureUnit.systemUnit(for: Locale(identifier: "en_GB"), appleTemperatureUnit: nil, on: os),
                .celsius
            )
        }
    }

    func testPreferenceResolutionOverridesOrFollowsSystemLocale() throws {
        let suite = "TemperatureUnitTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let usLocale = Locale(identifier: "en_US")
        let cnLocale = Locale(identifier: "zh_CN")

        // Unset defaults to Automatic (.system).
        XCTAssertEqual(FanBarTemperatureUnit.current(defaults: defaults, locale: usLocale), .fahrenheit)
        XCTAssertEqual(FanBarTemperatureUnit.current(defaults: defaults, locale: cnLocale), .celsius)

        // Explicit selections ignore the system locale.
        defaults.set(FanBarTemperatureUnit.celsius.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
        XCTAssertEqual(FanBarTemperatureUnit.current(defaults: defaults, locale: usLocale), .celsius)

        defaults.set(FanBarTemperatureUnit.fahrenheit.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
        XCTAssertEqual(FanBarTemperatureUnit.current(defaults: defaults, locale: cnLocale), .fahrenheit)

        // Corrupted or unknown stored values fall back to Automatic.
        defaults.set("kelvin", forKey: FanBarTemperatureUnit.preferenceKey)
        XCTAssertEqual(FanBarTemperatureUnit.current(defaults: defaults, locale: usLocale), .fahrenheit)
        XCTAssertEqual(FanBarTemperatureUnit.current(defaults: defaults, locale: cnLocale), .celsius)
    }

    // MARK: - Formatting

    func testFormattingRespectsUnitAndRussianSpacing() {
        XCTAssertEqual(FanBarTemperatureUnit.celsius.formatCompact(celsius: 65.4), "65°")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatCompact(celsius: 65), "149°")

        XCTAssertEqual(FanBarTemperatureUnit.celsius.formatWhole(celsius: 90, language: .english), "90°C")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatWhole(celsius: 90, language: .english), "194°F")
        XCTAssertEqual(FanBarTemperatureUnit.celsius.formatWhole(celsius: 90, language: .russian), "90 °C")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatWhole(celsius: 90, language: .russian), "194 °F")

        XCTAssertEqual(FanBarTemperatureUnit.celsius.formatDelta(celsius: 2, language: .english), "2°C")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatDelta(celsius: 2, language: .english), "4°F")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatDelta(celsius: 2, language: .russian), "4 °F")

        XCTAssertEqual(FanBarTemperatureUnit.celsius.formatOneDecimal(celsius: 58.8), "58.8 °C")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatOneDecimal(celsius: 58.8), "137.8 °F")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.formatOneDecimal(celsius: 0), "32.0 °F")

        XCTAssertEqual(FanBarTemperatureUnit.system.title, "Automatic")
        XCTAssertEqual(FanBarTemperatureUnit.celsius.title, "Celsius (°C)")
        XCTAssertEqual(FanBarTemperatureUnit.fahrenheit.title, "Fahrenheit (°F)")
    }

    func testCurveAxisScaleProducesRoundTicksInEachUnit() {
        let celsiusTicks = FanCurveAxisScale.ticks(for: .celsius)
        XCTAssertEqual(celsiusTicks.map(\.label), ["30°C", "40°C", "50°C", "60°C", "70°C", "80°C", "90°C", "100°C"])
        XCTAssertEqual(celsiusTicks.first?.celsius, FanCurveProfile.minimumCelsius)
        XCTAssertEqual(celsiusTicks.last?.celsius, FanCurveProfile.maximumCelsius)

        let fahrenheitTicks = FanCurveAxisScale.ticks(for: .fahrenheit)
        XCTAssertEqual(fahrenheitTicks.map(\.label), ["100°F", "120°F", "140°F", "160°F", "180°F", "200°F"])
        XCTAssertTrue(fahrenheitTicks.allSatisfy {
            $0.celsius > FanCurveProfile.minimumCelsius && $0.celsius < FanCurveProfile.maximumCelsius
        })
        XCTAssertEqual(fahrenheitTicks[2].celsius, 60, accuracy: 0.0001)
    }

    func testCurveDisplayHelpersFormatBothUnits() {
        XCTAssertEqual(FanCurveDisplayFormatting.pointSummary(celsius: 65, fraction: 0.5, unit: .celsius), "65°C · 50%")
        XCTAssertEqual(FanCurveDisplayFormatting.pointSummary(celsius: 65, fraction: 0.5, unit: .fahrenheit), "149°F · 50%")
        XCTAssertEqual(
            FanCurveDisplayFormatting.pointAccessibilityValue(celsius: 65, fraction: 0.5, unit: .fahrenheit),
            "149°F, 50%"
        )
        XCTAssertEqual(
            FanCurveDisplayFormatting.currentMarkerLabel(celsius: 65, fraction: 0.5, summary: nil, unit: .fahrenheit),
            "Now 149°F → 50%"
        )
        XCTAssertEqual(
            FanCurveDisplayFormatting.currentMarkerLabel(
                celsius: 65, fraction: 0.5, summary: "2,400 RPM", unit: .fahrenheit
            ),
            "Now 149°F → 2,400 RPM"
        )
        XCTAssertEqual(FanCurveDisplayFormatting.alertLineLabel(thresholdCelsius: 90, unit: .celsius), "Alert 90°")
        XCTAssertEqual(FanCurveDisplayFormatting.alertLineLabel(thresholdCelsius: 90, unit: .fahrenheit), "Alert 194°")
        XCTAssertEqual(
            FanCurveDisplayFormatting.advancedSummary(hysteresisCelsius: 2, maxFractionStep: 0.05, unit: .celsius),
            "Buffer 2°C · Step 5%"
        )
        XCTAssertEqual(
            FanCurveDisplayFormatting.advancedSummary(hysteresisCelsius: 2, maxFractionStep: 0.05, unit: .fahrenheit),
            "Buffer 4°F · Step 5%"
        )
        XCTAssertEqual(
            FanCurveDisplayFormatting.curveStatusMessage(
                presetTitle: "Balanced", temperatureCelsius: 65, fraction: 0.5, unit: .fahrenheit
            ),
            "Balanced: 149°F · 50%"
        )
    }

    func testAlertDisplayHelpersFormatBothUnits() {
        XCTAssertEqual(
            ThermalAlertFormatting.thresholdHelp(unit: .fahrenheit),
            "Default 194°F. The panel and the curve's alert line use the same value."
        )
        XCTAssertEqual(
            ThermalAlertFormatting.notificationBody(
                alerts: [
                    ThermalAlert(sensor: .cpu, temperatureCelsius: 92),
                    ThermalAlert(sensor: .gpu, temperatureCelsius: 95)
                ],
                thresholdCelsius: 90,
                unit: .fahrenheit
            ),
            "CPU 198°F, GPU 203°F reached the high-temperature threshold of 194°F. Check the current workload and cooling."
        )

        let focus = ThermalFocus(part: .cpu, celsius: 92)
        let savedThreshold = UserDefaults.standard.object(forKey: ThermalAlertSettings.thresholdKey)
        UserDefaults.standard.set(90.0, forKey: ThermalAlertSettings.thresholdKey)
        defer {
            if let savedThreshold {
                UserDefaults.standard.set(savedThreshold, forKey: ThermalAlertSettings.thresholdKey)
            } else {
                UserDefaults.standard.removeObject(forKey: ThermalAlertSettings.thresholdKey)
            }
        }
        XCTAssertEqual(
            ThermalAlertFormatting.overheatDetail(for: focus, mode: .automatic, unit: .fahrenheit),
            "CPU average is at 198°, past its 194° limit. macOS is in control and may be throttling."
        )
        XCTAssertEqual(
            ThermalAlertFormatting.overheatDetail(for: focus, mode: .fixed(3_500), unit: .fahrenheit),
            "CPU average is at 198°, past its 194° limit."
        )
    }

    func testThermalReadingSummaryFormatsInSelectedUnit() {
        let reading = ThermalReading(sampledAt: Date(), cpuCelsius: 62, gpuCelsius: nil, cpuHottestCelsius: 74)
        XCTAssertEqual(reading.cpuTemperatureSummary(in: .celsius), "CPU average 62°C · highest 74°C")
        XCTAssertEqual(reading.cpuTemperatureSummary(in: .fahrenheit), "CPU average 144°F · highest 165°F")

        let partial = ThermalReading(sampledAt: Date(), cpuCelsius: 62, gpuCelsius: nil)
        XCTAssertEqual(partial.cpuTemperatureSummary(in: .fahrenheit), "CPU average 144°F · highest —")
    }

    // MARK: - Live controller & UI refresh

    @MainActor
    func testRefreshDisplayPreferencesRepublishesWidgetSnapshotImmediately() throws {
        let container = FileManager.default.temporaryDirectory
            .appendingPathComponent("TemperatureUnitWidget-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: container) }

        let source = FakeFanReadingSource(cpuCelsius: 65)
        let controller = FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .directory(container),
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
        XCTAssertEqual(FanBarWidgetSnapshot.load(containerDirectory: container)?.temperatureUnit, .celsius)

        UserDefaults.standard.set(FanBarTemperatureUnit.fahrenheit.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
        controller.refreshDisplayPreferences()

        let updated = try XCTUnwrap(FanBarWidgetSnapshot.load(containerDirectory: container))
        XCTAssertEqual(updated.temperatureUnit, .fahrenheit)
        XCTAssertEqual(updated.cpuCelsius, 65)
    }

    @MainActor
    func testViewsRepaintWhenTemperatureUnitChanges() throws {
        let source = FakeFanReadingSource(cpuCelsius: 65)
        let controller = FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
        let sample = ThermalReading(
            sampledAt: Date(), cpuCelsius: 65, gpuCelsius: 60, ssdCelsius: 42, cpuHottestCelsius: 70
        )
        let cases: [(String, () -> AnyView)] = [
            ("curve-editor", { AnyView(FanCurveEditorView(controller: controller)) }),
            ("chart", { AnyView(TemperatureChart(samples: [sample], range: .constant(.tenMinutes), alertThreshold: 90)) }),
            ("menu", { AnyView(FanMenu(controller: controller)) }),
            ("menu-bar-label", { AnyView(MenuBarStatusLabel(controller: controller, displayMode: .cpuTemperature)) })
        ]
        for (name, make) in cases {
            UserDefaults.standard.set(FanBarTemperatureUnit.celsius.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
            let host = NSHostingView(rootView: make().frame(width: 560, height: 640, alignment: .topLeading))
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 640),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            let referenceWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 640),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.contentView = host
            window.orderFront(nil)
            referenceWindow.orderBack(nil)
            defer {
                window.orderOut(nil)
                referenceWindow.orderOut(nil)
                window.contentView = nil
                referenceWindow.contentView = nil
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
            host.layoutSubtreeIfNeeded()

            UserDefaults.standard.set(
                FanBarTemperatureUnit.fahrenheit.rawValue,
                forKey: FanBarTemperatureUnit.preferenceKey
            )
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            host.layoutSubtreeIfNeeded()
            let actual = try snapshot(host)

            let fresh = NSHostingView(rootView: make().frame(width: 560, height: 640, alignment: .topLeading))
            fresh.frame = host.frame
            referenceWindow.contentView = fresh
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            fresh.layoutSubtreeIfNeeded()
            let expected = try snapshot(fresh)
            referenceWindow.contentView = nil

            if actual != expected {
                let difference = try LanguageRefreshRendering.difference(actual, expected)
                XCTAssertLessThan(difference, 0.03, "\(name) retained stale Celsius text after switching to Fahrenheit")
            }
        }
    }

    @MainActor
    private func snapshot(_ view: NSView) throws -> Data {
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }
}
