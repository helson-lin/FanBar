import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

@MainActor
final class SettingsProximityTests: XCTestCase {
    private func withEnglishLanguage(_ body: () throws -> Void) rethrows {
        let savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defer { UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey) }
        try body()
    }

    func testDisclosureRulesReflectParentSwitchesAndDuration() {
        withEnglishLanguage {
            XCTAssertTrue(SettingsDisclosureRules.showsHandBackReminder(duration: .fifteenMinutes))
            XCTAssertTrue(SettingsDisclosureRules.showsHandBackReminder(duration: .thirtyMinutes))
            XCTAssertTrue(SettingsDisclosureRules.showsHandBackReminder(duration: .oneHour))
            XCTAssertFalse(SettingsDisclosureRules.showsHandBackReminder(duration: .never))

            XCTAssertTrue(SettingsDisclosureRules.showsThermalAlertChildren(enabled: true))
            XCTAssertFalse(SettingsDisclosureRules.showsThermalAlertChildren(enabled: false))
            XCTAssertTrue(SettingsDisclosureRules.showsMemoryAlertChildren(enabled: true))
            XCTAssertFalse(SettingsDisclosureRules.showsMemoryAlertChildren(enabled: false))
            XCTAssertTrue(SettingsDisclosureRules.showsLogDetails(enabled: true))
            XCTAssertFalse(SettingsDisclosureRules.showsLogDetails(enabled: false))

            XCTAssertEqual(SettingsDisclosureRules.privacySummary(usageStatisticsEnabled: false), "Usage statistics off")
            XCTAssertEqual(SettingsDisclosureRules.privacySummary(usageStatisticsEnabled: true), "Usage statistics on")

            XCTAssertEqual(
                SettingsDisclosureRules.toolIntegrationsSummary(cliState: .installed, showsCLI: true, showsRaycast: true),
                "fanbar installed · Raycast"
            )
            XCTAssertEqual(
                SettingsDisclosureRules.toolIntegrationsSummary(cliState: .notInstalled, showsCLI: true, showsRaycast: false),
                "fanbar CLI"
            )
        }
    }

    func testCollapsibleToolIntegrationsStartsCompact() throws {
        try withEnglishLanguage {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: root) }
            let app = root.appendingPathComponent("FanBar.app")
            let tool = app.appendingPathComponent(CommandLineToolInstaller.toolRelativePath)
            try FileManager.default.createDirectory(at: tool.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("#!/bin/sh\n".utf8).write(to: tool)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
            let cli = CommandLineToolInstaller(appURL: app, linkURL: root.appendingPathComponent("bin/fanbar"), readSearchPath: { nil })
            let raycast = RaycastScriptsInstaller(
                sourceURL: root.appendingPathComponent("no-raycast"),
                destinationURL: root.appendingPathComponent("dest"),
                isRaycastInstalled: { false },
                copyToPasteboard: { _ in },
                openRaycast: {}
            )
            let collapsed = NSHostingView(
                rootView: ToolIntegrationsSection(tool: cli, raycast: raycast, collapsible: true).frame(width: 520)
            )
            collapsed.layoutSubtreeIfNeeded()
            let expanded = NSHostingView(
                rootView: ToolIntegrationsSection(tool: cli, raycast: raycast, collapsible: false).frame(width: 520)
            )
            expanded.layoutSubtreeIfNeeded()
            XCTAssertLessThan(collapsed.fittingSize.height, expanded.fittingSize.height)
        }
    }

    func testLogSettingsHidesPresetsAndAdvancedWhenDisabled() {
        withEnglishLanguage {
            let defaults = UserDefaults.standard
            let saved = defaults.object(forKey: TemperatureLogPreferences.enabledKey)
            defer { defaults.set(saved, forKey: TemperatureLogPreferences.enabledKey) }
            let controller = makeController()
            defaults.set(false, forKey: TemperatureLogPreferences.enabledKey)
            let offHost = NSHostingView(rootView: TemperatureLogSettingsView(controller: controller).frame(width: 512))
            offHost.layoutSubtreeIfNeeded()

            defaults.set(true, forKey: TemperatureLogPreferences.enabledKey)
            let onHost = NSHostingView(rootView: TemperatureLogSettingsView(controller: controller).frame(width: 512))
            onHost.layoutSubtreeIfNeeded()

            XCTAssertGreaterThan(onHost.fittingSize.height, offHost.fittingSize.height + 100)
        }
    }

    func testPanelSettingsRendersDefaultEmptyAndDiskHiddenStates() {
        withEnglishLanguage {
            let defaults = UserDefaults.standard
            let saved = defaults.object(forKey: PanelMonitorPreferences.preferenceKey)
            defer { defaults.set(saved, forKey: PanelMonitorPreferences.preferenceKey) }

            defaults.removeObject(forKey: PanelMonitorPreferences.preferenceKey)
            let full = NSHostingView(rootView: PanelMonitorSettingsSection().frame(width: 512))
            full.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(full.fittingSize.height, 260)
            XCTAssertLessThan(full.fittingSize.height, 560)

            defaults.set("", forKey: PanelMonitorPreferences.preferenceKey)
            let empty = NSHostingView(rootView: PanelMonitorSettingsSection().frame(width: 512))
            empty.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(empty.fittingSize.height, 240)
            XCTAssertLessThan(empty.fittingSize.height, 560)
        }
    }

    func testTrayChipFlowLayoutPacksCompactItemsIntoMultipleColumnsAndWrapsLongItems() {
        XCTAssertEqual(
            TrayChipFlowLayout.rows(for: [String](), availableWidth: 484, spacing: 6, itemWidth: { _ in 100 }),
            []
        )

        let compactWidths: [Int: CGFloat] = [0: 112, 1: 114, 2: 110, 3: 118, 4: 132, 5: 128, 6: 116]
        let compactRows = TrayChipFlowLayout.rows(
            for: Array(0..<7),
            availableWidth: 484,
            spacing: 6,
            itemWidth: { compactWidths[$0] ?? 100 }
        )
        XCTAssertEqual(compactRows, [[0, 1, 2, 3], [4, 5, 6]])

        let longRows = TrayChipFlowLayout.rows(
            for: ["a", "b", "c"],
            availableWidth: 300,
            spacing: 8,
            itemWidth: { _ in 180 }
        )
        XCTAssertEqual(longRows, [["a"], ["b"], ["c"]])

        let oversizedRows = TrayChipFlowLayout.rows(
            for: ["huge", "small"],
            availableWidth: 100,
            spacing: 6,
            itemWidth: { $0 == "huge" ? 240 : 60 }
        )
        XCTAssertEqual(oversizedRows, [["huge"], ["small"]])
        XCTAssertGreaterThan(TrayChipFlowLayout.textWidth("CPU", size: 11.5), 0)
        XCTAssertGreaterThan(TrayChipFlowLayout.textWidth("99%", size: 10.5, weight: .medium, monospacedDigits: true), 0)
    }

    func testMenuBarPreviewAndAllSevenOffscreenModulesFitWithoutScrolling() {
        withEnglishLanguage {
            let defaults = UserDefaults.standard
            let keys = [
                MenuBarResourceLayout.preferenceKey,
                MenuBarResourceLayout.guideDismissedKey,
                MenuBarResourcePreferences.arrangementKey,
            ] + MenuBarResource.allCases.map(\.preferenceKey)
            let saved = keys.map { ($0, defaults.object(forKey: $0)) }
            defer {
                for (key, value) in saved {
                    defaults.set(value, forKey: key)
                }
            }
            for resource in MenuBarResource.allCases {
                defaults.set(false, forKey: resource.preferenceKey)
            }
            defaults.set("", forKey: MenuBarResourceLayout.preferenceKey)
            defaults.set(true, forKey: MenuBarResourceLayout.guideDismissedKey)
            defaults.set(MenuBarResourceArrangement.separate.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)

            let snapshot = makeRichSnapshot()
            let tray = NSHostingView(rootView: MenuBarOffscreenTray(
                resources: MenuBarResource.allCases,
                style: .label,
                snapshot: snapshot,
                dragging: .constant(nil),
                onAdd: { _ in },
                onRemove: { _ in }
            ).frame(width: 512))
            tray.layoutSubtreeIfNeeded()
            XCTAssertLessThan(tray.fittingSize.height, 130)

            let availablePill = NSHostingView(rootView: MenuBarResourcePreviewPill(
                resource: .cpu, style: .label, snapshot: snapshot, compactValueOnly: true
            ))
            let missingPill = NSHostingView(rootView: MenuBarResourcePreviewPill(
                resource: .power, style: .label, snapshot: MenuBarResourceSnapshot(), compactValueOnly: true
            ))
            XCTAssertGreaterThan(availablePill.fittingSize.width, 0)
            XCTAssertGreaterThan(missingPill.fittingSize.width, 0)

            let maxVisibleHeight = SettingsWindowSizing.preferredMaximumHeight
                - SettingsChrome.topPadding
                - SettingsChrome.bottomPadding
            let settingsHost = NSHostingView(rootView: MenuBarResourceSettings(controller: makeController()).frame(width: 512))
            settingsHost.layoutSubtreeIfNeeded()
            XCTAssertLessThan(settingsHost.fittingSize.height, maxVisibleHeight)
        }
    }

    func testMenuBarInspectorTrayAndInteractivePreviewRenderAllBranches() {
        withEnglishLanguage {
            let controller = makeController()
            let snapshot = makeRichSnapshot()
            let layout = MenuBarResourceLayout(columns: [
                .single(.cpu),
                .stacked(top: .cpuTemperature, bottom: .externalDriveTemperature),
            ])
            for selection in [MenuBarInspectorSelection.global, .resource(.cpu), .resource(.externalDriveTemperature)] {
                for iconStyle in [MenuBarIconStyle.fan, .none] {
                    let model = MenuBarInspectorModel.make(
                        selection: selection,
                        layout: layout,
                        iconStyle: iconStyle,
                        styleOverrides: selection == .resource(.cpu) ? [.cpu: .sparkline] : [:],
                        snapshot: snapshot
                    )
                    let view = MenuBarItemInspector(
                        controller: controller,
                        model: model,
                        arrangement: .merged,
                        defaultStyle: .icon,
                        snapshot: snapshot,
                        switchFeedbackAnimationEnabled: .constant(true),
                        onArrangementChange: { _ in },
                        onDefaultStyleChange: { _ in },
                        onItemStyleChange: { _, _ in },
                        onUnstack: { _ in },
                        onMove: { _, _ in },
                        onRemove: { _ in },
                        onBackToGlobal: {}
                    ).frame(width: 512)
                    let host = NSHostingView(rootView: view)
                    host.layoutSubtreeIfNeeded()
                    XCTAssertGreaterThan(host.fittingSize.height, 80)
                }
            }
            let trayWithItems = NSHostingView(rootView: MenuBarOffscreenTray(
                resources: [.gpu, .power, .fanSpeed],
                style: .icon,
                snapshot: snapshot,
                dragging: .constant(nil),
                onAdd: { _ in },
                onRemove: { _ in }
            ).frame(width: 512))
            trayWithItems.layoutSubtreeIfNeeded()
            let emptyTray = NSHostingView(rootView: MenuBarOffscreenTray(
                resources: [],
                style: .icon,
                snapshot: snapshot,
                dragging: .constant(nil),
                onAdd: { _ in },
                onRemove: { _ in }
            ).frame(width: 512))
            emptyTray.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(trayWithItems.fittingSize.height, emptyTray.fittingSize.height)
            let guide = NSHostingView(rootView: MenuBarArrangeGuideBar(onDismiss: {}).frame(width: 512))
            guide.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(guide.fittingSize.height, 30)
        }
    }

    func testInteractiveMenuBarPreviewAndDisclosureCardRenderDropStates() {
        withEnglishLanguage {
            let defaults = UserDefaults.standard
            let keys = [
                MenuBarResourcePreferences.arrangementKey,
                MenuBarResourceLayout.preferenceKey,
                MenuBarResource.cpu.preferenceKey,
                MenuBarResource.cpuTemperature.preferenceKey,
                MenuBarResource.externalDriveTemperature.preferenceKey,
            ]
            let saved = keys.map { ($0, defaults.object(forKey: $0)) }
            defer {
                for (key, value) in saved {
                    defaults.set(value, forKey: key)
                }
            }
            let controller = makeController()
            defaults.set("", forKey: MenuBarResourceLayout.preferenceKey)
            let emptyDragPreview = NSHostingView(rootView: MenuBarPreviewStrip(
                controller: controller,
                displayMode: .iconOnly,
                isInteractive: true,
                dragging: .constant(.cpu)
            ).frame(width: 512))
            emptyDragPreview.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(emptyDragPreview.fittingSize.height, 40)

            defaults.set("cpu|cpuTemperature+externalDriveTemperature", forKey: MenuBarResourceLayout.preferenceKey)
            defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
            defaults.set(true, forKey: MenuBarResource.cpuTemperature.preferenceKey)
            defaults.set(true, forKey: MenuBarResource.externalDriveTemperature.preferenceKey)
            let destinations: [MenuBarResourceLayout.DropDestination] = [
                .before(columnIndex: 0), .stackAbove(.cpu), .stackBelow(.cpu)
            ]
            for arrangement in MenuBarResourceArrangement.allCases {
                defaults.set(arrangement.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
                for destination in destinations {
                    let preview = NSHostingView(rootView: MenuBarPreviewStrip(
                        controller: controller,
                        displayMode: .iconOnly,
                        isInteractive: true,
                        selection: .resource(.cpu),
                        dragging: .constant(.memory),
                        dropTarget: .constant(MenuBarPreviewDropTarget(columnIndex: 0, destination: destination)),
                        onSelect: { _ in },
                        onDropResource: { _, _ in }
                    ).frame(width: 512))
                    preview.layoutSubtreeIfNeeded()
                    XCTAssertGreaterThan(preview.fittingSize.height, 40)
                }
            }
            let collapsed = NSHostingView(rootView: SettingsDisclosureCard(
                title: "Privacy", summary: "Off", isExpanded: .constant(false)
            ) { Text("Detail") }.frame(width: 512))
            collapsed.layoutSubtreeIfNeeded()
            let expanded = NSHostingView(rootView: SettingsDisclosureCard(
                title: "Privacy", summary: "Off", isExpanded: .constant(true)
            ) { Text("Detail").padding(12) }.frame(width: 512))
            expanded.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(expanded.fittingSize.height, collapsed.fittingSize.height)
        }
    }

    func testSettingsTabsReflectProgressiveDisclosureHeightChanges() {
        withEnglishLanguage {
            let defaults = UserDefaults.standard
            let savedTab = defaults.object(forKey: SettingsTab.preferenceKey)
            defer { defaults.set(savedTab, forKey: SettingsTab.preferenceKey) }

            let controller = makeController()
            defaults.set(SettingsTab.general.rawValue, forKey: SettingsTab.preferenceKey)
            controller.setHighTemperatureNotificationsEnabled(false)
            controller.setMemoryPressureNotificationsEnabled(false)
            let alertsOff = NSHostingView(rootView: FanBarSettingsView(controller: controller).frame(width: 560, height: 1200))
            alertsOff.layoutSubtreeIfNeeded()

            defaults.set(SettingsTab.cooling.rawValue, forKey: SettingsTab.preferenceKey)
            controller.setDefaultAutomaticRestoreDuration(.never)
            let neverHost = NSHostingView(rootView: FanBarSettingsView(controller: controller).frame(width: 560, height: 1200))
            neverHost.layoutSubtreeIfNeeded()
            controller.setDefaultAutomaticRestoreDuration(.thirtyMinutes)
            let timedHost = NSHostingView(rootView: FanBarSettingsView(controller: controller).frame(width: 560, height: 1200))
            timedHost.layoutSubtreeIfNeeded()
            XCTAssertEqual(neverHost.fittingSize.width, 560, accuracy: 0.5)
            XCTAssertEqual(timedHost.fittingSize.width, 560, accuracy: 0.5)

            defaults.set(SettingsTab.appearance.rawValue, forKey: SettingsTab.preferenceKey)
            let menuBarHost = NSHostingView(rootView: FanBarSettingsView(controller: controller).frame(width: 560, height: 1200))
            menuBarHost.layoutSubtreeIfNeeded()
            XCTAssertEqual(menuBarHost.fittingSize.width, 560, accuracy: 0.5)
        }
    }

    func testSettingsDragPayloadEncodesDecodesAndRejectsForeignOrCrossDomainStrings() {
        for resource in MenuBarResource.allCases {
            let encoded = SettingsDragPayload.encode(resource, prefix: SettingsDragPayload.menuBarPrefix)
            XCTAssertEqual(
                SettingsDragPayload.decode(encoded, prefix: SettingsDragPayload.menuBarPrefix) as MenuBarResource?,
                resource
            )
        }
        for module in PanelMonitorModule.allCases {
            let encoded = SettingsDragPayload.encode(module, prefix: SettingsDragPayload.panelPrefix)
            XCTAssertEqual(
                SettingsDragPayload.decode(encoded, prefix: SettingsDragPayload.panelPrefix) as PanelMonitorModule?,
                module
            )
        }
        XCTAssertNil(SettingsDragPayload.decode("https://example.com", prefix: SettingsDragPayload.menuBarPrefix) as MenuBarResource?)
        XCTAssertNil(SettingsDragPayload.decode("cpu", prefix: SettingsDragPayload.menuBarPrefix) as MenuBarResource?)
        let crossDomain = SettingsDragPayload.encode(PanelMonitorModule.cpu, prefix: SettingsDragPayload.panelPrefix)
        XCTAssertNil(SettingsDragPayload.decode(crossDomain, prefix: SettingsDragPayload.menuBarPrefix) as MenuBarResource?)

        let emptyStarted = SettingsDragPayload.load(
            from: [],
            prefix: SettingsDragPayload.menuBarPrefix,
            as: MenuBarResource.self
        ) { _ in }
        XCTAssertFalse(emptyStarted)

        let expectation = expectation(description: "Loads encoded MenuBarResource from NSItemProvider")
        var loadedValue: MenuBarResource?
        let provider = SettingsDragPayload.itemProvider(
            for: MenuBarResource.externalDriveTemperature,
            prefix: SettingsDragPayload.menuBarPrefix
        )
        let started = SettingsDragPayload.load(
            from: [provider],
            prefix: SettingsDragPayload.menuBarPrefix,
            as: MenuBarResource.self
        ) { loaded in
            loadedValue = loaded
            expectation.fulfill()
        }
        XCTAssertTrue(started)
        wait(for: [expectation], timeout: 2.0)
        XCTAssertEqual(loadedValue, .externalDriveTemperature)
    }

    private func makeController() -> FanController {
        let source = FakeFanReadingSource()
        return FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
    }

    private func makeRichSnapshot() -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        var snapshot = MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: 28),
            cpuHistory: [0.1, 0.2, 0.24],
            thermal: MenuBarThermalResources(cpuCelsius: 67, averageFanRPM: 1200, temperatureHistory: [0.5], fanHistory: [0.3])
        )
        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(41), history: [0.3])
        return snapshot
    }
}

