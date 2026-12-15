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

/// System Resources card (Plan A): Arrangement + 4-option Style Strip + 4 resource rows.
struct MenuBarResourceSettings: View {
    @ObservedObject var controller: FanController
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @AppStorage(MenuBarResourcePreferences.arrangementKey)
    private var arrangementRawValue = ""
    @AppStorage(MenuBarResourcePreferences.unifiedStyleKey)
    private var unifiedStyleRawValue = ""
    @AppStorage(MenuBarResource.cpu.preferenceKey) private var cpuEnabled = false
    @AppStorage(MenuBarResource.memory.preferenceKey) private var memoryEnabled = false
    @AppStorage(MenuBarResource.gpu.preferenceKey) private var gpuEnabled = false
    @AppStorage(MenuBarResource.power.preferenceKey) private var powerEnabled = false
    @AppStorage(MenuBarResource.cpu.stylePreferenceKey) private var legacyCPUStyle = ""
    @AppStorage(MenuBarResource.memory.stylePreferenceKey) private var legacyMemoryStyle = ""
    @AppStorage(MenuBarResource.gpu.stylePreferenceKey) private var legacyGPUStyle = ""

    private var state: MenuBarResourceSettingsState {
        MenuBarResourceSettingsState.resolve(
            arrangementRaw: arrangementRawValue.isEmpty ? nil : arrangementRawValue,
            unifiedStyleRaw: unifiedStyleRawValue.isEmpty ? nil : unifiedStyleRawValue,
            enabledResources: [
                .cpu: cpuEnabled,
                .memory: memoryEnabled,
                .gpu: gpuEnabled,
                .power: powerEnabled,
            ],
            legacyStyles: [
                .cpu: legacyCPUStyle,
                .memory: legacyMemoryStyle,
                .gpu: legacyGPUStyle,
            ].filter { !$0.value.isEmpty }
        )
    }

    private var snapshot: MenuBarResourceSnapshot {
        controller.menuBarResourceSnapshot
    }

    private var arrangementBinding: Binding<MenuBarResourceArrangement> {
        Binding(
            get: { state.arrangement },
            set: { arrangementRawValue = $0.rawValue }
        )
    }

    var body: some View {
        let currentState = state
        let currentSnapshot = snapshot
        SettingsSection(
            title: MenuBarResourceSettingsCopy.sectionTitle,
            footer: MenuBarResourceSettingsCopy.footer(
                arrangement: currentState.arrangement,
                powerEnabled: currentState.isEnabled(.power),
                powerAvailable: currentSnapshot.isAvailable(.power)
            )
        ) {
            arrangementRow(arrangement: currentState.arrangement)

            SettingsChrome.rowDivider

            MenuBarResourceStyleStrip(
                selectedStyle: currentState.unifiedStyle,
                onSelect: { unifiedStyleRawValue = $0.rawValue }
            )

            ForEach(MenuBarResource.allCases, id: \.rawValue) { resource in
                SettingsChrome.rowDivider
                MenuBarResourceSettingsRow(
                    resource: resource,
                    style: currentState.unifiedStyle,
                    snapshot: currentSnapshot,
                    onWillToggle: lockInResolvedPreferencesIfNeeded
                )
            }
        }
        .onAppear(perform: lockInResolvedPreferencesIfNeeded)
        // Rebuild the section when the interface language changes so headers,
        // segmented labels, style chips, preview pills, and footer all repaint.
        .id(languageRawValue)
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }

    private func lockInResolvedPreferencesIfNeeded() {
        let resolved = state
        if arrangementRawValue.isEmpty {
            arrangementRawValue = resolved.arrangement.rawValue
        }
        if unifiedStyleRawValue.isEmpty {
            unifiedStyleRawValue = resolved.unifiedStyle.rawValue
        }
    }

