import FanBarShared
import SwiftUI

/// A stylized menu bar with FanBar's live status label and enabled resources
/// between the system items, so arrangement and style are judged in context.
struct MenuBarPreviewStrip: View {
    @ObservedObject var controller: FanController
    let displayMode: MenuBarDisplayMode
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @AppStorage(MenuBarIconStyle.preferenceKey)
    private var iconStyleRawValue = MenuBarIconStyle.defaultStyle.rawValue
    @AppStorage(MenuBarResourcePreferences.arrangementKey)
    private var arrangementRawValue = ""
    @AppStorage(MenuBarResourcePreferences.unifiedStyleKey)
    private var unifiedStyleRawValue = ""
    @AppStorage(MenuBarResource.cpu.preferenceKey) private var cpuEnabled = false
    @AppStorage(MenuBarResource.memory.preferenceKey) private var memoryEnabled = false
    @AppStorage(MenuBarResource.gpu.preferenceKey) private var gpuEnabled = false
    @AppStorage(MenuBarResource.power.preferenceKey) private var powerEnabled = false
    @AppStorage(MenuBarResource.cpuTemperature.preferenceKey) private var temperatureEnabled = false
    @AppStorage(MenuBarResource.fanSpeed.preferenceKey) private var fanSpeedEnabled = false
    @AppStorage(MenuBarResource.cpu.stylePreferenceKey) private var legacyCPUStyle = ""
    @AppStorage(MenuBarResource.memory.stylePreferenceKey) private var legacyMemoryStyle = ""
    @AppStorage(MenuBarResource.gpu.stylePreferenceKey) private var legacyGPUStyle = ""

    private var wallpaper: LinearGradient {
        let colors: [Color] = colorScheme == .dark
            ? [Color(red: 0.23, green: 0.30, blue: 0.42), Color(red: 0.34, green: 0.25, blue: 0.43)]
            : [Color(red: 0.62, green: 0.71, blue: 0.84), Color(red: 0.79, green: 0.72, blue: 0.85)]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var resourceState: MenuBarResourceSettingsState {
        MenuBarResourceSettingsState.resolve(
            arrangementRaw: arrangementRawValue.isEmpty ? nil : arrangementRawValue,
            unifiedStyleRaw: unifiedStyleRawValue.isEmpty ? nil : unifiedStyleRawValue,
            enabledResources: [
                .cpu: cpuEnabled,
                .memory: memoryEnabled,
                .gpu: gpuEnabled,
                .power: powerEnabled,
                .cpuTemperature: temperatureEnabled,
                .fanSpeed: fanSpeedEnabled,
            ],
            legacyStyles: [
                .cpu: legacyCPUStyle,
                .memory: legacyMemoryStyle,
                .gpu: legacyGPUStyle,
            ].filter { !$0.value.isEmpty }
        )
    }

    var body: some View {
        let state = resourceState
        let snapshot = controller.menuBarResourceSnapshot
        let visibleResources = state.visibleResources(for: snapshot)
        // Use an overlay so a wide Separate preview stays right-anchored like the
        // real menu bar and never pushes the Settings column wider than its card.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .overlay(
                HStack(spacing: 12) {
                    Image(systemName: "wifi")
                    Image(systemName: "battery.100")
                    if state.arrangement == .merged {
                        mergedGroup(state: state, snapshot: snapshot, resources: visibleResources)
                    } else {
                        separateGroup(state: state, snapshot: snapshot, resources: visibleResources)
                    }
                    Text(Date(), style: .time)
                        .fixedSize()
                }
                .fixedSize(horizontal: true, vertical: false)
                .font(.system(size: 12.5, weight: .medium))
                .padding(.horizontal, 12),
                alignment: .trailing
            )
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(NSColor.windowBackgroundColor).opacity(0.6))
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(.horizontal, 14)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(wallpaper)
        .id(languageRawValue)
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
        // Purely illustrative; each option row below carries the same sample,
        // so VoiceOver users lose nothing by skipping it.
        .accessibilityHidden(true)
    }

    private func mergedGroup(
        state: MenuBarResourceSettingsState,
        snapshot: MenuBarResourceSnapshot,
        resources: [MenuBarResource]
    ) -> some View {
        let omitsFallbackFanLabel = !resources.isEmpty
            && displayMode == .iconOnly
            && !MenuBarIconStyle.stored(iconStyleRawValue).showsGlyph
        return HStack(spacing: MenuBarMergedLayout.itemSpacing) {
            if !omitsFallbackFanLabel {
                MenuBarStatusLabel(controller: controller, displayMode: displayMode)
            }
            ForEach(resources, id: \.rawValue) { resource in
                MenuBarResourcePreviewContent(
                    resource: resource,
                    style: state.style(for: resource),
                    snapshot: snapshot
                )
            }
        }
        .fixedSize()
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.14)))
    }

    private func separateGroup(
        state: MenuBarResourceSettingsState,
        snapshot: MenuBarResourceSnapshot,
        resources: [MenuBarResource]
    ) -> some View {
        HStack(spacing: 12) {
            MenuBarStatusLabel(controller: controller, displayMode: displayMode)
                .fixedSize()
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.14)))
            ForEach(resources, id: \.rawValue) { resource in
                MenuBarResourcePreviewContent(
                    resource: resource,
                    style: state.style(for: resource),
                    snapshot: snapshot
                )
                .fixedSize()
                .padding(.horizontal, 4)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.09)))
            }
        }
    }
}

/// The icon row of the Menu Bar card. A pop-up menu scales to any number of
/// glyphs; each item shows its glyph beside the name.
struct MenuBarIconStylePicker: View {
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue

    @ObservedObject var controller: FanController
    @AppStorage(MenuBarIconStyle.preferenceKey)
    private var selectedRawValue = MenuBarIconStyle.defaultStyle.rawValue

    var body: some View {
        HStack(spacing: 12) {
            SettingsRowText(
                title: fanBarText("图标", "Icon"),
                detail: fanBarText(
                    "由 FanBar 控制风扇时，图标中心变为实心。选择「无」则隐藏图标。",
                    "The hub turns solid while FanBar controls the fans. None hides the icon."
                )
            )
            Picker(fanBarText("菜单栏图标", "Menu bar icon"), selection: Binding(
                get: { MenuBarIconStyle.stored(selectedRawValue).rawValue },
                set: { selectedRawValue = $0 }
            )) {
                ForEach(MenuBarIconStyle.allCases) { style in
                    HStack {
                        if style.showsGlyph {
                            Image(nsImage: style.image(isManual: controller.isManualStatus))
                                .renderingMode(.template)
                        }
                        Text(style.title)
                    }
                    .tag(style.rawValue)
                }
            }
            .labelsHidden()
            .id(languageRawValue)
            .fixedSize()
        }
        .settingsRow()
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }
}