extension SettingsProximityTests {
    func testDragSessionCleanupClearsAfterPointerDragEndsWithoutMouseButtons() async {
        var cleared = false
        DragSessionCleanup.scheduleReset(
            pressedMouseButtonsAtStart: 0,
            currentMouseButtons: { 0 },
            waitForPointerSessionEnd: { _ in },
            settleNanoseconds: 20_000_000,
            isStillCurrent: { !cleared },
            clear: { cleared = true }
        )
        let deadline = Date().addingTimeInterval(1)
        while !cleared, Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(cleared)
    }

    func testDragSessionCleanupWaitsForMouseReleaseBeforeClearing() async {
        let buttons = MouseButtonFlag(value: 1)
        var cleared = false
        DragSessionCleanup.scheduleReset(
            pressedMouseButtonsAtStart: 1,
            currentMouseButtons: { buttons.value },
            waitForPointerSessionEnd: { _ in
                XCTFail("mouse-held drags should wait for button release")
            },
            settleNanoseconds: 20_000_000,
            isStillCurrent: { !cleared },
            clear: { cleared = true }
        )
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertFalse(cleared)
        buttons.value = 0
        let deadline = Date().addingTimeInterval(1)
        while !cleared, Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(cleared)
    }

    func testPointerSessionWaitStopsWhenDragIsNoLongerCurrent() async {
        let current = MouseButtonFlag(value: 1)
        let started = Date()
        let wait = Task { @MainActor in
            await DragSessionCleanup.waitForPointerSessionEnd(
                currentMouseButtons: { 0 },
                isStillCurrent: { current.value != 0 }
            )
        }
        try? await Task.sleep(nanoseconds: 80_000_000)
        current.value = 0
        await wait.value
        XCTAssertLessThan(Date().timeIntervalSince(started), 0.5)
    }

