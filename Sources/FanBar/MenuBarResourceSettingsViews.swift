import AppKit
import FanBarShared
import SwiftUI

enum MenuBarResourcePreviewLayout {
    static let horizontalInset: CGFloat = 8
    static let iconWidth: CGFloat = 14
    static let contentSpacing: CGFloat = MenuBarResourceRenderer.iconSpacing
    /// Representative one-minute load curve for the static style selector chips.
    static let sampleSparkline: [Double] = [
        0.14, 0.16, 0.15, 0.18, 0.22, 0.19, 0.17, 0.24,
        0.31, 0.26, 0.20, 0.18, 0.16, 0.22, 0.28, 0.44,
        0.37, 0.25, 0.21, 0.19, 0.23, 0.27, 0.22, 0.24,
    ]

    static var sampleCPUSnapshot: MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        return MenuBarResourceSnapshot(usage: usage, cpuHistory: sampleSparkline)
    }
}

/// Unified Menu Bar settings: interactive preview strip, optional one-time
/// onboarding guide, attached contextual inspector, and offscreen module tray.
struct MenuBarResourceSettings: View {
    @ObservedObject var controller: FanController
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @AppStorage(MenuBarIconStyle.preferenceKey)
    private var iconStyleRawValue = MenuBarIconStyle.defaultStyle.rawValue
    @AppStorage(SwitchFeedbackPreferences.preferenceKey)
    private var switchFeedbackAnimationEnabled = true
    @AppStorage(MenuBarIconVisibility.preferenceKey)
    private var showsMenuBarIcon = true
    @AppStorage(MenuBarResourcePreferences.arrangementKey)
    private var arrangementRawValue = ""
    @AppStorage(MenuBarResourcePreferences.unifiedStyleKey)
    private var unifiedStyleRawValue = ""
    @AppStorage(MenuBarResourceLayout.preferenceKey)
    private var layoutRawValue = ""
    @AppStorage(MenuBarResourceLayout.styleOverridesKey)
    private var styleOverridesRawValue = ""
    @AppStorage(MenuBarResourceLayout.guideDismissedKey)
    private var guideDismissed = false
    @AppStorage(MenuBarResource.cpu.preferenceKey) private var cpuEnabled = false
    @AppStorage(MenuBarResource.memory.preferenceKey) private var memoryEnabled = false
    @AppStorage(MenuBarResource.gpu.preferenceKey) private var gpuEnabled = false
    @AppStorage(MenuBarResource.power.preferenceKey) private var powerEnabled = false
    @AppStorage(MenuBarResource.cpuTemperature.preferenceKey) private var temperatureEnabled = false
    @AppStorage(MenuBarResource.externalDriveTemperature.preferenceKey) private var externalDriveEnabled = false
    @AppStorage(MenuBarResource.fanSpeed.preferenceKey) private var fanSpeedEnabled = false
    @AppStorage(MenuBarResource.cpu.stylePreferenceKey) private var legacyCPUStyle = ""
    @AppStorage(MenuBarResource.memory.stylePreferenceKey) private var legacyMemoryStyle = ""
    @AppStorage(MenuBarResource.gpu.stylePreferenceKey) private var legacyGPUStyle = ""

    @State private var selection: MenuBarInspectorSelection = .global
    @State private var dragging: MenuBarResource?
    @State private var dropTarget: MenuBarPreviewDropTarget?

    private var state: MenuBarResourceSettingsState {
        MenuBarResourceSettingsState.resolve(
            arrangementRaw: arrangementRawValue.isEmpty ? nil : arrangementRawValue,
            unifiedStyleRaw: unifiedStyleRawValue.isEmpty ? nil : unifiedStyleRawValue,
            enabledResources: [
                .cpu: cpuEnabled,
                .memory: memoryEnabled,
                .gpu: gpuEnabled,
                .power: powerEnabled,
                .cpuTemperature: temperatureEnabled,
                .externalDriveTemperature: externalDriveEnabled,
                .fanSpeed: fanSpeedEnabled,
            ],
            legacyStyles: [
                .cpu: legacyCPUStyle,
                .memory: legacyMemoryStyle,
                .gpu: legacyGPUStyle,
            ].filter { !$0.value.isEmpty },
            layoutRaw: UserDefaults.standard.object(forKey: MenuBarResourceLayout.preferenceKey) == nil ? nil : layoutRawValue,
            styleOverridesRaw: styleOverridesRawValue.isEmpty ? nil : styleOverridesRawValue
        )
    }

    private var snapshot: MenuBarResourceSnapshot {
        controller.menuBarResourceSnapshot
    }

