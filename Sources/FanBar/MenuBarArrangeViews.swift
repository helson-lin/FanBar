import AppKit
import FanBarShared
import SwiftUI
import UniformTypeIdentifiers

/// First-time, non-blocking onboarding strip shown directly below the Menu Bar
/// preview until dismissed or until the user drags/clicks a reading.
struct MenuBarArrangeGuideBar: View {
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.accentColor)
                .padding(.top, 1)
                .accessibilityHidden(true)
            Text(fanBarText(
                "拖动排序，拖到上下沿可叠放（最多 2 项）。点按就地调整，模块拖上来即显示。",
                "Drag to reorder, or drop top/bottom to stack (max 2). Click to edit below, or drag modules up."
            ))
            .font(.system(size: 11.5))
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(fanBarText("知道了", "Got it"), action: onDismiss)
                .controlSize(.small)
                .fixedSize()
        }
        .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
        .padding(.vertical, 9)
        .background(Color.accentColor.opacity(0.09))
    }
}

/// Context-aware inspector attached directly beneath the Menu Bar preview.
/// Shows global menu bar controls when `.global` is selected, or the controls
/// belonging exclusively to the selected resource reading.
struct MenuBarItemInspector: View {
    @ObservedObject var controller: FanController
    let model: MenuBarInspectorModel
    let arrangement: MenuBarResourceArrangement
    let defaultStyle: MenuBarResourceStyle
    let snapshot: MenuBarResourceSnapshot
    @Binding var switchFeedbackAnimationEnabled: Bool
    let onArrangementChange: (MenuBarResourceArrangement) -> Void
    let onDefaultStyleChange: (MenuBarResourceStyle) -> Void
    let onItemStyleChange: (MenuBarResource, MenuBarResourceStyle?) -> Void
    let onUnstack: (MenuBarResource) -> Void
    let onMove: (MenuBarResource, Int) -> Void
    let onRemove: (MenuBarResource) -> Void
    let onBackToGlobal: () -> Void

    var body: some View {
        switch model.selection {
        case .global:
            globalInspector
        case .resource(let resource):
            resourceInspector(resource)
        }
    }

    private var globalInspector: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuBarIconStylePicker(controller: controller)

            if model.showsIconAnimationRow {
                SettingsChrome.rowDivider
                Toggle(isOn: $switchFeedbackAnimationEnabled) {
                    SettingsRowText(
                        title: fanBarText("菜单栏图标动画", "Menu bar icon animation"),
                        detail: fanBarText(
                            "风扇运转时图标旋转并跟随实际转速，停转后缓缓静止。",
                            "The icon spins with the fans and coasts to a stop when they halt."
                        )
                    )
                }
                .toggleStyle(.switch)
                .settingsRow()
            }

            SettingsChrome.rowDivider

