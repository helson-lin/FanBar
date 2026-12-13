import AppKit
import Carbon
import FanBarShared
import Foundation
import SwiftUI
import XCTest
@testable import FanBar

@MainActor
private final class FakeShortcutRegistrar: MenuPanelShortcutRegistering {
    var succeeds = true
    var registered: [MenuPanelShortcut] = []
    var unregisterCount = 0

    func register(_ shortcut: MenuPanelShortcut) -> Bool {
        registered.append(shortcut)
        return succeeds
    }

    func unregister() {
        unregisterCount += 1
    }
}

@MainActor
final class MenuPanelShortcutTests: XCTestCase {
    private let shortcut = MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey | shiftKey), key: "a")

    private func defaults() throws -> UserDefaults {
        let name = "MenuPanelShortcutTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return defaults
    }

    func testShortcutPersistsAndRegistersOnRestart() throws {
        let storage = try defaults()
        let registrar = FakeShortcutRegistrar()
        let manager = MenuPanelShortcutManager(registrar: registrar, defaults: storage)
        XCTAssertNil(manager.shortcut)
        manager.set(shortcut)
        XCTAssertEqual(shortcut.display, "⇧⌘A")
        let restarted = MenuPanelShortcutManager(registrar: registrar, defaults: storage)
        XCTAssertEqual(restarted.shortcut, shortcut)
        XCTAssertEqual(registrar.registered, [shortcut, shortcut])
        XCTAssertFalse(restarted.registrationFailed)
    }

    func testConflictIsReportedAndClearUnregistersAndRemovesPreference() throws {
        let storage = try defaults()
        let registrar = FakeShortcutRegistrar()
        registrar.succeeds = false
        let manager = MenuPanelShortcutManager(registrar: registrar, defaults: storage)
        manager.set(shortcut)
        XCTAssertTrue(manager.registrationFailed)
        XCTAssertEqual(manager.shortcut, shortcut)
        manager.set(nil)
        XCTAssertNil(manager.shortcut)
        XCTAssertFalse(manager.registrationFailed)
        XCTAssertNil(storage.data(forKey: MenuPanelShortcutManager.preferenceKey))
        XCTAssertEqual(registrar.unregisterCount, 2)
    }

    func testInvalidSavedShortcutIsIgnored() throws {
        let storage = try defaults()
        let invalidCases = [
            MenuPanelShortcut(keyCode: 0, modifiers: 0, key: "a"),
            MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: "\n"),
            MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: " "),
            MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: " a "),
            MenuPanelShortcut(keyCode: 0, modifiers: UInt32(cmdKey), key: "\u{F704}"),
        ]
        for invalid in invalidCases {
            storage.set(try JSONEncoder().encode(invalid), forKey: MenuPanelShortcutManager.preferenceKey)
            let registrar = FakeShortcutRegistrar()
            let manager = MenuPanelShortcutManager(registrar: registrar, defaults: storage)
            XCTAssertNil(manager.shortcut)
            XCTAssertTrue(registrar.registered.isEmpty)
            manager.set(invalid)
            XCTAssertNil(manager.shortcut)
        }
    }

    func testRecordingRequiresCommandOptionOrControlAndIgnoresControlCharacters() throws {
        func event(_ key: String, code: UInt16 = 0, flags: NSEvent.ModifierFlags) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: 0, context: nil, characters: key, charactersIgnoringModifiers: key,
                isARepeat: false, keyCode: code
            ))
        }
        XCTAssertNil(MenuPanelShortcut.from(try event("a", flags: .shift)))
        XCTAssertNil(MenuPanelShortcut.from(try event("\r", flags: .command)))
        XCTAssertNil(MenuPanelShortcut.from(try event("\u{F704}", flags: .command)))
        let recorded = try XCTUnwrap(MenuPanelShortcut.from(try event("a", flags: [.command, .shift])))
        XCTAssertEqual(recorded, shortcut)
    }

    func testSpecialKeysRecordWithReadableDisplayAndSpokenNames() throws {
        struct Case {
            let code: Int
            let raw: String
            let flags: NSEvent.ModifierFlags
            let display: String
            let spoken: String
        }
        let cases = [
            Case(code: kVK_Space, raw: " ", flags: [.option, .command], display: "⌥⌘Space", spoken: "Option Command Space"),
            Case(code: kVK_F1, raw: "\u{F704}", flags: .command, display: "⌘F1", spoken: "Command F1"),
            Case(code: kVK_F12, raw: "\u{F70F}", flags: [.control, .option], display: "⌃⌥F12", spoken: "Control Option F12"),
            Case(code: kVK_LeftArrow, raw: "\u{F702}", flags: [.option, .command], display: "⌥⌘←", spoken: "Option Command Left Arrow"),
            Case(code: kVK_RightArrow, raw: "\u{F703}", flags: [.option, .command], display: "⌥⌘→", spoken: "Option Command Right Arrow"),
            Case(code: kVK_UpArrow, raw: "\u{F700}", flags: [.option, .command], display: "⌥⌘↑", spoken: "Option Command Up Arrow"),
            Case(code: kVK_DownArrow, raw: "\u{F701}", flags: [.option, .command], display: "⌥⌘↓", spoken: "Option Command Down Arrow"),
            Case(code: kVK_Home, raw: "\u{F729}", flags: .command, display: "⌘Home", spoken: "Command Home"),
            Case(code: kVK_End, raw: "\u{F72B}", flags: .command, display: "⌘End", spoken: "Command End"),
            Case(code: kVK_PageUp, raw: "\u{F72C}", flags: [.control, .command], display: "⌃⌘Page Up", spoken: "Control Command Page Up"),
            Case(
                code: kVK_PageDown,
                raw: "\u{F72D}",
                flags: [.control, .command],
                display: "⌃⌘Page Down",
                spoken: "Control Command Page Down"
            ),
            Case(code: kVK_Return, raw: "\r", flags: [.option, .command], display: "⌥⌘↩", spoken: "Option Command Return"),
            Case(code: kVK_ForwardDelete, raw: "\u{F728}", flags: .command, display: "⌘⌦", spoken: "Command Forward Delete"),
        ]
        for item in cases {
            let keyEvent = try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: item.flags, timestamp: 0,
                windowNumber: 0, context: nil, characters: item.raw, charactersIgnoringModifiers: item.raw,
                isARepeat: false, keyCode: UInt16(item.code)
            ))
            let recorded = try XCTUnwrap(MenuPanelShortcut.from(keyEvent))
            XCTAssertTrue(recorded.isValid)
            XCTAssertEqual(recorded.display, item.display)
            XCTAssertEqual(recorded.accessibilityDisplay, item.spoken)
        }
    }

    func testCarbonRegistrarRequestsExclusiveRegistrationAndReportsConflict() throws {
        XCTAssertEqual(CarbonMenuPanelShortcutRegistrar.registrationOptions, OptionBits(kEventHotKeyExclusive))
        var capturedOptions: [OptionBits] = []
        var nextStatus = OSStatus(eventHotKeyExistsErr)
        var unregisteredCount = 0
        let fakeHandle = OpaquePointer(bitPattern: 0x1234)
        let registrar = CarbonMenuPanelShortcutRegistrar(
            handlerInstalled: true,
            registerHotKey: { _, _, _, _, options, outRef in
                capturedOptions.append(options)
                if nextStatus == noErr { outRef?.pointee = fakeHandle }
                return nextStatus
            },
            unregisterHotKey: { handle in
                XCTAssertEqual(handle, fakeHandle)
                unregisteredCount += 1
                return noErr
            }
        )
        let manager = MenuPanelShortcutManager(registrar: registrar, defaults: try defaults())
        manager.set(shortcut)
        XCTAssertTrue(manager.registrationFailed)
        XCTAssertEqual(capturedOptions, [OptionBits(kEventHotKeyExclusive)])
        XCTAssertEqual(unregisteredCount, 0)

        nextStatus = noErr
        manager.set(shortcut)
        XCTAssertFalse(manager.registrationFailed)
        manager.set(nil)
        XCTAssertEqual(unregisteredCount, 1)

        let noHandlerRegistrar = CarbonMenuPanelShortcutRegistrar(
            handlerInstalled: false,
            registerHotKey: { _, _, _, _, _, _ in
                XCTFail("registerHotKey should not run without an installed handler")
                return noErr
            }
        )
        XCTAssertFalse(noHandlerRegistrar.register(shortcut))
    }

    func testShortcutPresentationProvidesLocalizedActionLabelsAndReadableValue() {
        let defaults = UserDefaults.standard
        let original = defaults.object(forKey: FanBarLanguage.preferenceKey)
        defer { defaults.set(original, forKey: FanBarLanguage.preferenceKey) }
        defaults.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)

        let empty = MenuPanelShortcutPresentation(shortcut: nil, isRecording: false, registrationFailed: false)
        XCTAssertEqual(empty.buttonTitle, "Record shortcut")
        XCTAssertEqual(empty.buttonAccessibilityLabel, "Record shortcut")
        XCTAssertEqual(empty.buttonAccessibilityValue, "")
        XCTAssertFalse(empty.showsClearButton)

        let spaceShortcut = MenuPanelShortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey | cmdKey), key: "Space")
        let saved = MenuPanelShortcutPresentation(shortcut: spaceShortcut, isRecording: false, registrationFailed: true)
        XCTAssertEqual(saved.buttonTitle, "⌥⌘Space")
        XCTAssertEqual(saved.buttonAccessibilityLabel, "Change shortcut")
        XCTAssertEqual(saved.buttonAccessibilityValue, "Option Command Space")
        XCTAssertEqual(saved.clearAccessibilityLabel, "Clear shortcut")
        XCTAssertTrue(saved.showsClearButton)
        XCTAssertEqual(saved.detail, "Shortcut unavailable. Choose another combination.")

        let recording = MenuPanelShortcutPresentation(shortcut: spaceShortcut, isRecording: true, registrationFailed: false)
        XCTAssertEqual(recording.buttonTitle, "Cancel")
        XCTAssertEqual(recording.buttonAccessibilityLabel, "Cancel shortcut recording")
        XCTAssertEqual(recording.buttonAccessibilityValue, "")
        XCTAssertTrue(recording.showsRecordingPrompt)

        defaults.set(FanBarLanguage.chinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        let savedZH = MenuPanelShortcutPresentation(shortcut: spaceShortcut, isRecording: false, registrationFailed: false)
        XCTAssertEqual(savedZH.buttonAccessibilityLabel, "更改快捷键")
        XCTAssertEqual(savedZH.clearAccessibilityLabel, "清除快捷键")
    }

    func testSuspendingAndResumingRestoresRegistrationAndReportsFailure() throws {
        let registrar = FakeShortcutRegistrar()
        let manager = MenuPanelShortcutManager(registrar: registrar, defaults: try defaults())
        manager.set(shortcut)
        manager.suspend()
        registrar.succeeds = false
        manager.resume()
        XCTAssertTrue(manager.registrationFailed)
        XCTAssertEqual(registrar.registered, [shortcut, shortcut])
        XCTAssertEqual(registrar.unregisterCount, 2)
    }

    func testShortcutSettingsRepaintWhenOnlyTheInterfaceLanguageChanges() throws {
        let manager = MenuPanelShortcutManager(registrar: FakeShortcutRegistrar(), defaults: try defaults())
        let defaults = UserDefaults.standard
        let original = defaults.object(forKey: FanBarLanguage.preferenceKey)
        defer { defaults.set(original, forKey: FanBarLanguage.preferenceKey) }
        defaults.set(FanBarLanguage.french.rawValue, forKey: FanBarLanguage.preferenceKey)

        func makeHost() -> NSView {
            NSHostingView(rootView: MenuPanelShortcutSettings(manager: manager)
                .frame(width: 512, height: 180)
                .environment(\.locale, Locale(identifier: "en_US_POSIX")))
        }

        let host = makeHost()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 512, height: 180),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.contentView = host
        window.orderBack(nil)
        defer {
            window.orderOut(nil)
            window.contentView = nil
        }

        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        let before = try LanguageRefreshRendering.snapshot(host)
        defaults.set(FanBarLanguage.chinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        let actual = try LanguageRefreshRendering.snapshot(host)

        let fresh = makeHost()
        window.contentView = fresh
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        let expected = try LanguageRefreshRendering.snapshot(fresh)
        XCTAssertGreaterThan(try LanguageRefreshRendering.difference(before, expected), 0.03)
        XCTAssertLessThan(try LanguageRefreshRendering.difference(actual, expected), 0.03)
    }

    func testShortcutSettingsFitInSupportedLanguagesWithConflict() throws {
        let storage = try defaults()
        let registrar = FakeShortcutRegistrar()
        registrar.succeeds = false
        let manager = MenuPanelShortcutManager(registrar: registrar, defaults: storage)
        manager.set(shortcut)
        let original = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        defer { UserDefaults.standard.set(original, forKey: FanBarLanguage.preferenceKey) }
        for language in [FanBarLanguage.chinese, .traditionalChinese, .english, .japanese, .russian, .french, .korean] {
            UserDefaults.standard.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            let host = NSHostingView(rootView: MenuPanelShortcutSettings(manager: manager).frame(width: 512))
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 512, height: 180),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.contentView = host
            window.orderBack(nil)
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            host.layoutSubtreeIfNeeded()
            XCTAssertLessThan(host.fittingSize.height, 180, language.rawValue)
            XCTAssertGreaterThan(host.fittingSize.height, 0, language.rawValue)
            window.orderOut(nil)
            window.contentView = nil
        }
    }
}
