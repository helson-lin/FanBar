import AppKit
import FanBarShared
import XCTest
@testable import FanBar

final class MenuBarMergedLayoutTests: XCTestCase {
    private var defaults = UserDefaults.standard
    private var savedLanguage: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "MenuBarMergedLayoutTests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        try super.tearDownWithError()
    }

    // MARK: Fallback & Power Honesty (AC-5, AC-7)

    @MainActor
    func testMergedLayoutFallsBackToNilWhenNoVisibleResourcesExist() {
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: .iconOnly, reading: nil)

        // Nothing enabled.
        XCTAssertNil(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: MenuBarResourceSnapshot(),
            preferences: preferences
        ))

        // Only power enabled, but power is unavailable.
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        XCTAssertNil(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: MenuBarResourceSnapshot(power: nil),
            preferences: preferences
        ))

        // CPU + power enabled, power unavailable: only CPU renders.
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        let state = MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: MenuBarResourceSnapshot(power: nil),
            preferences: preferences
        )
        XCTAssertEqual(state?.items.map(\.resource), [.cpu])
    }

    // MARK: Compactness & Zero Width Jitter (AC-7)

    @MainActor
    func testMergedWidthIsStrictlySmallerThanSeparateTotalWidthAcrossStyles() throws {
        let systemStatusItemGap: CGFloat = 10
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.memory.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        let snapshot = makeSnapshot(cpu: 0.24, memory: 0.72, gpu: 0.12, powerWatts: 26)
        let visible: [MenuBarResource] = [.cpu, .memory, .power]

        for style in MenuBarResourceStyle.allCases {
            defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
            for displayMode in MenuBarDisplayMode.allCases {
                for iconStyle in [MenuBarIconStyle.fan, .none] {
                    let reading = MenuBarStatusReadout.make(
                        displayMode: displayMode,
                        temperature: "54°",
                        fanSpeed: "1,800"
                    )
                    let composition = MenuBarStatusComposition.make(
                        style: iconStyle,
                        displayMode: displayMode,
                        reading: reading
                    )
                    let state = try XCTUnwrap(MenuBarMergedLayout.makeState(
                        displayMode: displayMode,
                        composition: composition,
                        isManual: false,
                        snapshot: snapshot,
                        preferences: preferences
                    ))
                    let iconWidth = composition.showsGlyph ? MenuBarIconStyle.canvasSide : 0
                    let mergedLength = MenuBarMergedLayout.mergedStatusItemLength(
                        tailWidth: state.tailWidth,
                        iconWidth: iconWidth,
                        showsGlyph: composition.showsGlyph
                    )

                    let rawMain = MenuBarButtonContent.length(
                        for: displayMode,
                        iconWidth: iconWidth,
                        showsGlyph: composition.showsGlyph
                    )
                    let mainLength = rawMain == NSStatusItem.squareLength ? 22 : rawMain
                    let separateItemsWidth = visible.reduce(CGFloat(0)) { total, resource in
                        total + MenuBarMergedLayout.separateStatusItemLength(
                            for: resource,
                            style: style,
                            snapshot: snapshot
                        )
                    }
                    let separateTotal = mainLength + separateItemsWidth + CGFloat(visible.count) * systemStatusItemGap

                    XCTAssertLessThan(
                        mergedLength,
                        separateTotal,
                        "Merged (\(mergedLength)) should beat separate (\(separateTotal)) for \(style) / \(displayMode) / \(iconStyle)"
                    )
                }
            }
        }
    }

    @MainActor
    func testMergedWidthStaysConstantWhenReadingsChange() throws {
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)

        let lowSnapshot = makeSnapshot(cpu: 0.05, memory: 0.10, gpu: 0.02, powerWatts: 8)
        let highTwoDigitSnapshot = makeSnapshot(cpu: 0.99, memory: 0.95, gpu: 0.98, powerWatts: 99)

        for style in MenuBarResourceStyle.allCases {
            defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
            for displayMode in MenuBarDisplayMode.allCases {
                let lowComposition = MenuBarStatusComposition.make(
                    style: .fan,
                    displayMode: displayMode,
                    reading: MenuBarStatusReadout.make(displayMode: displayMode, temperature: "38°", fanSpeed: "800")
                )
                let highComposition = MenuBarStatusComposition.make(
                    style: .fan,
                    displayMode: displayMode,
                    reading: MenuBarStatusReadout.make(displayMode: displayMode, temperature: "100°", fanSpeed: "5,200")
                )
                let lowState = try XCTUnwrap(MenuBarMergedLayout.makeState(
                    displayMode: displayMode,
                    composition: lowComposition,
                    isManual: false,
                    snapshot: lowSnapshot,
                    preferences: preferences
                ))
                let highState = try XCTUnwrap(MenuBarMergedLayout.makeState(
                    displayMode: displayMode,
                    composition: highComposition,
                    isManual: true,
                    snapshot: highTwoDigitSnapshot,
                    preferences: preferences
                ))
                XCTAssertEqual(lowState.tailWidth, highState.tailWidth, "\(style) / \(displayMode)")
                XCTAssertEqual(
                    MenuBarMergedLayout.mergedStatusItemLength(
                        tailWidth: lowState.tailWidth,
                        iconWidth: MenuBarIconStyle.canvasSide,
                        showsGlyph: true
                    ),
                    MenuBarMergedLayout.mergedStatusItemLength(
                        tailWidth: highState.tailWidth,
                        iconWidth: MenuBarIconStyle.canvasSide,
                        showsGlyph: true
                    )
                )
                XCTAssertNotEqual(lowState, highState)
            }
        }
    }

    @MainActor
    func testMergedWidthStepsUpCleanlyAtThreeDigitsAndStaysConstantAboveHundred() throws {
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        let twoDigit = makeSnapshot(cpu: 0.99, memory: 0.95, gpu: 0.98, powerWatts: 99)
        let threeDigitLow = makeSnapshot(cpu: 1.0, memory: 1.0, gpu: 1.0, powerWatts: 110)
        let threeDigitHigh = makeSnapshot(cpu: 1.0, memory: 1.0, gpu: 1.0, powerWatts: 480)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: .iconOnly, reading: nil)

        for style in MenuBarResourceStyle.allCases {
            defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
            let twoState = try XCTUnwrap(MenuBarMergedLayout.makeState(
                displayMode: .iconOnly,
                composition: composition,
                isManual: false,
                snapshot: twoDigit,
                preferences: preferences
            ))
            let threeLowState = try XCTUnwrap(MenuBarMergedLayout.makeState(
                displayMode: .iconOnly,
                composition: composition,
                isManual: false,
                snapshot: threeDigitLow,
                preferences: preferences
            ))
            let threeHighState = try XCTUnwrap(MenuBarMergedLayout.makeState(
                displayMode: .iconOnly,
                composition: composition,
                isManual: false,
                snapshot: threeDigitHigh,
                preferences: preferences
            ))
            XCTAssertGreaterThan(threeLowState.tailWidth, twoState.tailWidth, "\(style)")
            XCTAssertEqual(threeLowState.tailWidth, threeHighState.tailWidth, "\(style)")
        }
    }

    // MARK: Button Writer, Placeholder Alignment & Overlay View (AC-7, AC-8)

    @MainActor
    func testMergedPlaceholderAlignsOverlayRightOfFanIconAndRoundTripsToStandardMode() throws {
        let state = try makeSampleMergedState(
            displayMode: .temperatureOverFanSpeed,
            reading: "54°\n1,800",
            snapshot: makeSnapshot(cpu: 0.24, memory: 0.70, gpu: 0.12, powerWatts: 26),
            resources: [.cpu, .power],
            style: .sparkline
        )
        XCTAssertTrue(state.accessibilityTitle.contains("FanBar"))
        XCTAssertTrue(state.accessibilityTitle.contains("CPU usage, 24%"))
        XCTAssertTrue(state.accessibilityTitle.contains("Power 26 watts"))

        let content = MenuBarButtonContent.makeMerged(
            tailWidth: state.tailWidth,
            toolTip: "CPU 54°",
            accessibilityTitle: state.accessibilityTitle,
            iconWidth: MenuBarIconStyle.canvasSide,
            showsGlyph: true
        )
        XCTAssertEqual(content.imagePosition, .imageLeading)

        let button = NSButton(frame: NSRect(x: 0, y: 0, width: content.length, height: 22))
        button.isBordered = false
        button.image = NSImage(size: NSSize(width: MenuBarIconStyle.canvasSide, height: MenuBarIconStyle.canvasSide))
        button.imageHugsTitle = true
        let writer = MenuBarButtonWriter()
        XCTAssertTrue(writer.apply(content, to: button))
        XCTAssertFalse(writer.apply(content, to: button))

        let strip = MenuBarMergedStripView()
        strip.translatesAutoresizingMaskIntoConstraints = false
        strip.state = state
        button.addSubview(strip)
        let leading = strip.leadingAnchor.constraint(equalTo: button.leadingAnchor)
        NSLayoutConstraint.activate([
            leading,
            strip.topAnchor.constraint(equalTo: button.topAnchor),
            strip.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            strip.widthAnchor.constraint(equalToConstant: state.tailWidth),
        ])

        let aligned = try XCTUnwrap(StackedStatusLabelLayout.align(in: button, leadingConstraint: leading))
        let imageRect = try XCTUnwrap(button.cell).imageRect(forBounds: button.bounds)
        XCTAssertGreaterThanOrEqual(aligned, imageRect.maxX)
        XCTAssertLessThanOrEqual(aligned + state.tailWidth, button.bounds.width + 1)

        let standard = MenuBarButtonContent.make(
            displayMode: .iconOnly,
            text: nil,
            toolTip: "CPU 54°",
            iconWidth: MenuBarIconStyle.canvasSide,
            showsGlyph: true
        )
        XCTAssertTrue(writer.apply(standard, to: button))
        XCTAssertEqual(button.title, "")
        XCTAssertEqual(button.imagePosition, .imageOnly)
    }

    @MainActor
    func testMergedStripViewDimsWithStatusButtonAndInvalidatesCache() throws {
        let denseState = try makeSampleMergedState(
            displayMode: .temperatureOverFanSpeed,
            reading: "88°\n8,888",
            snapshot: makeSnapshot(cpu: 0.88, memory: 0.88, gpu: 0.88, powerWatts: 88),
            resources: [.cpu],
            style: .sparkline
        )
        let sparseState = try makeSampleMergedState(
            displayMode: .cpuTemperature,
            reading: "1°",
            snapshot: makeSnapshot(cpu: 0.01, memory: 0.01, gpu: 0.01, powerWatts: 10),
            resources: [.cpu],
            style: .sparkline
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: denseState.tailWidth + 30, height: 22),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: denseState.tailWidth + 30, height: 22))
        button.wantsLayer = true
        button.appearance = NSAppearance(named: .darkAqua)
        window.contentView?.addSubview(button)

        let strip = MenuBarMergedStripView(frame: NSRect(x: 24, y: 0, width: denseState.tailWidth, height: 22))
        strip.state = denseState
        button.addSubview(strip)
        XCTAssertNil(strip.hitTest(NSPoint(x: 4, y: 4)))

        let activeDark = try renderMetrics(of: strip)
        XCTAssertGreaterThan(activeDark.peakLuminance, 0.7)

        // Assigning an equal state keeps the cached template intact.
        strip.state = denseState
        XCTAssertEqual(try renderMetrics(of: strip).visiblePixels, activeDark.visiblePixels)

        strip.needsDisplay = false
        button.appearsDisabled = true
        XCTAssertTrue(strip.needsDisplay)
        let dimmedDark = try renderMetrics(of: strip)
        XCTAssertGreaterThan(dimmedDark.peakLuminance, 0.1)
        XCTAssertLessThan(dimmedDark.peakLuminance, activeDark.peakLuminance * 0.6)

        // Changing state invalidates the cached template so the strip redraws.
        button.appearsDisabled = false
        strip.state = sparseState
        let sparsePixels = try renderMetrics(of: strip).visiblePixels
        XCTAssertGreaterThan(sparsePixels, 0)
        XCTAssertLessThan(sparsePixels, activeDark.visiblePixels)
    }

    @MainActor
    func testMergedStripViewRendersStandaloneAndHandlesEmptyState() throws {
        let state = try makeSampleMergedState(
            displayMode: .temperatureOverFanSpeed,
            reading: "60°\n1,600",
            snapshot: makeSnapshot(cpu: 0.5, memory: 0.6, gpu: 0.2, powerWatts: 25),
            resources: [.cpu, .power],
            style: .stacked
        )
        let standalone = MenuBarMergedStripView(frame: NSRect(x: 0, y: 0, width: state.tailWidth, height: 22))
        standalone.appearance = NSAppearance(named: .darkAqua)
        XCTAssertEqual(try renderMetrics(of: standalone).peakLuminance, 0)
        standalone.state = state
        XCTAssertGreaterThan(try renderMetrics(of: standalone).peakLuminance, 0.7)
    }

    // MARK: Helpers

    @MainActor
    private func makeSampleMergedState(
        displayMode: MenuBarDisplayMode,
        reading: String?,
        snapshot: MenuBarResourceSnapshot,
        resources: [MenuBarResource],
        style: MenuBarResourceStyle
    ) throws -> MenuBarMergedStripState {
        for resource in MenuBarResource.allCases {
            defaults.set(resources.contains(resource), forKey: resource.preferenceKey)
        }
        defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: displayMode, reading: reading)
        return try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: displayMode,
            composition: composition,
            isManual: false,
            snapshot: snapshot,
            preferences: MenuBarResourcePreferences(defaults: defaults)
        ))
    }

    private func makeSnapshot(
        cpu: Double,
        memory: Double,
        gpu: Double,
        powerWatts: Double?
    ) -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = cpu
        usage.gpuFraction = gpu
        usage.memory = MemoryBreakdown(
            appBytes: UInt64((memory * 100).rounded()),
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: 100,
            swapUsedBytes: nil
        )
        return MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: powerWatts),
            cpuHistory: [cpu * 0.6, cpu],
            memoryHistory: [memory, memory],
            gpuHistory: [gpu * 0.5, gpu],
            powerHistory: powerWatts == nil ? [] : [0.3, 0.6]
        )
    }

    private struct RenderMetrics {
        let peakLuminance: CGFloat
        let visiblePixels: Int
    }

    @MainActor
    private func renderMetrics(of view: NSView) throws -> RenderMetrics {
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        var peakLuminance: CGFloat = 0
        var visiblePixels = 0
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let premultiplied = color.redComponent * color.alphaComponent
                if premultiplied > peakLuminance {
                    peakLuminance = premultiplied
                }
                if color.alphaComponent > 0.1 {
                    visiblePixels += 1
                }
            }
        }
        return RenderMetrics(peakLuminance: peakLuminance, visiblePixels: visiblePixels)
    }
}