    var body: some View {
        let currentState = state
        let currentSnapshot = snapshot
        let inspectorModel = MenuBarInspectorModel.make(
            selection: selection,
            layout: currentState.layout,
            iconStyle: MenuBarIconStyle.stored(iconStyleRawValue),
            styleOverrides: currentState.styleOverrides,
            snapshot: currentSnapshot
        )
        VStack(alignment: .leading, spacing: 2) {
            SettingsSection(
                title: fanBarText("菜单栏", "Menu Bar"),
                trailing: fanBarText("拖动排序或叠放 · 点按就地调整", "Drag to arrange or stack · Click to edit"),
                footer: MenuBarResourceSettingsCopy.footer(
                    arrangement: currentState.arrangement,
                    powerEnabled: currentState.isEnabled(.power),
                    powerAvailable: currentSnapshot.isAvailable(.power)
                )
            ) {
                MenuBarShowIconToggle()
                SettingsChrome.rowDivider
                MenuBarPreviewStrip(
                    controller: controller,
                    displayMode: .iconOnly,
                    isInteractive: true,
                    selection: inspectorModel.selection,
                    dragging: $dragging,
                    dropTarget: $dropTarget,
                    onSelect: { next in
                        guideDismissed = true
                        selection = next
                    },
                    onDropResource: { resource, dest in
                        let wasOffscreen = !currentState.layout.contains(resource)
                        guideDismissed = true
                        applyLayout(currentState.layout.placing(resource, at: dest))
                        if wasOffscreen { selection = .resource(resource) }
                    }
                )
                if !guideDismissed {
                    SettingsChrome.rowDivider
                    MenuBarArrangeGuideBar { guideDismissed = true }
                }
                SettingsChrome.rowDivider
                MenuBarOffscreenTray(
                    resources: currentState.layout.offscreenResources(),
                    style: currentState.unifiedStyle,
                    snapshot: currentSnapshot,
                    dragging: $dragging,
                    onAdd: { resource in
                        guideDismissed = true
                        applyLayout(currentState.layout.adding(resource))
                        selection = .resource(resource)
                    },
                    onRemove: { resource in
                        guideDismissed = true
                        applyLayout(currentState.layout.removing(resource))
                        if selection == .resource(resource) { selection = .global }
                    }
                )
                SettingsChrome.rowDivider
                MenuBarItemInspector(
                    controller: controller,
                    model: inspectorModel,
                    arrangement: currentState.arrangement,
                    defaultStyle: currentState.unifiedStyle,
                    snapshot: currentSnapshot,
                    switchFeedbackAnimationEnabled: $switchFeedbackAnimationEnabled,
                    onArrangementChange: { arrangementRawValue = $0.rawValue },
                    onDefaultStyleChange: { unifiedStyleRawValue = $0.rawValue },
                    onItemStyleChange: { resource, style in
                        lockInResolvedPreferencesIfNeeded()
                        MenuBarResourcePreferences().setStyleOverride(style, for: resource)
                    },
                    onUnstack: { resource in
                        applyLayout(currentState.layout.unstacking(resource))
                    },
                    onMove: { resource, offset in
                        if let next = currentState.layout.movingColumn(containing: resource, by: offset) {
                            applyLayout(next)
                        }
                    },
                    onRemove: { resource in
                        applyLayout(currentState.layout.removing(resource))
                        if selection == .resource(resource) { selection = .global }
                    },
                    onBackToGlobal: { selection = .global }
                )
            }
            if #available(macOS 26.0, *), showsMenuBarIcon {
                MenuBarVisibilityHint()
            }
        }
        .onAppear(perform: lockInResolvedPreferencesIfNeeded)
        .onChange(of: showsMenuBarIcon) { _ in SettingsChrome.requestWindowRefit() }
        .onChange(of: selection) { _ in SettingsChrome.requestWindowRefit() }
        .onChange(of: guideDismissed) { _ in SettingsChrome.requestWindowRefit() }
        .onChange(of: layoutRawValue) { _ in SettingsChrome.requestWindowRefit() }
        .onChange(of: dragging) { next in
            if next == nil { dropTarget = nil }
        }
        .id(languageRawValue)
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }

    private func applyLayout(_ layout: MenuBarResourceLayout) {
        lockInResolvedPreferencesIfNeeded()
        MenuBarResourcePreferences().saveLayout(layout)
    }

    private func lockInResolvedPreferencesIfNeeded() {
        let resolved = state
        if arrangementRawValue.isEmpty {
            arrangementRawValue = resolved.arrangement.rawValue
        }
        if unifiedStyleRawValue.isEmpty {
            unifiedStyleRawValue = resolved.unifiedStyle.rawValue
        }
        if UserDefaults.standard.object(forKey: MenuBarResourceLayout.preferenceKey) == nil {
            layoutRawValue = resolved.layout.rawValue
        }
    }
}

