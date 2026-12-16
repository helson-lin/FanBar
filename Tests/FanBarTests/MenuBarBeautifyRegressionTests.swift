import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

final class MenuBarBeautifyRegressionTests: XCTestCase {
    private var defaults = UserDefaults.standard
    private var savedLanguage: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "MenuBarBeautifyRegressionTests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        try super.tearDownWithError()
    }

    func testEnabledDefaultIconResourceIgnoresDisabledLegacyStyleOnUpgrade() {
        defaults.set(true, forKey: MenuBarResource.memory.preferenceKey)
        defaults.set(false, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set("label", forKey: MenuBarResource.cpu.stylePreferenceKey)

        let preferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertEqual(preferences.arrangement(), .separate)
        XCTAssertEqual(preferences.unifiedStyle(), .icon)
        XCTAssertEqual(preferences.style(.memory), .icon)
    }

    func testPersistedMigrationDoesNotDriftWhenTogglingSwitches() throws {
        // Upgraded user with CPU ("label") enabled and Memory ("icon") disabled.
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set("label", forKey: MenuBarResource.cpu.stylePreferenceKey)
        defaults.set("icon", forKey: MenuBarResource.memory.stylePreferenceKey)

        let upgraded = MenuBarResourcePreferences(defaults: defaults)
        upgraded.persistMigrationIfNeeded()
        defaults.set(false, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        XCTAssertEqual(upgraded.arrangement(), .separate)
        XCTAssertEqual(upgraded.unifiedStyle(), .label)

        // Fresh install defaults to Separate when enabling CPU for the first time.
        let freshDefaults = try XCTUnwrap(UserDefaults(suiteName: "Fresh.\(UUID().uuidString)"))
        let fresh = MenuBarResourcePreferences(defaults: freshDefaults)
        fresh.persistMigrationIfNeeded()
        freshDefaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        XCTAssertEqual(fresh.arrangement(), .separate)
        XCTAssertEqual(fresh.unifiedStyle(), .icon)
    }

    @MainActor
    func testTemplateImagesRasterizeOnBackgroundThreadWithoutMainActorTrap() throws {
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        let snapshot = makeFullSnapshot(cpu: 0.42, powerWatts: 34)
        let resourceImages = MenuBarResourceStyle.allCases.map { style in
            let item = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: style)
            return MenuBarResourceRenderer.renderResourceImage(item, fixedSlotWidth: true)
        }
        defaults.set(MenuBarResourceStyle.sparkline.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let composition = MenuBarStatusComposition.make(
            style: .fan,
            displayMode: .temperatureOverFanSpeed,
            reading: "58°\n1,900"
        )
        let mergedState = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .temperatureOverFanSpeed,
            composition: composition,
            isManual: false,
            snapshot: snapshot,
            preferences: MenuBarResourcePreferences(defaults: defaults)
        ))
        let mergedImage = MenuBarResourceRenderer.renderMergedTailImage(mergedState)

        let allImages = resourceImages + [mergedImage]
        let exp = expectation(description: "background rasterization")
        DispatchQueue.global(qos: .userInitiated).async {
            XCTAssertFalse(Thread.isMainThread)
            for image in allImages {
                let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
                XCTAssertNotNil(cgImage)
                XCTAssertGreaterThan(cgImage?.width ?? 0, 0)
                XCTAssertGreaterThan(cgImage?.height ?? 0, 0)
            }
            exp.fulfill()
        }
        wait(for: [exp], timeout: 5)
    }

    func testTransientPowerMissBridgesGraceWindowWithHonestDash() {
        let now = Date()
        let readings = [
            ThermalReading(sampledAt: now.addingTimeInterval(-24), cpuCelsius: 52, gpuCelsius: nil, systemWatts: 28),
            ThermalReading(sampledAt: now, cpuCelsius: 53, gpuCelsius: nil, systemWatts: nil),
        ]
        let bridged = MenuBarResourceSnapshot.make(
            usage: SystemUsage(),
            temperatureHistory: readings,
            cpuHistory: [],
            memoryHistory: [],
            gpuHistory: [],
            now: now
        )
        XCTAssertNil(bridged.power)
        XCTAssertTrue(bridged.isAvailable(.power))
        XCTAssertEqual(bridged.valueText(for: .power, compact: false), "—")
        XCTAssertEqual(bridged.valueText(for: .power, compact: true), "—")

        let expired = MenuBarResourceSnapshot.make(
            usage: SystemUsage(),
            temperatureHistory: [
                ThermalReading(sampledAt: now.addingTimeInterval(-50), cpuCelsius: 52, gpuCelsius: nil, systemWatts: 28),
                ThermalReading(sampledAt: now, cpuCelsius: 53, gpuCelsius: nil, systemWatts: nil),
            ],
            cpuHistory: [],
            memoryHistory: [],
            gpuHistory: [],
            now: now
        )
        XCTAssertFalse(expired.isAvailable(.power))
    }

    func testCompactPowerReadoutLocalizesWattUnitInRussian() {
        UserDefaults.standard.set(FanBarLanguage.russian.rawValue, forKey: FanBarLanguage.preferenceKey)
        let snapshot = makeFullSnapshot(cpu: 0.25, powerWatts: 38)
        let compact = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .sparkline)
        let standard = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .icon)
        XCTAssertEqual(compact.title, "38Вт")
        XCTAssertEqual(compact.widestTitle, "500Вт")
        XCTAssertEqual(standard.title, "38 Вт")
        XCTAssertEqual(standard.widestTitle, "500 Вт")
    }

    @MainActor
    func testFanlessPlaceholderReadingsNeverOverflowMergedFanSlot() throws {
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(MenuBarResourceStyle.sparkline.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        let snapshot = makeSnapshot(cpu: 0.24)

        let singleLineCases: [(MenuBarDisplayMode, String)] = [
            (.fanSpeed, "— RPM"),
            (.temperatureAndFanSpeed, "149° · — RPM"),
        ]
        for (mode, reading) in singleLineCases {
            let composition = MenuBarStatusComposition.make(style: .fan, displayMode: mode, reading: reading)
            let state = try XCTUnwrap(MenuBarMergedLayout.makeState(
                displayMode: mode,
                composition: composition,
                isManual: false,
                snapshot: snapshot,
                preferences: preferences
            ))
            let actualWidth = (reading as NSString).size(
                withAttributes: [.font: MenuBarResourceRenderer.singleLineFont]
            ).width
            XCTAssertGreaterThanOrEqual(state.fanSlotWidth, ceil(actualWidth), "\(mode)")
        }

        let stackedComposition = MenuBarStatusComposition.make(
            style: .fan,
            displayMode: .temperatureOverFanSpeed,
            reading: "149°\n— RPM"
        )
        let stackedState = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .temperatureOverFanSpeed,
            composition: stackedComposition,
            isManual: false,
            snapshot: snapshot,
            preferences: preferences
        ))
        let stackedDashWidth = ("— RPM" as NSString).size(
            withAttributes: [.font: MenuBarResourceRenderer.fanStackedFont]
        ).width
        XCTAssertGreaterThanOrEqual(stackedState.fanSlotWidth, ceil(stackedDashWidth))
    }

    @MainActor
    func testIconOnlyWithNoneGlyphOmitsFallbackFanTextWhenResourcesAreVisible() throws {
        let composition = MenuBarStatusComposition.make(style: .none, displayMode: .iconOnly, reading: nil)
        XCTAssertEqual(composition.text, MenuBarStatusComposition.fallbackTitle)

        let emptyPreferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertNil(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: MenuBarResourceSnapshot(),
            preferences: emptyPreferences
        ))

        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(MenuBarResourceStyle.sparkline.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let state = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: makeSnapshot(cpu: 0.24),
            preferences: MenuBarResourcePreferences(defaults: defaults)
        ))
        XCTAssertEqual(state.fanReadout, .none)
        XCTAssertEqual(state.fanSlotWidth, 0)
        XCTAssertEqual(state.leadingGap, 0)
        XCTAssertEqual(state.accessibilityTitle, "FanBar, automatic mode, CPU usage, 24%")
    }

    @MainActor
    func testAlignmentResolvesPendingWindowLayoutBeforeReadingTitleSlot() throws {
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(MenuBarResourceStyle.sparkline.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: .iconOnly, reading: nil)
        let state = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: makeSnapshot(cpu: 0.24),
            preferences: MenuBarResourcePreferences(defaults: defaults)
        ))
        let content = MenuBarButtonContent.makeMerged(
            tailWidth: state.tailWidth,
            toolTip: "FanBar",
            accessibilityTitle: state.accessibilityTitle,
            iconWidth: MenuBarIconStyle.canvasSide,
            showsGlyph: true
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 22),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let contentView = try XCTUnwrap(window.contentView)
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 28, height: 22))
        button.translatesAutoresizingMaskIntoConstraints = false
        button.imageScaling = .scaleProportionallyDown
        button.imageHugsTitle = true
        button.image = NSImage(size: NSSize(width: MenuBarIconStyle.canvasSide, height: MenuBarIconStyle.canvasSide))
        contentView.addSubview(button)
        let buttonWidth = button.widthAnchor.constraint(equalToConstant: 28)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            button.topAnchor.constraint(equalTo: contentView.topAnchor),
            button.heightAnchor.constraint(equalToConstant: 22),
            buttonWidth,
        ])
        window.layoutIfNeeded()

        let strip = MenuBarMergedStripView()
        strip.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(strip)
        let leading = strip.leadingAnchor.constraint(equalTo: button.leadingAnchor)
        NSLayoutConstraint.activate([
            leading,
            strip.topAnchor.constraint(equalTo: button.topAnchor),
            strip.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            strip.widthAnchor.constraint(equalToConstant: state.tailWidth),
        ])

        let layoutChanged = MenuBarButtonWriter().apply(content, to: button)
        XCTAssertTrue(layoutChanged)
        buttonWidth.constant = content.length
        let aligned = try XCTUnwrap(StackedStatusLabelLayout.align(
            in: button,
            leadingConstraint: leading,
            layoutWindow: layoutChanged
        ))
        let imageRect = try XCTUnwrap(button.cell).imageRect(forBounds: button.bounds)
        XCTAssertGreaterThanOrEqual(aligned, imageRect.maxX)
    }

    @MainActor
    func testPreviewPillContentWidthStaysFixedAcrossSingleAndThreeDigitReadings() {
        var lowUsage = SystemUsage()
        lowUsage.cpuFraction = 0.08
        var highUsage = SystemUsage()
        highUsage.cpuFraction = 1.0

        let lowSnapshot = MenuBarResourceSnapshot(usage: lowUsage, cpuHistory: [0.05, 0.08])
        let highSnapshot = MenuBarResourceSnapshot(usage: highUsage, cpuHistory: [0.85, 1.0])

        for style in MenuBarResourceStyle.allCases {
            let lowHost = NSHostingView(rootView: MenuBarResourcePreviewContent(
                resource: .cpu,
                style: style,
                snapshot: lowSnapshot,
                fixedSlotWidth: true
            ))
            let highHost = NSHostingView(rootView: MenuBarResourcePreviewContent(
                resource: .cpu,
                style: style,
                snapshot: highSnapshot,
                fixedSlotWidth: true
            ))
            XCTAssertEqual(
                lowHost.fittingSize.width,
                highHost.fittingSize.width,
                accuracy: 0.5,
                "Fixed-slot preview content shifted width in \(style)"
            )
        }
    }

    @MainActor
    func testSeparateStatusItemLengthEliminatesExtraPaddingAndExpandsAtThreeDigits() {
        let everyday = makeFullSnapshot(cpu: 0.24, powerWatts: 28)
        var saturatedUsage = SystemUsage()
        saturatedUsage.cpuFraction = 1.0
        saturatedUsage.gpuFraction = 0.996
        saturatedUsage.memory = MemoryBreakdown(
            appBytes: 100,
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: 100,
            swapUsedBytes: nil
        )
        let saturated = MenuBarResourceSnapshot(
            usage: saturatedUsage,
            power: SystemPowerReadout(watts: 150)
        )

        for style in MenuBarResourceStyle.allCases {
            for resource in [MenuBarResource.cpu, .memory, .gpu, .power] {
                let compactContent = MenuBarResourceItemContent.make(resource, snapshot: everyday, style: style)
                let expandedContent = MenuBarResourceItemContent.make(resource, snapshot: saturated, style: style)
                let compactLength = MenuBarMergedLayout.separateStatusItemLength(for: compactContent)
                let expandedLength = MenuBarMergedLayout.separateStatusItemLength(for: expandedContent)

                XCTAssertEqual(compactLength, MenuBarResourceRenderer.slotWidth(for: compactContent))
                XCTAssertLessThan(compactLength, expandedLength, "\(resource) / \(style)")
            }
        }
    }

    func testSeparateFooterIncludesCommandDragAndHighlightScopeAcrossLanguages() {
        for language in FanBarLanguage.allCases where language != .system {
            UserDefaults.standard.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            let localizedSeparate = MenuBarResourceSettingsCopy.footer(
                arrangement: .separate,
                powerEnabled: false,
                powerAvailable: false
            )
            XCTAssertTrue(localizedSeparate.contains("⌘"), "Missing ⌘ hint in \(language.rawValue)")
            XCTAssertTrue(localizedSeparate.contains("CPU"), "Missing CPU highlight scope in \(language.rawValue)")
            XCTAssertTrue(localizedSeparate.contains("GPU"), "Missing GPU highlight scope in \(language.rawValue)")
        }
    }

    private func makeSnapshot(cpu: Double) -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = cpu
        return MenuBarResourceSnapshot(usage: usage, cpuHistory: [cpu * 0.6, cpu])
    }

    private func makeFullSnapshot(cpu: Double, powerWatts: Double?) -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = cpu
        return MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: powerWatts),
            cpuHistory: [cpu * 0.5, cpu],
            powerHistory: powerWatts == nil ? [] : [0.4, 0.7]
        )
    }
}
