import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

/// Live SwiftUI repaint checks when the temperature unit preference or the
/// resolved system unit changes. Host appearance, visibility and animations are
/// pinned so rotor animations cannot flake snapshot comparisons.
final class TemperatureUnitRefreshTests: XCTestCase {
    private var savedLanguage: Any?
    private var savedUnit: Any?
    private var savedTab: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        savedUnit = UserDefaults.standard.object(forKey: FanBarTemperatureUnit.preferenceKey)
        savedTab = UserDefaults.standard.object(forKey: SettingsTab.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarTemperatureUnit.celsius.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
        UserDefaults.standard.set(SettingsTab.general.rawValue, forKey: SettingsTab.preferenceKey)
    }

    override func tearDownWithError() throws {
        restore(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        restore(savedUnit, forKey: FanBarTemperatureUnit.preferenceKey)
        restore(savedTab, forKey: SettingsTab.preferenceKey)
        try super.tearDownWithError()
    }

    @MainActor
    func testViewsRepaintWhenTemperatureUnitPreferenceChanges() throws {
        let controller = makeController()
        let sample = makeSample()
        let usage = makeDiskUsage()
        let cases: [(String, () -> AnyView)] = [
            ("curve-editor", { AnyView(FanCurveEditorView(controller: controller)) }),
            ("chart", { AnyView(TemperatureChart(samples: [sample], range: .constant(.tenMinutes), alertThreshold: 90)) }),
            ("resources-disk", {
                AnyView(PanelResourceList(
                    usage: usage,
                    thermal: sample,
                    cpuHistory: [],
                    gpuHistory: [],
                    animates: false,
                    expanded: .constant(.disk)
                ))
            }),
            ("menu", { AnyView(FanMenu(controller: controller)) }),
            ("settings-general", { AnyView(FanBarSettingsView(controller: controller)) }),
            ("menu-bar-label", { AnyView(MenuBarStatusLabel(controller: controller, displayMode: .cpuTemperature)) })
        ]
        for (name, make) in cases {
            UserDefaults.standard.set(FanBarTemperatureUnit.celsius.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
            try assertRepaintMatchesFresh(
                name: name,
                initial: make(),
                mutate: { _ in
                    UserDefaults.standard.set(
                        FanBarTemperatureUnit.fahrenheit.rawValue,
                        forKey: FanBarTemperatureUnit.preferenceKey
                    )
                },
                fresh: make
            )
        }
    }

    @MainActor
    func testChildViewsRepaintWhenParentPassesUpdatedUnitUnderAutomaticPreference() throws {
        UserDefaults.standard.set(FanBarTemperatureUnit.system.rawValue, forKey: FanBarTemperatureUnit.preferenceKey)
        let sample = makeSample()
        let usage = makeDiskUsage()
        let cases: [(String, (FanBarTemperatureUnit) -> AnyView)] = [
            ("chart", { unit in
                AnyView(TemperatureChart(
                    samples: [sample],
                    range: .constant(.tenMinutes),
                    alertThreshold: 90,
                    temperatureUnit: unit
                ))
            }),
            ("resources-disk", { unit in
                AnyView(PanelResourceList(
                    usage: usage,
                    thermal: sample,
                    cpuHistory: [],
                    gpuHistory: [],
                    animates: false,
                    expanded: .constant(.disk),
                    temperatureUnit: unit
                ))
            })
        ]
        for (name, make) in cases {
            try assertRepaintMatchesFresh(
                name: name,
                initial: make(.celsius),
                mutate: { host in host.rootView = stabilized(make(.fahrenheit)) },
                fresh: { make(.fahrenheit) },
                requireChange: true
            )
        }
    }

    @MainActor
    private func assertRepaintMatchesFresh(
        name: String,
        initial: AnyView,
        mutate: (NSHostingView<AnyView>) -> Void,
        fresh makeFresh: () -> AnyView,
        requireChange: Bool = false
    ) throws {
        let frame = NSRect(x: 0, y: 0, width: 560, height: 640)
        let host = NSHostingView(rootView: stabilized(initial))
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        let referenceWindow = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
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
        let before = try LanguageRefreshRendering.snapshot(host)

        mutate(host)
        RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        host.layoutSubtreeIfNeeded()
        let actual = try LanguageRefreshRendering.snapshot(host)
        if requireChange {
            XCTAssertNotEqual(before, actual, "\(name) did not repaint when resolved unit changed")
        }

        let fresh = NSHostingView(rootView: stabilized(makeFresh()))
        fresh.frame = host.frame
        referenceWindow.contentView = fresh
        RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        fresh.layoutSubtreeIfNeeded()
        let expected = try LanguageRefreshRendering.snapshot(fresh)
        referenceWindow.contentView = nil

        if actual != expected {
            let difference = try LanguageRefreshRendering.difference(actual, expected)
            XCTAssertLessThan(difference, 0.03, "\(name) retained stale Celsius text after switching to Fahrenheit")
        }
    }

    @MainActor
    private func makeController() -> FanController {
        let source = FakeFanReadingSource(cpuCelsius: 65)
        return FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
    }

    private func makeSample() -> ThermalReading {
        ThermalReading(sampledAt: Date(), cpuCelsius: 65, gpuCelsius: 60, ssdCelsius: 42, cpuHottestCelsius: 70)
    }

    private func makeDiskUsage() -> SystemUsage {
        SystemUsage(disks: [
            DiskVolumeUsage(id: "/", name: "Macintosh HD", isInternal: true, usedBytes: 200_000_000_000, totalBytes: 500_000_000_000)
        ])
    }

    @MainActor
    private func stabilized(_ content: AnyView) -> AnyView {
        AnyView(
            content
                .environment(\.colorScheme, .light)
                .environment(\.isPanelVisible, false)
                .transaction {
                    $0.disablesAnimations = true
                    $0.animation = nil
                }
                .frame(width: 560, height: 640, alignment: .topLeading)
        )
    }

    private func restore(_ value: Any?, forKey key: String) {
        if let value {
            UserDefaults.standard.set(value, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
