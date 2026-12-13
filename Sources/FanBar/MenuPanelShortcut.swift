import AppKit
import Carbon
import Combine

struct MenuPanelShortcut: Codable, Equatable {
    private struct SpecialKey {
        let display: String
        let spoken: String
    }

    private static let allowedModifiers = UInt32(cmdKey | optionKey | controlKey | shiftKey)
    private static let requiredModifiers = UInt32(cmdKey | optionKey | controlKey)
    private static let displayModifiers: [(Int, String)] = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
    private static let spokenModifiers: [(Int, String)] = [
        (controlKey, "Control"),
        (optionKey, "Option"),
        (shiftKey, "Shift"),
        (cmdKey, "Command"),
    ]
    private static let specialKeys: [UInt32: SpecialKey] = [
        UInt32(kVK_Return): SpecialKey(display: "↩", spoken: "Return"),
        UInt32(kVK_ANSI_KeypadEnter): SpecialKey(display: "⌤", spoken: "Enter"),
        UInt32(kVK_Tab): SpecialKey(display: "⇥", spoken: "Tab"),
        UInt32(kVK_Space): SpecialKey(display: "Space", spoken: "Space"),
        UInt32(kVK_Delete): SpecialKey(display: "⌫", spoken: "Delete"),
        UInt32(kVK_ForwardDelete): SpecialKey(display: "⌦", spoken: "Forward Delete"),
        UInt32(kVK_Help): SpecialKey(display: "Help", spoken: "Help"),
        UInt32(kVK_Home): SpecialKey(display: "Home", spoken: "Home"),
        UInt32(kVK_End): SpecialKey(display: "End", spoken: "End"),
        UInt32(kVK_PageUp): SpecialKey(display: "Page Up", spoken: "Page Up"),
        UInt32(kVK_PageDown): SpecialKey(display: "Page Down", spoken: "Page Down"),
        UInt32(kVK_LeftArrow): SpecialKey(display: "←", spoken: "Left Arrow"),
        UInt32(kVK_RightArrow): SpecialKey(display: "→", spoken: "Right Arrow"),
        UInt32(kVK_UpArrow): SpecialKey(display: "↑", spoken: "Up Arrow"),
        UInt32(kVK_DownArrow): SpecialKey(display: "↓", spoken: "Down Arrow"),
        UInt32(kVK_F1): SpecialKey(display: "F1", spoken: "F1"),
        UInt32(kVK_F2): SpecialKey(display: "F2", spoken: "F2"),
        UInt32(kVK_F3): SpecialKey(display: "F3", spoken: "F3"),
        UInt32(kVK_F4): SpecialKey(display: "F4", spoken: "F4"),
        UInt32(kVK_F5): SpecialKey(display: "F5", spoken: "F5"),
        UInt32(kVK_F6): SpecialKey(display: "F6", spoken: "F6"),
        UInt32(kVK_F7): SpecialKey(display: "F7", spoken: "F7"),
        UInt32(kVK_F8): SpecialKey(display: "F8", spoken: "F8"),
        UInt32(kVK_F9): SpecialKey(display: "F9", spoken: "F9"),
        UInt32(kVK_F10): SpecialKey(display: "F10", spoken: "F10"),
        UInt32(kVK_F11): SpecialKey(display: "F11", spoken: "F11"),
        UInt32(kVK_F12): SpecialKey(display: "F12", spoken: "F12"),
        UInt32(kVK_F13): SpecialKey(display: "F13", spoken: "F13"),
        UInt32(kVK_F14): SpecialKey(display: "F14", spoken: "F14"),
        UInt32(kVK_F15): SpecialKey(display: "F15", spoken: "F15"),
        UInt32(kVK_F16): SpecialKey(display: "F16", spoken: "F16"),
        UInt32(kVK_F17): SpecialKey(display: "F17", spoken: "F17"),
        UInt32(kVK_F18): SpecialKey(display: "F18", spoken: "F18"),
        UInt32(kVK_F19): SpecialKey(display: "F19", spoken: "F19"),
        UInt32(kVK_F20): SpecialKey(display: "F20", spoken: "F20"),
    ]

