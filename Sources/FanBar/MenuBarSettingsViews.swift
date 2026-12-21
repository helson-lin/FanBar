import FanBarShared
import SwiftUI

/// A stylized menu bar with FanBar's live status label and enabled resources
/// between the system items. Supports passive preview mode (used by tests) and
/// interactive drag-and-drop reordering, 2-row stacking, and click selection.
struct MenuBarPreviewStrip: View {
    @ObservedObject var controller: FanController
    let displayMode: MenuBarDisplayMode
    var isInteractive = false
    var selection: MenuBarInspectorSelection = .global
    @Binding var dragging: MenuBarResource?
    @Binding var dropTarget: MenuBarPreviewDropTarget?
    var onSelect: ((MenuBarInspectorSelection) -> Void)?
    var onDropResource: ((MenuBarResource, MenuBarResourceLayout.DropDestination) -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @State private var isStripTargeted = false
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @AppStorage(MenuBarIconStyle.preferenceKey)
    private var iconStyleRawValue = MenuBarIconStyle.defaultStyle.rawValue
    @AppStorage(MenuBarResourcePreferences.arrangementKey)
    private var arrangementRawValue = ""
    @AppStorage(MenuBarResourcePreferences.unifiedStyleKey)
    private var unifiedStyleRawValue = ""
    @AppStorage(MenuBarResourceLayout.preferenceKey)
    private var layoutRawValue = ""
    @AppStorage(MenuBarResourceLayout.styleOverridesKey)
    private var styleOverridesRawValue = ""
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

    init(
        controller: FanController,
        displayMode: MenuBarDisplayMode,
        isInteractive: Bool = false,
        selection: MenuBarInspectorSelection = .global,
        dragging: Binding<MenuBarResource?> = .constant(nil),
        dropTarget: Binding<MenuBarPreviewDropTarget?> = .constant(nil),
        onSelect: ((MenuBarInspectorSelection) -> Void)? = nil,
        onDropResource: ((MenuBarResource, MenuBarResourceLayout.DropDestination) -> Void)? = nil
    ) {
        self.controller = controller
        self.displayMode = displayMode
        self.isInteractive = isInteractive
        self.selection = selection
        _dragging = dragging
        _dropTarget = dropTarget
        self.onSelect = onSelect
        self.onDropResource = onDropResource
    }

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

    var body: some View {
        let state = resourceState
        let snapshot = controller.menuBarResourceSnapshot
        let visibleColumns = state.visibleColumns(for: snapshot)
        let showsStripDropHighlight = isInteractive && dragging != nil && dropTarget == nil
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .overlay(
                HStack(spacing: 10) {
                    Image(systemName: "wifi")
                        .accessibilityHidden(true)
                    Image(systemName: "battery.100")
                        .accessibilityHidden(true)
                    if state.arrangement == .merged {
                        mergedGroup(state: state, snapshot: snapshot, columns: visibleColumns)
                    } else {
                        separateGroup(state: state, snapshot: snapshot, columns: visibleColumns)
                    }
                    Text(Date(), style: .time)
                        .fixedSize()
                        .accessibilityHidden(true)
                }
                .fixedSize(horizontal: true, vertical: false)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10),
                alignment: .trailing
            )
            .overlay(
                Group {
                    if isInteractive, visibleColumns.isEmpty, dragging != nil {
                        Text(fanBarText("拖放到此处", "Drop here"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.accentColor)
                            .padding(.leading, 12)
                    }
                },
                alignment: .leading
            )
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        showsStripDropHighlight && isStripTargeted
                            ? Color.accentColor.opacity(0.18)
                            : Color(NSColor.windowBackgroundColor).opacity(0.62)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        showsStripDropHighlight
                            ? (isStripTargeted ? Color.accentColor : Color.accentColor.opacity(0.55))
                            : Color.clear,
                        style: StrokeStyle(lineWidth: isStripTargeted ? 1.5 : 1, dash: [4, 3])
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(wallpaper)
            .contentShape(Rectangle())
            .modifier(StripBackgroundDropModifier(
                isInteractive: isInteractive,
                columnCount: visibleColumns.count,
                isTargeted: $isStripTargeted,
                dragging: $dragging,
                dropTarget: $dropTarget,
                onDropResource: onDropResource
            ))
            .id(languageRawValue)
            .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
            .accessibilityHidden(!isInteractive)
    }

    private func mergedGroup(
        state: MenuBarResourceSettingsState,
        snapshot: MenuBarResourceSnapshot,
        columns: [MenuBarResourceColumn]
    ) -> some View {
        let omitsFallbackFanLabel = !columns.isEmpty
            && displayMode == .iconOnly
            && !MenuBarIconStyle.stored(iconStyleRawValue).showsGlyph
        return HStack(spacing: MenuBarMergedLayout.itemSpacing) {
            if !omitsFallbackFanLabel {
                logoSlot
            }
            ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                columnView(column, index: index, state: state, snapshot: snapshot, merged: true)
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
        columns: [MenuBarResourceColumn]
    ) -> some View {
        HStack(spacing: 8) {
            logoSlot
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.14)))
            ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                columnView(column, index: index, state: state, snapshot: snapshot, merged: false)
            }
        }
    }

    private var logoSlot: some View {
        let isSelected = isInteractive && selection == .global
        return MenuBarStatusLabel(controller: controller, displayMode: displayMode)
            .fixedSize()
            .padding(.horizontal, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                guard isInteractive else { return }
                onSelect?(.global)
            }
            .modifier(MenuBarPreviewInteractiveAccessibility(
                isInteractive: isInteractive,
                label: fanBarText("整体", "Defaults"),
                isSelected: isSelected,
                action: { onSelect?(.global) }
            ))
    }

    private func columnView(
        _ column: MenuBarResourceColumn,
        index: Int,
        state: MenuBarResourceSettingsState,
        snapshot: MenuBarResourceSnapshot,
        merged: Bool
    ) -> some View {
        let isActiveDrop = isInteractive && dropTarget?.columnIndex == index
        let content: AnyView
        switch column {
        case .single(let resource):
            content = AnyView(readingButton(resource, state: state, snapshot: snapshot, stacked: false))
        case .stacked(let top, let bottom):
            content = AnyView(
                stackedPairPreview(top: top, bottom: bottom, state: state, snapshot: snapshot)
            )
        }
        return content
            .padding(.horizontal, merged ? (column.isStacked ? 3 : 2) : 4)
            .padding(.vertical, merged ? 1 : 3)
            .frame(minHeight: 22)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(columnBackground(isStacked: column.isStacked, merged: merged))
            )
            .overlay(dropOverlay(for: column, index: index, isActive: isActiveDrop))
            .modifier(ColumnDropModifier(
                isInteractive: isInteractive,
                column: column,
                columnIndex: index,
                dragging: $dragging,
                dropTarget: $dropTarget,
                onDropResource: onDropResource
            ))
    }

    private func columnBackground(isStacked: Bool, merged: Bool) -> Color {
        if isStacked { return Color.primary.opacity(0.18) }
        return merged ? Color.clear : Color.primary.opacity(0.09)
    }

    private func stackedPairPreview(
        top: MenuBarResource,
        bottom: MenuBarResource,
        state: MenuBarResourceSettingsState,
        snapshot: MenuBarResourceSnapshot
    ) -> some View {
        let topContent = MenuBarResourceItemContent.make(top, snapshot: snapshot, style: state.style(for: top))
        let bottomContent = MenuBarResourceItemContent.make(bottom, snapshot: snapshot, style: state.style(for: bottom))
        let image = MenuBarResourceRenderer.renderStackedPairImage(
            top: topContent,
            bottom: bottomContent,
            fixedSlotWidth: false
        )
        return ZStack {
            Image(nsImage: image)
                .renderingMode(.template)
                .foregroundColor(.primary)
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                stackedHitArea(top, snapshot: snapshot)
                stackedHitArea(bottom, snapshot: snapshot)
            }
            .frame(width: image.size.width, height: MenuBarResourceRenderer.canvasHeight)
        }
        .fixedSize()
    }

    private func stackedHitArea(_ resource: MenuBarResource, snapshot: MenuBarResourceSnapshot) -> some View {
        let isSelected = isInteractive && selection == .resource(resource)
        return Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isSelected ? Color.accentColor.opacity(0.24) : Color.clear)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
            .opacity(dragging == resource ? 0.35 : 1)
            .onTapGesture {
                guard isInteractive else { return }
                toggleSelection(resource)
            }
            .modifier(ReadingDragModifier(isInteractive: isInteractive, resource: resource, dragging: $dragging))
            .modifier(MenuBarPreviewInteractiveAccessibility(
                isInteractive: isInteractive,
                label: snapshot.accessibilityTitle(for: resource),
                isSelected: isSelected,
                action: { toggleSelection(resource) }
            ))
    }

    private func readingButton(
        _ resource: MenuBarResource,
        state: MenuBarResourceSettingsState,
        snapshot: MenuBarResourceSnapshot,
        stacked _: Bool
    ) -> some View {
        let isSelected = isInteractive && selection == .resource(resource)
        return MenuBarResourcePreviewContent(
            resource: resource,
            style: state.style(for: resource),
            snapshot: snapshot
        )
        .fixedSize()
        .padding(.horizontal, 1)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.24) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
        )
        .opacity(dragging == resource ? 0.35 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard isInteractive else { return }
            toggleSelection(resource)
        }
        .modifier(ReadingDragModifier(isInteractive: isInteractive, resource: resource, dragging: $dragging))
        .modifier(MenuBarPreviewInteractiveAccessibility(
            isInteractive: isInteractive,
            label: snapshot.accessibilityTitle(for: resource),
            isSelected: isSelected,
            action: { toggleSelection(resource) }
        ))
    }

    @ViewBuilder
    private func dropOverlay(for _: MenuBarResourceColumn, index: Int, isActive: Bool) -> some View {
        if isActive, let target = dropTarget {
            switch target.destination {
            case .before(let targetIdx):
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: 2.5)
                    .frame(maxWidth: .infinity, alignment: targetIdx <= index ? .leading : .trailing)
            case .stackAbove:
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(height: 2.5)
                    .frame(maxHeight: .infinity, alignment: .top)
            case .stackBelow:
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(height: 2.5)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            case .remove:
                EmptyView()
            }
        }
    }

    private func toggleSelection(_ resource: MenuBarResource) {
        if selection == .resource(resource) {
            onSelect?(.global)
        } else {
            onSelect?(.resource(resource))
        }
    }
}

/// The icon row of the Menu Bar inspector. A pop-up menu scales to any number of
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
