import FanBarShared
import Foundation
import SwiftUI

/// Persists the optional cooling preset applied once each time FanBar starts.
/// Stored independently from `FanCurvePreferences` so switching presets during
/// the day does not alter the next launch's preset.
enum StartupPresetPreferences {
    static let preferenceKey = "fanbar.startupCoolingPreset"

    static func resolvedDefaults(
        explicit: UserDefaults?,
        usesSharedContainer: Bool
    ) -> UserDefaults? {
        explicit ?? (usesSharedContainer ? .standard : nil)
    }

    /// Loads the saved startup preset, returning `nil` when unset, malformed,
    /// or pointing to a custom preset that no longer exists. Dangling tokens
    /// are cleared so deleted custom presets do not linger in defaults.
    static func load(
        available: [CoolingPresetID],
        defaults: UserDefaults? = .standard
    ) -> CoolingPresetID? {
        guard let defaults,
              let token = defaults.string(forKey: preferenceKey),
              !token.isEmpty else {
            return nil
        }
        guard let preset = CoolingPresetID(token: token),
              available.contains(preset) else {
            defaults.removeObject(forKey: preferenceKey)
            return nil
        }
        return preset
    }

    static func save(_ preset: CoolingPresetID?, defaults: UserDefaults? = .standard) {
        guard let defaults else { return }
        if let preset {
            defaults.set(preset.token, forKey: preferenceKey)
        } else {
            defaults.removeObject(forKey: preferenceKey)
        }
    }

    /// Clears the stored startup preset when it matches a deleted custom preset.
    @discardableResult
    static func removing(_ preset: CoolingPresetID, defaults: UserDefaults? = .standard) -> Bool {
        guard let defaults,
              let token = defaults.string(forKey: preferenceKey),
              CoolingPresetID(token: token) == preset else {
            return false
        }
        defaults.removeObject(forKey: preferenceKey)
        return true
    }
}

/// One-shot launch coordinator for the optional startup preset.
/// Ensures a configured startup preset runs at most once per launch, only when
/// the helper and sensor readings are ready, and never overrides a later mode
/// chosen by the user.
struct StartupPresetCoordinator: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case idle
        case pending(CoolingPresetID)
        case completed
    }

    struct Readiness: Equatable, Sendable {
        let helperEnabled: Bool
        let helperMigrating: Bool
        let hasFans: Bool
        let hasUsableTemperature: Bool
        let isBusy: Bool
        let isAutomaticMode: Bool
        let manualControlUnsupported: Bool

        var canApply: Bool {
            helperEnabled
                && !helperMigrating
                && hasFans
                && hasUsableTemperature
                && !isBusy
                && isAutomaticMode
                && !manualControlUnsupported
        }
    }

    private(set) var state: State = .idle

    var pendingPreset: CoolingPresetID? {
        if case .pending(let preset) = state { return preset }
        return nil
    }

    /// Arms startup application once at launch. Calling again after arming or
    /// completion is a no-op so re-entrancy cannot apply twice.
    mutating func arm(preset: CoolingPresetID?) {
        guard state == .idle else { return }
        state = preset.map(State.pending) ?? .completed
    }

    /// Cancels any pending startup application so a user mode choice or setting
    /// change is never overwritten later in the same launch.
    mutating func cancel() {
        state = .completed
    }

    /// Returns the pending preset once when `readiness.canApply` holds and
    /// transitions to `.completed`; returns `nil` otherwise.
    mutating func consumePresetIfReady(_ readiness: Readiness) -> CoolingPresetID? {
        guard case .pending(let preset) = state, readiness.canApply else {
            return nil
        }
        state = .completed
        return preset
    }
}

/// General settings row for choosing the preset applied when FanBar starts.
struct StartupPresetRow: View {
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @ObservedObject var controller: FanController

    private var builtInPresets: [CoolingPresetSummary] {
        controller.allPresets.filter(\.isBuiltIn)
    }

    private var customPresets: [CoolingPresetSummary] {
        controller.allPresets.filter { !$0.isBuiltIn }
    }

    private var pickerIdentity: String {
        let customNames = customPresets
            .map { "\($0.id.token):\($0.title)" }
            .joined(separator: ",")
        return "\(languageRawValue)|\(customNames)"
    }

    var body: some View {
        HStack {
            SettingsRowText(
                title: fanBarText("启动预设", "Startup preset"),
                detail: fanBarText("每次启动 FanBar 时自动应用", "Applied each time FanBar starts")
            )
            .help(fanBarText("之后切换其他模式不会改掉这项设置。", "Switching modes later won't change this setting."))
            Spacer(minLength: 12)
            Picker(
                fanBarText("启动预设", "Startup preset"),
                selection: Binding(
                    get: { controller.startupCoolingPreset?.token ?? "" },
                    set: { controller.setStartupCoolingPreset(CoolingPresetID(token: $0)) }
                )
            ) {
                Text(fanBarText("无（自动）", "None (Automatic)")).tag("")
                Divider()
                ForEach(builtInPresets) { preset in
                    Text(preset.title).tag(preset.id.token)
                }
                if !customPresets.isEmpty {
                    Divider()
                    ForEach(customPresets) { preset in
                        Text(preset.title).tag(preset.id.token)
                    }
                }
            }
            .labelsHidden()
            .id(pickerIdentity)
            .fixedSize()
        }
        .settingsRow()
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }
}