    let keyCode: UInt32
    let modifiers: UInt32
    let key: String

    var isValid: Bool {
        keyCode <= 127
            && Self.isValidKeyLabel(key)
            && modifiers & ~Self.allowedModifiers == 0
            && modifiers & Self.requiredModifiers != 0
    }

    var display: String {
        let prefix = Self.displayModifiers
            .filter { modifiers & UInt32($0.0) != 0 }
            .map(\.1)
            .joined()
        return prefix + (Self.specialKeys[keyCode]?.display ?? key.uppercased())
    }

    var accessibilityDisplay: String {
        let parts = Self.spokenModifiers
            .filter { modifiers & UInt32($0.0) != 0 }
            .map(\.1) + [Self.specialKeys[keyCode]?.spoken ?? key.uppercased()]
        return parts.joined(separator: " ")
    }

    static func from(_ event: NSEvent) -> Self? {
        let keyCode = UInt32(event.keyCode)
        let key = specialKeys[keyCode]?.display ?? (event.charactersIgnoringModifiers ?? "")
        let shortcut = Self(keyCode: keyCode, modifiers: carbonModifiers(from: event.modifierFlags), key: key)
        return shortcut.isValid ? shortcut : nil
    }

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        let relevant = flags.intersection(.deviceIndependentFlagsMask)
        var modifiers: UInt32 = 0
        if relevant.contains(.command) { modifiers |= UInt32(cmdKey) }
        if relevant.contains(.option) { modifiers |= UInt32(optionKey) }
        if relevant.contains(.control) { modifiers |= UInt32(controlKey) }
        if relevant.contains(.shift) { modifiers |= UInt32(shiftKey) }
        return modifiers
    }

    private static func isValidKeyLabel(_ key: String) -> Bool {
        guard !key.isEmpty, key.count <= 16 else { return false }
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed == key, !trimmed.isEmpty else { return false }
        return key.unicodeScalars.allSatisfy { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
                && !CharacterSet.illegalCharacters.contains(scalar)
                && scalar.properties.generalCategory != .privateUse
        }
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
    typealias RegisterHotKey = (
        UInt32, UInt32, EventHotKeyID, EventTargetRef?, OptionBits, UnsafeMutablePointer<EventHotKeyRef?>?
    ) -> OSStatus
    typealias UnregisterHotKey = (EventHotKeyRef?) -> OSStatus

    static let registrationOptions = OptionBits(kEventHotKeyExclusive)
    private static let hotKeySignature: OSType = 0x4642_4152

    private let registerHotKey: RegisterHotKey
    private let unregisterHotKey: UnregisterHotKey
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let handlerInstalled: Bool

    convenience init() {
        var installedHandler: EventHandlerRef?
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
        }, 1, &event, nil, &installedHandler)
        self.init(handler: installedHandler, handlerInstalled: installedHandler != nil)
    }

    init(
        handler: EventHandlerRef? = nil,
        handlerInstalled: Bool = true,
        registerHotKey: @escaping RegisterHotKey = RegisterEventHotKey,
        unregisterHotKey: @escaping UnregisterHotKey = UnregisterEventHotKey
    ) {
        self.handler = handler
        self.handlerInstalled = handlerInstalled
        self.registerHotKey = registerHotKey
        self.unregisterHotKey = unregisterHotKey
    }

    func register(_ shortcut: MenuPanelShortcut) -> Bool {
        guard handlerInstalled else { return false }
        unregister()
        let identifier = EventHotKeyID(signature: Self.hotKeySignature, id: 1)
        var newHotKey: EventHotKeyRef?
        let status = registerHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            identifier,
            GetApplicationEventTarget(),
            Self.registrationOptions,
            &newHotKey
        )
        guard status == noErr else { return false }
        hotKey = newHotKey
        return true
    }

    func unregister() {
        if let hotKey { _ = unregisterHotKey(hotKey) }
        hotKey = nil
    }
}
