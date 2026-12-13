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
    private func event(
        _ key: String,
        code: UInt16 = 0,
        flags: NSEvent.ModifierFlags = [],
        windowNumber: Int = 0
    ) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
            windowNumber: windowNumber, context: nil, characters: key, charactersIgnoringModifiers: key,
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

    func testSettingsWindowResigningKeyCancelsRecordingAndRestoresSavedShortcut() throws {
        let registrar = RecordingRegistrar()
        let manager = try makeManager(registrar)
        let old = MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: "a")
        manager.set(old)
        let center = NotificationCenter()
        let settingsWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let otherWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let monitor = FakeKeyMonitor()
        let recorder = MenuPanelShortcutRecorder(
            manager: manager,
            notificationCenter: center,
            installMonitor: monitor.install,
            removeMonitor: monitor.remove
        )
        recorder.attach(window: settingsWindow)
        recorder.start()
        XCTAssertTrue(recorder.isRecording)

        center.post(name: NSWindow.didResignKeyNotification, object: otherWindow)
        XCTAssertTrue(recorder.isRecording)

        center.post(name: NSWindow.didResignKeyNotification, object: settingsWindow)
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(monitor.removed, 1)
        XCTAssertEqual(manager.shortcut, old)
        XCTAssertEqual(registrar.registered, [old, old])
    }

    func testAppResigningActiveAndForeignWindowKeyDownRestoreSavedShortcut() throws {
        let registrar = RecordingRegistrar()
        let manager = try makeManager(registrar)
        let old = MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: "a")
        manager.set(old)
        let center = NotificationCenter()
        let settingsWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let otherWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        settingsWindow.orderBack(nil)
        otherWindow.orderBack(nil)
        defer {
            settingsWindow.orderOut(nil)
            otherWindow.orderOut(nil)
        }
        let monitor = FakeKeyMonitor()
        let recorder = MenuPanelShortcutRecorder(
            manager: manager,
            notificationCenter: center,
            activeWindow: { settingsWindow },
            installMonitor: monitor.install,
            removeMonitor: monitor.remove
        )

        recorder.start()
        center.post(name: NSApplication.didResignActiveNotification, object: nil)
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(monitor.removed, 1)
        XCTAssertEqual(registrar.registered, [old, old])

        recorder.start()
        let foreignEvent = try event("b", code: 11, flags: [.command, .option], windowNumber: otherWindow.windowNumber)
        let returned = monitor.handler?(foreignEvent)
        XCTAssertTrue(returned === foreignEvent)
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(monitor.removed, 2)
        XCTAssertEqual(manager.shortcut, old)
        XCTAssertEqual(registrar.registered, [old, old, old])

        recorder.start()
        recorder.clear()
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(monitor.removed, 3)
        XCTAssertNil(manager.shortcut)
        XCTAssertEqual(registrar.registered.count, 3)
    }
}
