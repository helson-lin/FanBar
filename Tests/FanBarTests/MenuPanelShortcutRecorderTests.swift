import AppKit
import Carbon
import XCTest
@testable import FanBar

@MainActor
private final class RecordingRegistrar: MenuPanelShortcutRegistering {
    var registered: [MenuPanelShortcut] = []
    var unregisterCount = 0
    func register(_ shortcut: MenuPanelShortcut) -> Bool {
        registered.append(shortcut)
        return true
    }

    func unregister() {
        unregisterCount += 1
    }
}

@MainActor
private final class FakeKeyMonitor {
    var handler: MenuPanelShortcutRecorder.EventHandler?
    var removed = 0
    var canInstall = true
    func install(_ handler: @escaping MenuPanelShortcutRecorder.EventHandler) -> Any? {
        guard canInstall else { return nil }
        self.handler = handler
        return 1
    }

    func remove(_: Any) {
        removed += 1
        handler = nil
    }
}

@MainActor
final class MenuPanelShortcutRecorderTests: XCTestCase {
    private func event(_ key: String, code: UInt16 = 0, flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
            windowNumber: 0, context: nil, characters: key, charactersIgnoringModifiers: key,
            isARepeat: false, keyCode: code
        ))
    }

    private func makeManager(_ registrar: RecordingRegistrar) throws -> MenuPanelShortcutManager {
        let name = "MenuPanelShortcutRecorderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return MenuPanelShortcutManager(registrar: registrar, defaults: defaults)
    }

    func testRecordingIgnoresInvalidKeysThenReplacesShortcutWithoutRestoringOldOne() throws {
        let registrar = RecordingRegistrar()
        let manager = try makeManager(registrar)
        let old = MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: "a")
        manager.set(old)
        let monitor = FakeKeyMonitor()
        let recorder = MenuPanelShortcutRecorder(manager: manager, installMonitor: monitor.install, removeMonitor: monitor.remove)
        recorder.start()
        recorder.start()
        XCTAssertTrue(recorder.isRecording)
        XCTAssertNil(monitor.handler?(try event("b")))
        XCTAssertTrue(recorder.isRecording)
        XCTAssertEqual(manager.shortcut, old)
        XCTAssertNil(monitor.handler?(try event("b", code: 11, flags: [.option, .control])))
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(monitor.removed, 1)
        XCTAssertEqual(manager.shortcut, MenuPanelShortcut(keyCode: 11, modifiers: UInt32(optionKey | controlKey), key: "b"))
        XCTAssertEqual(registrar.registered.count, 2)
        XCTAssertEqual(registrar.unregisterCount, 3)
    }

    func testEscapeAndMonitorFailureRestorePreviousShortcut() throws {
        let registrar = RecordingRegistrar()
        let manager = try makeManager(registrar)
        let old = MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: "a")
        manager.set(old)
        let monitor = FakeKeyMonitor()
        let recorder = MenuPanelShortcutRecorder(manager: manager, installMonitor: monitor.install, removeMonitor: monitor.remove)
        recorder.start()
        XCTAssertNil(monitor.handler?(try event("\u{1b}", code: 53)))
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(manager.shortcut, old)
        XCTAssertEqual(monitor.removed, 1)
        monitor.canInstall = false
        recorder.start()
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(monitor.removed, 1)
        XCTAssertEqual(registrar.registered, [old, old, old])
        recorder.cancel()
        XCTAssertEqual(registrar.registered.count, 3)
    }
}