            HStack(spacing: 12) {
                SettingsRowText(
                    title: MenuBarResourceSettingsCopy.arrangementTitle,
                    detail: arrangement.detail
                )
                Picker(
                    MenuBarResourceSettingsCopy.arrangementTitle,
                    selection: Binding(
                        get: { arrangement },
                        set: { onArrangementChange($0) }
                    )
                ) {
                    ForEach(MenuBarResourceArrangement.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .settingsRow()

            SettingsChrome.rowDivider

            MenuBarResourceStyleStrip(
                selectedStyle: defaultStyle,
                onSelect: onDefaultStyleChange,
                title: fanBarText("默认显示样式", "Default style"),
                subtitle: fanBarText("应用于未单独设置的项", "Applies to items without an override")
            )
        }
    }

    private func resourceInspector(_ resource: MenuBarResource) -> some View {
        let currentStyle = model.hasStyleOverride
            ? (controller.menuBarResourceStyleOverride(for: resource) ?? defaultStyle)
            : defaultStyle
        return VStack(alignment: .leading, spacing: 0) {
            resourceHeader(resource)
            SettingsChrome.rowDivider
            MenuBarResourceStyleStrip(
                selectedStyle: currentStyle,
                onSelect: { onItemStyleChange(resource, $0) },
                sampleResource: resource,
                sampleSnapshot: snapshot,
                title: model.hasStyleOverride
                    ? fanBarText("已单独设置此项样式", "Custom style for this item")
                    : fanBarText("跟随默认样式", "Using default style"),
                subtitle: model.hasStyleOverride ? "" : fanBarText("拖到其他项上/下沿可叠放", "Drop onto top or bottom half to stack"),
                onReset: model.hasStyleOverride ? { onItemStyleChange(resource, nil) } : nil
            )
            SettingsChrome.rowDivider
            if model.showsExternalDrivePicker {
                ExternalDriveTemperatureSettings(monitor: controller.externalDriveTemperature)
            } else if let note = model.sourceNote {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .accessibilityHidden(true)
                    Text(note)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .settingsRow()
            }
        }
    }

    private func resourceHeader(_ resource: MenuBarResource) -> some View {
        HStack(alignment: .center, spacing: 7) {
            Image(nsImage: resource.icon)
                .renderingMode(.template)
                .frame(width: 14, height: 14)
                .foregroundColor(.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(resource.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                if let badge = model.layoutBadgeText {
                    Text(badge)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(model.canUnstack ? .accentColor : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(model.canUnstack ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.06))
                        )
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                Button { onMove(resource, -1) } label: { Image(systemName: "chevron.left") }
                    .controlSize(.small)
                    .disabled(!model.canMoveLeft)
                    .accessibilityLabel(fanBarText("向左移动", "Move left"))
                Button { onMove(resource, 1) } label: { Image(systemName: "chevron.right") }
                    .controlSize(.small)
                    .disabled(!model.canMoveRight)
                    .accessibilityLabel(fanBarText("向右移动", "Move right"))
                if model.canUnstack {
                    Button(fanBarText("拆成独立一列", "Unstack")) { onUnstack(resource) }
                        .controlSize(.small)
                }
                Button(fanBarText("移出", "Remove")) { onRemove(resource) }
                    .controlSize(.small)
                Button(fanBarText("整体", "Defaults"), action: onBackToGlobal)
                    .controlSize(.small)
            }
            .fixedSize()
        }
        .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
        .padding(.vertical, 8)
    }
}

/// Pool of disabled menu bar modules. Clicking enables and selects a module;
/// dragging up adds it where dropped; dragging a bar reading down hides it.
struct MenuBarOffscreenTray: View {
    let resources: [MenuBarResource]
    let style: MenuBarResourceStyle
    let snapshot: MenuBarResourceSnapshot
    @Binding var dragging: MenuBarResource?
    let onAdd: (MenuBarResource) -> Void
    let onRemove: (MenuBarResource) -> Void
    @State private var isDropTargeted = false

    var body: some View {
        let showsRemoveHighlight = isDropTargeted && dragging.map { !resources.contains($0) } ?? false
        Group {
            if resources.isEmpty {
                Text(fanBarText(
                    "全部模块均已上屏 · 拖动菜单栏读数到此处可移出",
                    "All modules are shown · drag a menu bar reading here to hide it"
                ))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .center)
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(fanBarText("未上屏模块", "Hidden modules"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                        Spacer(minLength: 8)
                        Text(fanBarText("拖入上方菜单栏，或点按启用", "Drag up to show, or click to add"))
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    WrappingTrayChips(
                        items: resources,
                        itemWidth: { chipWidth(for: $0) },
                        chip: { resource in
                            chip(for: resource)
                        }
                    )
                }
            }
        }
        .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(showsRemoveHighlight ? Color.accentColor.opacity(0.1) : Color.primary.opacity(0.025))
        .overlay(
            Rectangle()
                .strokeBorder(
                    showsRemoveHighlight ? Color.accentColor : Color.clear,
                    style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                )
        )
        .onDrop(
            of: [UTType.plainText],
            isTargeted: $isDropTargeted
        ) { providers in
            if let dragged = dragging {
                dragging = nil
                onRemove(dragged)
                return true
            }
            return SettingsDragPayload.load(
                from: providers,
                prefix: SettingsDragPayload.menuBarPrefix,
                as: MenuBarResource.self
            ) { loaded in
                guard let loaded else { return }
                dragging = nil
                onRemove(loaded)
            }
        }
    }

    private func chipWidth(for resource: MenuBarResource) -> CGFloat {
        let titleWidth = TrayChipFlowLayout.textWidth(resource.title, size: 11.5)
        let valueText = snapshot.isAvailable(resource)
            ? snapshot.valueText(for: resource, compact: true)
            : MenuBarResourceSettingsCopy.noData
        let valueWidth = TrayChipFlowLayout.textWidth(valueText, size: 10.5, weight: .medium, monospacedDigits: true)
        return 42 + titleWidth + valueWidth
    }

    private func chip(for resource: MenuBarResource) -> some View {
        HStack(spacing: 4) {
            Image(nsImage: resource.icon)
                .renderingMode(.template)
                .frame(width: 12, height: 12)
                .foregroundColor(.secondary)
            Text(resource.title)
                .font(.system(size: 11.5))
                .foregroundColor(.primary)
                .lineLimit(1)
            MenuBarResourcePreviewPill(
                resource: resource,
                style: style,
                snapshot: snapshot,
                compactValueOnly: true
            )
        }
        .padding(.leading, 6)
        .padding(.trailing, 4)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 0.5)
        )
        .opacity(dragging == resource ? 0.4 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            onAdd(resource)
        }
        .onDrag {
            let started = resource
            dragging = started
            DragSessionCleanup.scheduleReset(
                isStillCurrent: { dragging == started },
                clear: { dragging = nil }
            )
            return SettingsDragPayload.itemProvider(
                for: started,
                prefix: SettingsDragPayload.menuBarPrefix
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fanBarFormat("添加 %@", "Add %@", resource.title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onAdd(resource) }
    }
}

/// Deterministic wrapping chip layout compatible with macOS 11 (no `Layout` protocol).
struct WrappingTrayChips<Item: Hashable, Chip: View>: View {
    let items: [Item]
    var availableWidth: CGFloat = SettingsChrome.contentWidth
        - SettingsChrome.horizontalPadding * 2
        - SettingsChrome.rowHorizontalPadding * 2
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 6
    let itemWidth: (Item) -> CGFloat
    @ViewBuilder let chip: (Item) -> Chip

    private var rows: [[Item]] {
        TrayChipFlowLayout.rows(
            for: items,
            availableWidth: availableWidth,
            spacing: horizontalSpacing,
            itemWidth: itemWidth
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: verticalSpacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: horizontalSpacing) {
                    ForEach(row, id: \.self) { item in
                        chip(item)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

extension FanController {
    func menuBarResourceStyleOverride(for resource: MenuBarResource) -> MenuBarResourceStyle? {
        MenuBarResourceLayout.parseStyleOverrides(
            UserDefaults.standard.string(forKey: MenuBarResourceLayout.styleOverridesKey)
        )[resource]
    }
}