    private func arrangementRow(arrangement: MenuBarResourceArrangement) -> some View {
        HStack(spacing: 12) {
            SettingsRowText(
                title: MenuBarResourceSettingsCopy.arrangementTitle,
                detail: arrangement.detail
            )
            Picker(MenuBarResourceSettingsCopy.arrangementTitle, selection: arrangementBinding) {
                ForEach(MenuBarResourceArrangement.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        .settingsRow()
    }
}

/// Compact 4-column visual selector applying one style across all resource items.
struct MenuBarResourceStyleStrip: View {
    let selectedStyle: MenuBarResourceStyle
    let onSelect: (MenuBarResourceStyle) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(MenuBarResourceSettingsCopy.styleTitle)
                Spacer(minLength: 8)
                Text(MenuBarResourceSettingsCopy.styleSubtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            HStack(spacing: 7) {
                ForEach(MenuBarResourceStyle.allCases) { option in
                    styleChip(option)
                }
            }
        }
        .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(MenuBarResourceSettingsCopy.styleTitle)
    }

    private func styleChip(_ option: MenuBarResourceStyle) -> some View {
        let isSelected = option == selectedStyle
        return Button {
            onSelect(option)
        } label: {
            VStack(spacing: 4.5) {
                MenuBarResourcePreviewContent(
                    resource: .cpu,
                    style: option,
                    snapshot: MenuBarResourcePreviewLayout.sampleCPUSnapshot
                )
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
                Text(option.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 5)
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

/// One resource row: title (plus unavailable badge if needed), aligned live pill, switch.
private struct MenuBarResourceSettingsRow: View {
    let resource: MenuBarResource
    let style: MenuBarResourceStyle
    let snapshot: MenuBarResourceSnapshot
    let onWillToggle: () -> Void
    @AppStorage private var isOn: Bool

    init(
        resource: MenuBarResource,
        style: MenuBarResourceStyle,
        snapshot: MenuBarResourceSnapshot,
        onWillToggle: @escaping () -> Void
    ) {
        self.resource = resource
        self.style = style
        self.snapshot = snapshot
        self.onWillToggle = onWillToggle
        _isOn = AppStorage(wrappedValue: false, resource.preferenceKey)
    }

    private var isUnavailable: Bool {
        !snapshot.isAvailable(resource)
    }

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { isOn },
            set: { newValue in
                onWillToggle()
                isOn = newValue
            }
        )
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text(resource.title)
                    .foregroundColor(isOn ? .primary : .secondary)
                    .lineLimit(1)
                if isUnavailable {
                    Text(MenuBarResourceSettingsCopy.unavailableBadge)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                        .fixedSize()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)

            MenuBarResourcePreviewPill(
                resource: resource,
                style: style,
                snapshot: snapshot
            )
            .opacity(isOn ? 1 : 0.48)

            Toggle(
                isUnavailable
                    ? "\(resource.title), \(MenuBarResourceSettingsCopy.unavailableBadge)"
                    : resource.title,
                isOn: toggleBinding
            )
            .labelsHidden()
            .toggleStyle(.switch)
        }
        .settingsRow()
    }
}

/// Fixed-width preview capsule that stays aligned across all four rows and never
/// truncates three-digit values or translated "No data" labels.
struct MenuBarResourcePreviewPill: View {
    let resource: MenuBarResource
    let style: MenuBarResourceStyle
    let snapshot: MenuBarResourceSnapshot

    private var needsNoDataSizing: Bool {
        MenuBarResource.allCases.contains { !snapshot.isAvailable($0) }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(MenuBarResource.allCases, id: \.rawValue) { candidate in
                sizingPlaceholder(for: candidate)
                    .hidden()
            }
            if needsNoDataSizing {
                Text(MenuBarResourceSettingsCopy.noData)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .hidden()
            }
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

    @ViewBuilder
    private func sizingPlaceholder(for candidate: MenuBarResource) -> some View {
        switch style {
        case .sparkline, .stacked:
            Color.clear.frame(
                width: MenuBarResourceRenderer.slotWidth(for: candidate, style: style),
                height: MenuBarResourceRenderer.canvasHeight
            )
        case .icon:
            let widest = MenuBarResourceItemContent.make(candidate, snapshot: snapshot, style: .icon).widestTitle
            HStack(spacing: MenuBarResourcePreviewLayout.contentSpacing) {
                Color.clear.frame(width: MenuBarResourcePreviewLayout.iconWidth, height: 14)
                Text(widest)
            }
            .font(.system(size: 12, weight: .medium).monospacedDigit())
        case .label:
            let widest = MenuBarResourceItemContent.make(candidate, snapshot: snapshot, style: .label).widestTitle
            Text(widest)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
        }
    }
}

/// Renders one resource preview in any of the four menu bar styles.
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
        }
    }
}
