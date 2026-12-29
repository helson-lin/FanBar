import AppKit
import FanBarShared
import XCTest
@testable import FanBar

/// The curve is driven by the refresh timer, so a dialog or an open menu must not stop it.
final class RefreshDuringModalsTests: XCTestCase {
    private final class CountingSource: FanReadingSource {
        private let base = FakeFanReadingSource()
        var samples = 0

        func fans() throws -> [FanReading] {
            try base.fans()
        }

        func thermalReading(at date: Date) -> ThermalReading {
            samples += 1
            return base.thermalReading(at: date)
        }
    }

    private struct DeletionSheet {
        let controller: FanController
        let preset: CoolingPresetID
        let window: NSWindow

        @MainActor var presetExists: Bool {
            controller.allPresets.contains { $0.id == preset }
        }
    }

    private static let touchedKeys = [
        CustomCoolingPresetStore.preferenceKey,
        CoolingPresetPreferences.preferenceKey,
        CoolingPresetPreferences.legacyPreferenceKey,
        FanCurvePreferences.selectionKey,
        FanCurvePreferences.selectionTokenKey,
        FanCurvePreferences.slotsKey,
        FanCurvePreferences.legacyProfileKey
    ]
    private var savedDefaults: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        savedDefaults = [:]
        for key in Self.touchedKeys {
            savedDefaults[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    override func tearDown() {
        for key in Self.touchedKeys {
            UserDefaults.standard.set(savedDefaults[key], forKey: key)
        }
        super.tearDown()
    }

    @MainActor
    func testSamplingContinuesWhileADialogIsOpen() {
        XCTAssertGreaterThanOrEqual(samplesTaken(in: .modalPanel), 3)
    }

    @MainActor
    func testSamplingContinuesWhileAMenuIsTracked() {
        XCTAssertGreaterThanOrEqual(samplesTaken(in: .eventTracking), 3)
    }

    /// A dialog opened from a main-queue block holds the main queue until it closes.
    @MainActor
    func testSamplingContinuesInADialogOpenedFromTheMainQueue() {
        var samples = 0
        let closed = expectation(description: "dialog closed")
        DispatchQueue.main.async {
            samples = self.samplesTaken(in: .modalPanel)
            closed.fulfill()
        }
        wait(for: [closed], timeout: 10)
        XCTAssertGreaterThanOrEqual(samples, 3)
    }

    @MainActor
    func testDeletionSheetRemovesThePresetOnlyAfterConfirmation() throws {
        let sheet = try openDeletionSheet()
        XCTAssertTrue(sheet.presetExists)

        try answer(.alertSecondButtonReturn, in: sheet.window)
        XCTAssertFalse(sheet.presetExists)
    }

    @MainActor
    func testCancellingTheDeletionSheetKeepsThePreset() throws {
        let sheet = try openDeletionSheet()

        try answer(.alertFirstButtonReturn, in: sheet.window)
        XCTAssertTrue(sheet.presetExists)
    }

    @MainActor
    func testDeletionCannotInvalidateAnInFlightActivation() throws {
        let helper = FakeFanControlClient()
        let sheet = try openDeletionSheet(helper: helper)
        let controller = sheet.controller
        var pending: CheckedContinuation<Void, Never>?
        helper.beforeFractionWrite = { await withCheckedContinuation { pending = $0 } }
        defer { pending?.resume() }

        controller.setCoolingPreset(sheet.preset)
        waitUntil { pending != nil }
        XCTAssertTrue(controller.isBusy)
        let buttons = try sheetViews(in: sheet.window).compactMap { $0 as? NSButton }
        let delete = try XCTUnwrap(buttons.first { $0.title == fanBarText("删除", "Delete") })
        XCTAssertFalse(delete.isEnabled)
        controller.deleteCustomPreset(sheet.preset)
        XCTAssertTrue(sheet.presetExists)

        helper.beforeFractionWrite = nil
        pending?.resume()
        pending = nil
        waitUntil { !controller.isBusy }
        XCTAssertTrue(delete.isEnabled)
        XCTAssertEqual(controller.curveCoolingPreset, sheet.preset)
        XCTAssertEqual(helper.fractionWrites, [controller.curveProfile.fraction(at: 95)])
        try answer(.alertFirstButtonReturn, in: sheet.window)
        XCTAssertTrue(sheet.presetExists)
    }

    @MainActor
    func testActivationRequiresConfirmationOfSwitchToBalanced() throws {
        let helper = FakeFanControlClient()
        let sheet = try openDeletionSheet(helper: helper)
        sheet.controller.setCoolingPreset(sheet.preset)
        waitUntil { !sheet.controller.isBusy }
        XCTAssertEqual(sheet.controller.mode, .temperatureCurve)

        try answer(.alertSecondButtonReturn, in: sheet.window)
        XCTAssertTrue(sheet.presetExists)
        XCTAssertEqual(sheet.controller.curveCoolingPreset, sheet.preset)
        try assertWarning(in: sheet.window, running: true, startup: false)

        try answer(.alertSecondButtonReturn, in: sheet.window)
        XCTAssertFalse(sheet.presetExists)
        XCTAssertEqual(sheet.controller.curveCoolingPreset, .fallback)
        waitUntil { helper.fractionWrites.count == 2 }
        XCTAssertEqual(helper.fractionWrites.last, FanCoolingPreset.balanced.factoryCurve.fraction(at: 95))
    }

    @MainActor
    func testCancellingUpdatedWarningPreservesStartupPreset() throws {
        let sheet = try openDeletionSheet()
        sheet.controller.setStartupCoolingPreset(sheet.preset)
        try answer(.alertSecondButtonReturn, in: sheet.window)
        try assertWarning(in: sheet.window, running: false, startup: true)

        try answer(.alertFirstButtonReturn, in: sheet.window)
        XCTAssertTrue(sheet.presetExists)
        XCTAssertEqual(sheet.controller.startupCoolingPreset, sheet.preset)
    }

    @MainActor
    private func sheetViews(in window: NSWindow) throws -> [NSView] {
        func descendants(_ view: NSView) -> [NSView] {
            [view] + view.subviews.flatMap { descendants($0) }
        }
        return try descendants(XCTUnwrap(window.attachedSheet?.contentView))
    }

    @MainActor
    private func assertWarning(in window: NSWindow, running: Bool, startup: Bool) throws {
        waitUntil { window.attachedSheet != nil }
        let texts = try sheetViews(in: window).compactMap { ($0 as? NSTextField)?.stringValue }
        XCTAssertTrue(texts.contains(CustomPresetDeletion.informativeText(isRunning: running, isStartupPreset: startup)))
    }

    @MainActor
    private func waitUntil(_ condition: () -> Bool) {
        let end = Date().addingTimeInterval(2)
        while !condition(), Date() < end {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        XCTAssertTrue(condition())
    }

    /// Runs the main loop in one mode only, as AppKit does for a dialog or a menu.
    @MainActor
    private func samplesTaken(in mode: RunLoop.Mode) -> Int {
        _ = NSApplication.shared
        let source = CountingSource()
        let controller = FanController(
            fixedRPMDefaults: nil,
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: 0.05,
            observeMemoryPressure: false
        )
        source.samples = 0
        let end = Date().addingTimeInterval(1)
        while source.samples < 3, Date() < end {
            RunLoop.main.run(mode: mode, before: Date().addingTimeInterval(0.05))
        }
        withExtendedLifetime(controller) {}
        return source.samples
    }

    @MainActor
    private func openDeletionSheet(helper: FakeFanControlClient = FakeFanControlClient()) throws -> DeletionSheet {
        let controller = FanController(
            notificationCenter: nil, widgetSnapshotDestination: .disabled,
            makeReadingSource: { FakeFanReadingSource(cpuCelsius: 95) }, readUsage: { SystemUsage() },
            refreshInterval: nil,
            startupPresetRuntime: StartupPresetRuntime(readHelperStatus: { .enabled }, skipHelperMigration: true),
            helperClient: helper
        )
        let preset = try XCTUnwrap(controller.createCustomPreset(name: "Night", symbol: .moon, copying: .builtIn(.silent)))
        controller.selectCoolingCurvePreset(.fallback)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        addTeardownBlock { @MainActor in window.orderOut(nil) }
        CustomPresetDeletion.confirm(controller: controller, preset: preset, in: window)
        return DeletionSheet(controller: controller, preset: preset, window: window)
    }

    @MainActor
    private func answer(_ response: NSApplication.ModalResponse, in window: NSWindow) throws {
        let original = try XCTUnwrap(window.attachedSheet)
        window.endSheet(original, returnCode: response)
        waitUntil { window.attachedSheet !== original }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
}