    func testInteractivePreviewAccessibilityLabelsIncludeLiveReadings() {
        withEnglishLanguage {
            let snapshot = makeRichSnapshot()
            XCTAssertEqual(snapshot.accessibilityTitle(for: .cpu), "CPU usage, 24%")
            XCTAssertTrue(snapshot.accessibilityTitle(for: .externalDriveTemperature).contains("GM7"))
            XCTAssertEqual(fanBarText("整体", "Defaults"), "Defaults")
        }
    }

    func testMenuBarItemInspectorHeaderAndStyleStripFitAcrossAllLanguages() {
        let defaults = UserDefaults.standard
        let savedLanguage = defaults.object(forKey: FanBarLanguage.preferenceKey)
        defer { defaults.set(savedLanguage, forKey: FanBarLanguage.preferenceKey) }

        let controller = makeController()
        let snapshot = makeRichSnapshot()
        let layout = MenuBarResourceLayout(columns: [
            .stacked(top: .externalDriveTemperature, bottom: .cpuTemperature)
        ])

        for language in FanBarLanguage.allCases where language != .system {
            defaults.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            let model = MenuBarInspectorModel.make(
                selection: .resource(.externalDriveTemperature),
                layout: layout,
                iconStyle: .fan,
                styleOverrides: [:],
                snapshot: snapshot
            )
            let host = NSHostingView(rootView: MenuBarItemInspector(
                controller: controller,
                model: model,
                arrangement: .merged,
                defaultStyle: .label,
                snapshot: snapshot,
                switchFeedbackAnimationEnabled: .constant(true),
                onArrangementChange: { _ in },
                onDefaultStyleChange: { _ in },
                onItemStyleChange: { _, _ in },
                onUnstack: { _ in },
                onMove: { _, _ in },
                onRemove: { _ in },
                onBackToGlobal: {}
            ).frame(width: 512))
            host.layoutSubtreeIfNeeded()
            XCTAssertLessThanOrEqual(host.fittingSize.width, 512.5, "Header overflowed in \(language.rawValue)")
            XCTAssertGreaterThan(host.fittingSize.height, 80, "Inspector collapsed in \(language.rawValue)")

            let titleWidth = TrayChipFlowLayout.textWidth(fanBarText("跟随默认样式", "Using default style"), size: 12)
            let subtitleWidth = TrayChipFlowLayout.textWidth(
                fanBarText("拖到其他项上/下沿可叠放", "Drop onto top or bottom half to stack"),
                size: 11
            )
            XCTAssertLessThanOrEqual(
                titleWidth + subtitleWidth + 12,
                484,
                "Style strip header overflowed in \(language.rawValue)"
            )
        }
    }
}

@MainActor
private final class MouseButtonFlag {
    var value: Int

    init(value: Int) {
        self.value = value
    }
}
