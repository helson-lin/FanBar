import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

final class MenuBarResourceTests: XCTestCase {
    private var savedLanguage: Any?
    private var defaults = UserDefaults.standard

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "MenuBarResourceTests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        try super.tearDownWithError()
    }

    // MARK: Values & Formatting (AC-6)

    func testUnavailableAndNonFiniteReadingsUsePlaceholder() {
        var usage = SystemUsage()
        XCTAssertEqual(MenuBarResource.cpu.text(for: usage), "CPU —")
        XCTAssertEqual(MenuBarResource.memory.text(for: usage), "MEM —")
        usage.gpuFraction = .nan
        XCTAssertEqual(MenuBarResource.gpu.text(for: usage), "GPU —")
        XCTAssertEqual(MenuBarResource.power.text(for: usage), "PWR —")
    }

    func testAllFourStylesFormatUsageAndPowerReadings() {
        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        let snapshot = MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: 26),
            cpuHistory: [0.2, 0.24],
            powerHistory: [0.4, 0.52]
        )

        XCTAssertEqual(MenuBarResource.cpu.text(for: usage, style: .label), "CPU 24%")
        XCTAssertEqual(MenuBarResource.cpu.text(for: usage, style: .icon), "24%")
        XCTAssertEqual(MenuBarResource.cpu.text(for: usage, style: .stacked), "24%")
        XCTAssertEqual(MenuBarResource.cpu.text(for: usage, style: .sparkline), "24%")
        XCTAssertNotEqual(MenuBarResource.cpu.stylePreferenceKey, MenuBarResource.gpu.stylePreferenceKey)

        let powerSpark = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .sparkline)
        let powerStacked = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .stacked)
        let powerIcon = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .icon)
        let powerLabel = MenuBarResourceItemContent.make(.power, snapshot: snapshot, style: .label)

        XCTAssertEqual(powerSpark.title, "26W")
        XCTAssertEqual(powerSpark.widestTitle, "500W")
        XCTAssertEqual(powerSpark.stackedLabel, "PWR")
        XCTAssertEqual(powerSpark.sparklineSamples, [0.4, 0.52])
        XCTAssertTrue(powerSpark.usesRenderedImage)

        XCTAssertEqual(powerStacked.title, "26W")
        XCTAssertEqual(powerStacked.widestTitle, "500W")
        XCTAssertTrue(powerStacked.usesRenderedImage)
        XCTAssertTrue(powerStacked.sparklineSamples.isEmpty)

        XCTAssertEqual(powerIcon.title, "26 W")
        XCTAssertEqual(powerIcon.widestTitle, "500 W")
        XCTAssertTrue(powerIcon.showsIcon)
        XCTAssertFalse(powerIcon.usesRenderedImage)

        XCTAssertEqual(powerLabel.title, "PWR 26 W")
        XCTAssertEqual(powerLabel.widestTitle, "PWR 500 W")
        XCTAssertFalse(powerLabel.showsIcon)
        XCTAssertEqual(powerLabel.accessibilityTitle, "Power 26 watts")

        XCTAssertEqual(MenuBarResource.cpu.stackedLabel, "CPU")
        XCTAssertEqual(MenuBarResource.memory.stackedLabel, "RAM")
        XCTAssertEqual(MenuBarResource.gpu.stackedLabel, "GPU")
        XCTAssertEqual(MenuBarResource.power.stackedLabel, "PWR")
    }

    func testPercentagesRoundAndStayWithinDisplayRange() {
        var usage = SystemUsage()
        usage.cpuFraction = 0.246
        usage.gpuFraction = 1.2
        XCTAssertEqual(MenuBarResource.cpu.text(for: usage), "CPU 25%")
        XCTAssertEqual(MenuBarResource.gpu.text(for: usage), "GPU 100%")
        usage.cpuFraction = -0.1
        XCTAssertEqual(MenuBarResource.cpu.text(for: usage), "CPU 0%")
    }

    func testLabelsFollowTheInterfaceLanguage() {
        UserDefaults.standard.set(FanBarLanguage.chinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(MenuBarResource.memory.label, "内存")
        XCTAssertEqual(MenuBarResource.power.label, "功耗")
        UserDefaults.standard.set(FanBarLanguage.japanese.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(MenuBarResource.memory.label, "メモリ")
        XCTAssertEqual(MenuBarResource.power.label, "電力")
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(MenuBarResource.memory.label, "MEM")
        XCTAssertEqual(MenuBarResource.power.label, "PWR")
    }

    // MARK: Preferences & Migration (AC-1, AC-2, AC-3)

    func testFreshInstallDefaultsToMergedAndIconStyle() {
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertEqual(preferences.arrangement(), .merged)
        XCTAssertEqual(preferences.unifiedStyle(), .icon)
        for resource in MenuBarResource.allCases {
            XCTAssertFalse(preferences.isEnabled(resource))
            XCTAssertEqual(preferences.style(resource), .icon)
        }
    }

    func testUpgradedUserKeepsSeparateArrangementAndUnifiesLegacyStyle() {
        defaults.set(true, forKey: MenuBarResource.memory.preferenceKey)
        defaults.set("label", forKey: MenuBarResource.memory.stylePreferenceKey)
        defaults.set("icon", forKey: MenuBarResource.cpu.stylePreferenceKey)

        let preferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertEqual(preferences.arrangement(), .separate)
        XCTAssertEqual(preferences.unifiedStyle(), .label)
        XCTAssertTrue(preferences.isEnabled(.memory))
        // Enabled legacy resource's style becomes the unified style so the
        // settings rows, preview strip, and menu bar never disagree.
        for resource in MenuBarResource.allCases {
            XCTAssertEqual(preferences.style(resource), .label)
        }

        // Saving a unified style applies to every resource.
        defaults.set(MenuBarResourceStyle.sparkline.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        XCTAssertEqual(preferences.unifiedStyle(), .sparkline)
        for resource in MenuBarResource.allCases {
            XCTAssertEqual(preferences.style(resource), .sparkline)
        }

        // Unknown arrangement rawValue falls back cleanly to merged.
        defaults.set("unknown", forKey: MenuBarResourcePreferences.arrangementKey)
        XCTAssertEqual(preferences.arrangement(), .merged)
    }

    func testUnifiedStyleFallsBackToDisabledLegacyStyleBeforeIcon() {
        defaults.set("label", forKey: MenuBarResource.gpu.stylePreferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertEqual(preferences.arrangement(), .merged)
        XCTAssertEqual(preferences.unifiedStyle(), .label)
        XCTAssertEqual(preferences.style(.cpu), .label)
        XCTAssertEqual(preferences.style(.power), .label)
    }

    func testRetiredOrUnknownStyleReadsAsLabelEverywhere() {
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set("value", forKey: MenuBarResource.cpu.stylePreferenceKey)
        defaults.set("icon", forKey: MenuBarResource.gpu.stylePreferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertEqual(preferences.unifiedStyle(), .label)
        XCTAssertEqual(preferences.style(.cpu), .label)
        XCTAssertEqual(preferences.style(.memory), .label)
        XCTAssertEqual(preferences.style(.gpu), .label)
        XCTAssertEqual(MenuBarResourceStyle.resolve("value"), .label)
        XCTAssertEqual(MenuBarResourceStyle.resolve("unknown-future"), .label)
        XCTAssertEqual(MenuBarResourceStyle.resolve(nil), .icon)
        XCTAssertEqual(MenuBarResourceStyle.resolve("sparkline"), .sparkline)
        XCTAssertEqual(MenuBarResourceStyle.resolve("stacked"), .stacked)
        XCTAssertEqual(MenuBarResourceStyle.resolve("icon"), .icon)
        XCTAssertEqual(MenuBarResourceStyle.resolve("label"), .label)
    }

    func testSwitchesAreReadPerResource() {
        defaults.set(true, forKey: MenuBarResource.memory.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        XCTAssertFalse(preferences.isEnabled(.cpu))
        XCTAssertTrue(preferences.isEnabled(.memory))
        XCTAssertFalse(preferences.isEnabled(.gpu))
        XCTAssertTrue(preferences.isEnabled(.power))
    }

    // MARK: Item Content

    func testAccessibilityTitleNamesTheResourceOnce() {
        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        let label = MenuBarResourceItemContent.make(.cpu, usage: usage, style: .label)
        let icon = MenuBarResourceItemContent.make(.cpu, usage: usage, style: .icon)
        XCTAssertEqual(label.title, "CPU 24%")
        XCTAssertEqual(label.accessibilityTitle, "CPU usage, 24%")
        XCTAssertEqual(icon.accessibilityTitle, "CPU usage, 24%")
        XCTAssertEqual(label.toolTip, "CPU usage")
    }

    func testWidthStaysFixedWhileTheValueChanges() {
        var low = SystemUsage()
        low.cpuFraction = 0.05
        var high = SystemUsage()
        high.cpuFraction = 0.99
        let first = MenuBarResourceItemContent.make(.cpu, usage: low, style: .label)
        let second = MenuBarResourceItemContent.make(.cpu, usage: high, style: .label)
        XCTAssertEqual(first.widestTitle, second.widestTitle)
        XCTAssertEqual(first.widestTitle, "CPU 100%")
        XCTAssertEqual(MenuBarResourceItemContent.make(.memory, usage: low, style: .label).widestTitle, "MEM 100%")
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(MenuBarResourceItemContent.make(.cpu, usage: low, style: .label), first)
    }

    @MainActor
    func testItemWidthMatchesTheButtonsOwnFitForTheWidestTitle() {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let titleWidth = ("100%" as NSString).size(withAttributes: [.font: font]).width
        let length = MenuBarResourceItemContent.length(titleWidth: titleWidth, iconWidth: 14)

        let button = NSButton(title: "100%", target: nil, action: nil)
        button.isBordered = false
        button.font = font
        button.image = NSImage(size: NSSize(width: 14, height: 14))
        button.imagePosition = .imageLeading
        button.imageHugsTitle = true

        XCTAssertGreaterThanOrEqual(length, button.fittingSize.width, "100% must not be clipped")
        XCTAssertLessThanOrEqual(length, button.fittingSize.width + 2)
        XCTAssertEqual(
            MenuBarResourceItemContent.length(titleWidth: 60, iconWidth: nil),
            65
        )
    }

    func testIconStyleShowsTheIconAndLabelStyleDoesNot() {
        let usage = SystemUsage()
        XCTAssertTrue(MenuBarResourceItemContent.make(.gpu, usage: usage, style: .icon).showsIcon)
        XCTAssertFalse(MenuBarResourceItemContent.make(.gpu, usage: usage, style: .label).showsIcon)
        XCTAssertEqual(MenuBarResourceItemContent.make(.gpu, usage: usage, style: .icon).widestTitle, "100%")
    }

    // MARK: Settings Preview Pill Alignment (AC-10)

    @MainActor
    func testSettingsPreviewFitsThreeDigitValuesAndAlignsInEveryLanguageAndStyle() {
        let singleFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let noDataFont = NSFont.systemFont(ofSize: 11)
        let availableSnapshot = makeFullSnapshot(powerWatts: 500)
        let missingPowerSnapshot = makeFullSnapshot(powerWatts: nil)

        for language in FanBarLanguage.allCases {
            UserDefaults.standard.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            for snapshot in [availableSnapshot, missingPowerSnapshot] {
                for style in MenuBarResourceStyle.allCases {
                    var pillWidths: [CGFloat] = []
                    for resource in MenuBarResource.allCases {
                        let host = NSHostingView(rootView: MenuBarResourcePreviewPill(
                            resource: resource,
                            style: style,
                            snapshot: snapshot
                        ))
                        let width = host.fittingSize.width
                        pillWidths.append(width)

                        let requiredInner = requiredPillContentWidth(
                            resource: resource,
                            style: style,
                            snapshot: snapshot,
                            singleFont: singleFont,
                            noDataFont: noDataFont
                        )
                        XCTAssertGreaterThanOrEqual(
                            width + 1,
                            requiredInner + 2 * MenuBarResourcePreviewLayout.horizontalInset,
                            "\(language.rawValue) \(style.rawValue) \(resource.rawValue)"
                        )
                    }
                    for width in pillWidths {
                        XCTAssertEqual(
                            width,
                            pillWidths[0],
                            accuracy: 0.5,
                            "Pills misaligned for \(language.rawValue) \(style.rawValue)"
                        )
                    }
                }
            }
        }
    }

    func testEachResourceHasItsOwnAutosaveName() {
        let names = Set(MenuBarResource.allCases.map(MenuBarResourceItems.autosaveName(for:)))
        XCTAssertEqual(names.count, MenuBarResource.allCases.count)
        XCTAssertEqual(MenuBarResourceItems.autosaveName(for: .cpu), "FanBarResource-cpu")
        XCTAssertEqual(MenuBarResourceItems.autosaveName(for: .power), "FanBarResource-power")
    }

    func testSettingsCopyFooterExplainsPowerUnavailableMergedAndSeparateStates() {
        let missing = MenuBarResourceSettingsCopy.footer(
            arrangement: .merged,
            powerEnabled: true,
            powerAvailable: false
        )
        let merged = MenuBarResourceSettingsCopy.footer(
            arrangement: .merged,
            powerEnabled: true,
            powerAvailable: true
        )
        let separate = MenuBarResourceSettingsCopy.footer(
            arrangement: .separate,
            powerEnabled: false,
            powerAvailable: false
        )
        XCTAssertTrue(missing.contains("0 W"))
        XCTAssertTrue(merged.contains("SMC"))
        XCTAssertTrue(separate.contains("separately"))
        XCTAssertTrue(separate.contains("⌘"))
        XCTAssertTrue(separate.contains("CPU"))
        XCTAssertNotEqual(missing, merged)
        XCTAssertNotEqual(merged, separate)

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

    @MainActor
    func testPreviewStripStaysWithinCardWidthWhenAllSeparateItemsOverflow() {
        let keys = [
            MenuBarResourcePreferences.arrangementKey,
            MenuBarResourcePreferences.unifiedStyleKey,
        ] + MenuBarResource.allCases.map(\.preferenceKey)
        let saved = keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
        defer {
            for (key, value) in saved {
                UserDefaults.standard.set(value, forKey: key)
            }
        }
        UserDefaults.standard.set(
            MenuBarResourceArrangement.separate.rawValue,
            forKey: MenuBarResourcePreferences.arrangementKey
        )
        UserDefaults.standard.set(
            MenuBarResourceStyle.label.rawValue,
            forKey: MenuBarResourcePreferences.unifiedStyleKey
        )
        for resource in MenuBarResource.allCases {
            UserDefaults.standard.set(true, forKey: resource.preferenceKey)
        }

        let source = FakeFanReadingSource(cpuCelsius: 64, systemWatts: 42)
        let controller = FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
        controller.refresh()

        let cardWidth: CGFloat = 460
        let host = NSHostingView(
            rootView: MenuBarPreviewStrip(
                controller: controller,
                displayMode: .temperatureAndFanSpeed
            )
            .frame(width: cardWidth)
        )
        host.layoutSubtreeIfNeeded()
        XCTAssertLessThanOrEqual(host.fittingSize.width, cardWidth + 1)
    }

    // MARK: Panel Clicks

    func testClickOpensClosesOrMovesThePanel() {
        XCTAssertEqual(MenuBarPanelClick.action(isShown: false, fromAnchorItem: false), .open)
        XCTAssertEqual(MenuBarPanelClick.action(isShown: false, fromAnchorItem: true), .open)
        XCTAssertEqual(MenuBarPanelClick.action(isShown: true, fromAnchorItem: true), .close)
        XCTAssertEqual(MenuBarPanelClick.action(isShown: true, fromAnchorItem: false), .move)
    }

    @MainActor
    func testPopoverCanReopenUnderAnotherViewRightAfterClosing() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 120),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let first = NSView(frame: NSRect(x: 10, y: 10, width: 40, height: 20))
        let second = NSView(frame: NSRect(x: 200, y: 10, width: 40, height: 20))
        window.contentView?.addSubview(first)
        window.contentView?.addSubview(second)
        window.orderFront(nil)
        defer { window.orderOut(nil) }

        let popover = NSPopover()
        popover.animates = true
        popover.contentViewController = NSViewController()
        popover.contentViewController?.view = NSView(frame: NSRect(x: 0, y: 0, width: 80, height: 40))
        popover.show(relativeTo: first.bounds, of: first, preferredEdge: .minY)
        XCTAssertTrue(popover.isShown)

        popover.closeImmediately()
        XCTAssertFalse(popover.isShown)
        XCTAssertTrue(popover.animates, "The popover keeps animating its ordinary opens and closes")

        popover.show(relativeTo: second.bounds, of: second, preferredEdge: .minY)
        XCTAssertTrue(popover.isShown)
        popover.closeImmediately()
    }

    // MARK: Helpers

    private func makeFullSnapshot(powerWatts: Double?) -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        usage.gpuFraction = 0.12
        usage.memory = MemoryBreakdown(
            appBytes: 73,
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: 100,
            swapUsedBytes: nil
        )
        return MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: powerWatts),
            cpuHistory: [0.15, 0.24],
            memoryHistory: [0.71, 0.73],
            gpuHistory: [0.10, 0.12],
            powerHistory: powerWatts == nil ? [] : [0.4, 0.56]
        )
    }

    @MainActor
    private func requiredPillContentWidth(
        resource: MenuBarResource,
        style: MenuBarResourceStyle,
        snapshot: MenuBarResourceSnapshot,
        singleFont: NSFont,
        noDataFont: NSFont
    ) -> CGFloat {
        if !snapshot.isAvailable(resource) {
            return (MenuBarResourceSettingsCopy.noData as NSString).size(withAttributes: [.font: noDataFont]).width
        }
        switch style {
        case .sparkline, .stacked:
            return MenuBarResourceRenderer.slotWidth(for: resource, style: style)
        case .icon:
            let content = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: .icon)
            let textWidth = (content.widestTitle as NSString).size(withAttributes: [.font: singleFont]).width
            return MenuBarResourcePreviewLayout.iconWidth + MenuBarResourcePreviewLayout.contentSpacing + textWidth
        case .label:
            let content = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: .label)
            return (content.widestTitle as NSString).size(withAttributes: [.font: singleFont]).width
        }
    }
}
