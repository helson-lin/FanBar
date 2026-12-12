import AppKit
import Carbon
import Combine

struct MenuPanelShortcut: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let key: String

    var isValid: Bool {
        let allowed = UInt32(cmdKey | optionKey | controlKey | shiftKey)
        return keyCode <= 127 && !key.isEmpty && key.count <= 8
            && modifiers & ~allowed == 0 && modifiers & UInt32(cmdKey | optionKey | controlKey) != 0
    }

    var display: String {
        let flags: [(Int, String)] = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        return flags.filter { modifiers & UInt32($0.0) != 0 }.map(\.1).joined() + key.uppercased()
    }

    static func from(_ event: NSEvent) -> Self? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        let shortcut = Self(keyCode: UInt32(event.keyCode), modifiers: modifiers, key: event.charactersIgnoringModifiers ?? "")
        return shortcut.isValid && shortcut.key.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
            ? shortcut : nil
    }
}

@MainActor
protocol MenuPanelShortcutRegistering: AnyObject {
    func register(_ shortcut: MenuPanelShortcut) -> Bool
    func unregister()
}

@MainActor
final class MenuPanelShortcutManager: ObservableObject {
    static let shared = MenuPanelShortcutManager(registrar: CarbonMenuPanelShortcutRegistrar())
    static let preferenceKey = "menuPanelShortcut"
    @Published private(set) var shortcut: MenuPanelShortcut?
    @Published private(set) var registrationFailed = false
    private let registrar: MenuPanelShortcutRegistering
    private let defaults: UserDefaults

    init(registrar: MenuPanelShortcutRegistering, defaults: UserDefaults = .standard) {
        self.registrar = registrar
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.preferenceKey),
           let saved = try? JSONDecoder().decode(MenuPanelShortcut.self, from: data), saved.isValid {
            shortcut = saved
            registrationFailed = !registrar.register(saved)
        }
    }

    func suspend() {
        registrar.unregister()
    }

    func resume() {
        if let shortcut { registrationFailed = !registrar.register(shortcut) }
    }

    func set(_ value: MenuPanelShortcut?) {
        guard value?.isValid != false else { return }
        registrar.unregister()
        shortcut = value
        registrationFailed = value.map { !registrar.register($0) } ?? false
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: Self.preferenceKey)
        } else {
            defaults.removeObject(forKey: Self.preferenceKey)
        }
    }
}

@MainActor
final class CarbonMenuPanelShortcutRegistrar: MenuPanelShortcutRegistering {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var identifier = EventHotKeyID()
            guard let event, GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier
            ) == noErr, identifier.signature == 0x4642_4152, identifier.id == 1 else {
                return OSStatus(eventNotHandledErr)
            }
            Task { @MainActor in LegacyStatusItemController.shared.toggleFromShortcut() }
            return noErr
        }, 1, &event, nil, &handler)
    }

    func register(_ shortcut: MenuPanelShortcut) -> Bool {
        guard handler != nil else { return false }
        let identifier = EventHotKeyID(signature: 0x4642_4152, id: 1)
        return RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, identifier, GetApplicationEventTarget(), 0, &hotKey) == noErr
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }
}
