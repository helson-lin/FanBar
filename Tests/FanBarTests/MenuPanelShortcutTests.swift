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
        let invalid = MenuPanelShortcut(keyCode: 0, modifiers: 0, key: "a")
        storage.set(try JSONEncoder().encode(invalid), forKey: MenuPanelShortcutManager.preferenceKey)
        let registrar = FakeShortcutRegistrar()
        let manager = MenuPanelShortcutManager(registrar: registrar, defaults: storage)
        XCTAssertNil(manager.shortcut)
        XCTAssertTrue(registrar.registered.isEmpty)
        manager.set(invalid)
        XCTAssertNil(manager.shortcut)
    }

    func testRecordingRequiresCommandOptionOrControlAndIgnoresControlCharacters() throws {
        func event(_ key: String, flags: NSEvent.ModifierFlags) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: 0, context: nil, characters: key, charactersIgnoringModifiers: key,
                isARepeat: false, keyCode: 0
            ))
        }
        XCTAssertNil(MenuPanelShortcut.from(try event("a", flags: .shift)))
        XCTAssertNil(MenuPanelShortcut.from(try event("\r", flags: .command)))
        let recorded = try XCTUnwrap(MenuPanelShortcut.from(try event("a", flags: [.command, .shift])))
        XCTAssertEqual(recorded, shortcut)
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