/// Compact visual selector used for global default style or per-item override.
struct MenuBarResourceStyleStrip: View {
    static let chipSpacing: CGFloat = 6
    static let chipHorizontalPadding: CGFloat = 4
    static let titleFontSize: CGFloat = 11
    static let previewMinimumScaleFactor: CGFloat = 0.85

    let selectedStyle: MenuBarResourceStyle
    let onSelect: (MenuBarResourceStyle) -> Void
    var sampleResource: MenuBarResource = .cpu
    var sampleSnapshot: MenuBarResourceSnapshot = MenuBarResourcePreviewLayout.sampleCPUSnapshot
    var title: String = MenuBarResourceSettingsCopy.styleTitle
    var subtitle: String = MenuBarResourceSettingsCopy.styleSubtitle
    var onReset: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Spacer(minLength: 8)
                if let onReset {
                    Button(fanBarText("恢复默认样式", "Reset to default"), action: onReset)
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.accentColor)
                } else if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            HStack(spacing: Self.chipSpacing) {
                ForEach(MenuBarResourceStyle.allCases) { option in
                    styleChip(option)
                }
            }
        }
        .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func styleChip(_ option: MenuBarResourceStyle) -> some View {
        let isSelected = option == selectedStyle
        return Button {
            onSelect(option)
        } label: {
            VStack(spacing: 4.5) {
                MenuBarResourcePreviewContent(
                    resource: sampleResource,
                    style: option,
                    snapshot: sampleSnapshot
                )
                .minimumScaleFactor(Self.previewMinimumScaleFactor)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
                Text(option.title)
                    .font(.system(size: Self.titleFontSize, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, Self.chipHorizontalPadding)
            .padding(.vertical, 5.5)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .stroke(
                        isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                        lineWidth: isSelected ? 1.5 : 0.5
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Preview capsule sized to its own resource's widest reading so live updates
/// stay steady without stretching shorter rows to match a wider outlier.
struct MenuBarResourcePreviewPill: View {
    let resource: MenuBarResource
    let style: MenuBarResourceStyle
    let snapshot: MenuBarResourceSnapshot
    var compactValueOnly = false

    var body: some View {
        if compactValueOnly {
            let text = snapshot.isAvailable(resource)
                ? snapshot.valueText(for: resource, compact: true)
                : MenuBarResourceSettingsCopy.noData
            Text(text)
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundColor(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(Capsule().fill(Color.primary.opacity(0.07)))
                .accessibilityHidden(true)
        } else {
            Group {
                if !snapshot.isAvailable(resource) {
                    Text(MenuBarResourceSettingsCopy.noData)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                } else {
                    MenuBarResourcePreviewContent(
                        resource: resource,
                        style: style,
                        snapshot: snapshot,
                        fixedSlotWidth: true
                    )
                }
            }
            .frame(height: MenuBarResourceRenderer.canvasHeight)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, MenuBarResourcePreviewLayout.horizontalInset)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.primary.opacity(0.06)))
            .accessibilityHidden(true)
        }
    }
}

/// Renders one resource preview in any menu bar style.
struct MenuBarResourcePreviewContent: View {
    let resource: MenuBarResource
    let style: MenuBarResourceStyle
    let snapshot: MenuBarResourceSnapshot
    var fixedSlotWidth = false

    var body: some View {
        let content = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: style)
        switch style {
        case .sparkline, .stacked:
            Image(nsImage: MenuBarResourceRenderer.renderResourceImage(content, fixedSlotWidth: fixedSlotWidth))
                .renderingMode(.template)
                .foregroundColor(.primary)
        case .icon:
            HStack(spacing: MenuBarResourcePreviewLayout.contentSpacing) {
                Image(nsImage: resource.icon)
                    .renderingMode(.template)
                    .frame(width: MenuBarResourcePreviewLayout.iconWidth, height: 14)
                ZStack(alignment: .trailing) {
                    if fixedSlotWidth {
                        Text(content.widestTitle)
                            .hidden()
                    }
                    Text(content.title)
                        .lineLimit(1)
                }
            }
            .font(.system(size: 12, weight: .medium).monospacedDigit())
        case .label:
            if fixedSlotWidth {
                ZStack(alignment: .trailing) {
                    Text(content.widestTitle)
                        .hidden()
                    Text(content.valueText)
                        .lineLimit(1)
                }
                .overlay(
                    Text(content.labelText)
                        .lineLimit(1),
                    alignment: .leading
                )
                .font(.system(size: 12, weight: .medium).monospacedDigit())
            } else {
                Text(content.title)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .lineLimit(1)
            }
        case .value:
            ZStack(alignment: .trailing) {
                if fixedSlotWidth {
                    Text(content.widestTitle)
                        .hidden()
                }
                Text(content.valueText)
                    .lineLimit(1)
            }
            .font(.system(size: 12, weight: .medium).monospacedDigit())
        }
    }
}
