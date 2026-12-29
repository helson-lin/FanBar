import AppKit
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
    private func openDeletionSheet() throws -> DeletionSheet {
        let controller = FanController(
            notificationCenter: nil, widgetSnapshotDestination: .disabled,
            makeReadingSource: { FakeFanReadingSource() }, refreshInterval: nil
        )
        let preset = try XCTUnwrap(controller.createCustomPreset(name: "Night", symbol: .moon, copying: .builtIn(.silent)))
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
        window.endSheet(try XCTUnwrap(window.attachedSheet), returnCode: response)
        let end = Date().addingTimeInterval(2)
        while window.attachedSheet != nil, Date() < end {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
}
