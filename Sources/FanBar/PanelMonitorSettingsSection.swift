import AppKit
import FanBarShared
import SwiftUI
import UniformTypeIdentifiers

/// Settings › Panel: miniature popover preview with directly draggable 2-column
/// skeleton tiles, an attached contextual inspector, panel animation toggle,
/// and an offscreen tray for hidden modules.
struct PanelMonitorSettingsSection: View {
    /// nil until customized, which means the default set.
    @AppStorage(PanelMonitorPreferences.preferenceKey)
    private var rawValue: String?
    @AppStorage(PanelAnimationPreferences.preferenceKey)
    private var panelAnimationEnabled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue

    @State private var selection: PanelMonitorModule?
    @State private var hoveredTile: PanelMonitorModule?
    @State private var dragging: PanelMonitorModule?
    @State private var isTrayTargeted = false
    @State private var isStageTargeted = false

    private var modules: [PanelMonitorModule] {
        PanelMonitorPreferences.modules(from: rawValue)
    }

    private var trayFooter: String {
        if !modules.contains(.disk) {
            return fanBarText(
                "隐藏「启动盘」后，空间不足时不会在面板中提示。",
                "With Startup Disk hidden, the panel won't warn when space runs low."
            )
        }
        return fanBarText("未添加模块时，面板不显示监控区域。", "With no modules, the panel hides the monitoring area.")
    }

    private var stageBackground: LinearGradient {
        let colors: [Color] = colorScheme == .dark
            ? [Color(red: 0.21, green: 0.28, blue: 0.40), Color(red: 0.32, green: 0.23, blue: 0.41)]
            : [Color(red: 0.62, green: 0.71, blue: 0.84), Color(red: 0.79, green: 0.72, blue: 0.85)]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        let missing = PanelMonitorPreferences.missing(from: modules)
        SettingsSection(
            title: fanBarText("菜单栏面板", "Menu Bar Panel"),
            trailing: fanBarText("直接拖动调整 2 列顺序", "Drag directly to reorder"),
            footer: trayFooter
        ) {
            popoverStage
            SettingsChrome.rowDivider
            offscreenTray(missing: missing)
            SettingsChrome.rowDivider
            attachedInspector
            SettingsChrome.rowDivider
            Toggle(isOn: $panelAnimationEnabled) {
                SettingsRowText(
                    title: fanBarText("主界面动画", "Panel animation"),
                    detail: fanBarText(
                        "主界面的风扇转动与模式切换过渡。关闭后仍实时显示转速。",
                        "Spinning fans and mode transitions in the menu bar panel. RPM readings still update live."
                    )
                )
            }
            .toggleStyle(.switch)
            .settingsRow()
        }
        .background(keyboardMoveShortcuts)
        .onChange(of: modules.count) { _ in SettingsChrome.requestWindowRefit() }
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }

    // MARK: Popover stage

    private var popoverStage: some View {
        VStack { miniPopover }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(stageBackground)
            .contentShape(Rectangle())
            .onDrop(
                of: [UTType.plainText],
                delegate: PanelGridDropDelegate(
                    isTargeted: $isStageTargeted,
                    dragging: $dragging
                ) { module in
                    guard !modules.contains(module) else { return }
                    add(module)
                }
            )
    }

    private var miniPopover: some View {
        let showsStageDropHighlight = isStageTargeted && (dragging.map { !modules.contains($0) } ?? false)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(Color.green).frame(width: 6, height: 6).accessibilityHidden(true)
                Text(fanBarText("风扇正常", "Fans normal"))
                    .font(.system(size: 11, weight: .semibold))
                Text(fanBarText("· macOS 控制", "· macOS control"))
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                Spacer(minLength: 0)
            }
            .accessibilityHidden(true)

            HStack(spacing: 7) {
                fanSkeletonPill(label: fanBarText("左风扇", "Left"))
                fanSkeletonPill(label: fanBarText("右风扇", "Right"))
            }
            .accessibilityHidden(true)

            HStack(spacing: 2) {
                Text(fanBarText("自动", "Auto"))
                    .font(.system(size: 10, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color(NSColor.controlBackgroundColor)))
                Text(fanBarText("均衡", "Balanced"))
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                Text(fanBarText("手动", "Manual"))
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.08)))
            .accessibilityHidden(true)

            Divider()

            gridContent
        }
        .padding(11)
        .frame(maxWidth: 340)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(NSColor.windowBackgroundColor).opacity(0.95))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    showsStageDropHighlight ? Color.accentColor : Color.primary.opacity(0.12),
                    style: StrokeStyle(
                        lineWidth: showsStageDropHighlight ? 1.5 : 0.5,
                        dash: showsStageDropHighlight ? [4, 3] : []
                    )
                )
        )
        .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
    }

    @ViewBuilder
    private var gridContent: some View {
        if modules.isEmpty {
            Text(fanBarText("未显示监控模块 · 面板将隐藏监控区域", "No modules shown · monitoring area hidden"))
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                )
        } else {
            VStack(spacing: 6) {
                ForEach(PanelMonitorPreferences.rows(modules), id: \.self) { row in
                    HStack(spacing: 7) {
                        ForEach(row) { module in
                            tile(module)
                        }
                    }
                }
            }
        }
    }

    private func fanSkeletonPill(label: String) -> some View {
        HStack {
            Text(label).font(.system(size: 10)).foregroundColor(.secondary)
            Spacer(minLength: 4)
            RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.24)).frame(width: 34, height: 6)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    private func tile(_ module: PanelMonitorModule) -> some View {
        let index = modules.firstIndex(of: module) ?? 0
        let isSlot = dragging == module
        let isSelected = dragging == nil && selection == module
        let isHovered = dragging == nil && hoveredTile == module
        return PanelMonitorSkeletonTile(module: module, showsGrip: !isSlot && (isSelected || isHovered))
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSlot || isSelected ? Color.accentColor.opacity(0.11)
                        : isHovered ? Color.primary.opacity(0.05) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isSlot || isSelected ? Color.accentColor : Color.primary.opacity(0.09),
                        style: StrokeStyle(lineWidth: isSlot || isSelected ? 1.2 : 0.5, dash: isSlot ? [4, 3] : [])
                    )
            )
            .opacity(isSlot ? 0.45 : 1)
            .contentShape(Rectangle())
            .onHover { hoveredTile = $0 ? module : (hoveredTile == module ? nil : hoveredTile) }
            .onTapGesture { selection = selection == module ? nil : module }
            .onDrag { beginDrag(module) }
            .onDrop(of: [UTType.plainText], delegate: dropDelegate(for: module))
            .contextMenu {
                Button(fanBarText("上移", "Move Up")) { move(module, by: -1) }
                    .disabled(index == 0)
                Button(fanBarText("下移", "Move Down")) { move(module, by: 1) }
                    .disabled(index == modules.count - 1)
                Divider()
                Button(removeTitle(module)) { remove(module) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(module.title)
            .accessibilityValue(fanBarFormat("第 %d 项，共 %d 项", "%d of %d", index + 1, modules.count))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { selection = selection == module ? nil : module }
            .accessibilityAction(named: Text(fanBarText("上移", "Move Up"))) { move(module, by: -1) }
            .accessibilityAction(named: Text(fanBarText("下移", "Move Down"))) { move(module, by: 1) }
            .accessibilityAction(named: Text(removeTitle(module))) { remove(module) }
    }

    // MARK: Attached inspector

    @ViewBuilder
    private var attachedInspector: some View {
        if let selected = selection, let index = modules.firstIndex(of: selected) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(selected.title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(fanBarFormat("第 %d 项，共 %d 项", "%d of %d", index + 1, modules.count))
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.primary.opacity(0.06)))
                    Spacer(minLength: 4)
                    Button(fanBarText("前移", "Move Earlier")) { move(selected, by: -1) }
                        .controlSize(.small)
                        .disabled(index == 0)
                    Button(fanBarText("后移", "Move Later")) { move(selected, by: 1) }
                        .controlSize(.small)
                        .disabled(index == modules.count - 1)
                    Button(fanBarText("从面板移除", "Remove")) { remove(selected) }
                        .controlSize(.small)
                }
                Text(selected.detail)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .settingsRow()
        } else {
            HStack(spacing: 8) {
                Text(fanBarText(
                    "点按模块查看说明或移出，直接拖动预览可调整顺序。",
                    "Click a module for details or removal; drag in the preview to reorder."
                ))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                Spacer(minLength: 8)
                if modules != PanelMonitorPreferences.defaultModules {
                    Button(fanBarText("恢复默认", "Restore Defaults"), action: restoreDefaults)
                        .controlSize(.small)
                }
            }
            .settingsRow()
        }
    }

    // MARK: Offscreen tray

    private func offscreenTray(missing: [PanelMonitorModule]) -> some View {
        let showsRemoveHighlight = isTrayTargeted && dragging.map { modules.contains($0) } ?? false
        return Group {
            if missing.isEmpty {
                Text(fanBarText("全部模块均已显示 · 拖出上方预览可隐藏", "All modules shown · drag out of the preview to hide"))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .center)
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(fanBarText("未显示模块", "Hidden modules"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                        Spacer(minLength: 8)
                        Text(fanBarText("拖入面板，或点按添加", "Drag into panel, or click to add"))
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    WrappingTrayChips(
                        items: missing,
                        itemWidth: { 36 + TrayChipFlowLayout.textWidth($0.title, size: 12) },
                        chip: { trayChip(for: $0) }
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
        .onDrop(of: [UTType.plainText], isTargeted: $isTrayTargeted) { providers in
            handleTrayDrop(providers: providers)
        }
    }

    /// ⌥⌘↑ / ⌥⌘↓ move and Delete removes the selected module.
    private var keyboardMoveShortcuts: some View {
        ZStack {
            Button("") { if let selection { move(selection, by: -1) } }
                .keyboardShortcut(.upArrow, modifiers: [.option, .command])
            Button("") { if let selection { move(selection, by: 1) } }
                .keyboardShortcut(.downArrow, modifiers: [.option, .command])
            Button("") { if let selection { remove(selection) } }
                .keyboardShortcut(.delete, modifiers: [])
        }
        .buttonStyle(BorderlessButtonStyle())
        .frame(width: 0, height: 0)
        .opacity(0)
        .disabled(selection == nil)
        .accessibilityHidden(true)
    }

    // MARK: Changes

    private func save(_ next: [PanelMonitorModule]) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 1)) {
            rawValue = PanelMonitorPreferences.rawValue(for: next)
        }
    }

    private func add(_ module: PanelMonitorModule) {
        guard !modules.contains(module) else { return }
        save(modules + [module])
        selection = module
    }

    private func remove(_ module: PanelMonitorModule) {
        guard let index = modules.firstIndex(of: module) else { return }
        let next = modules.filter { $0 != module }
        save(next)
        selection = next.isEmpty ? nil : next[min(index, next.count - 1)]
    }

    private func move(_ module: PanelMonitorModule, by offset: Int) {
        guard let next = PanelMonitorPreferences.moving(module, by: offset, in: modules),
              let position = next.firstIndex(of: module) else { return }
        save(next)
        selection = module
        announce(fanBarFormat("%@ 已移到第 %d 项", "%@ moved to position %d", module.title, position + 1))
    }

    private func restoreDefaults() {
        save(PanelMonitorPreferences.defaultModules)
        selection = nil
    }

    private func removeTitle(_ module: PanelMonitorModule) -> String {
        fanBarFormat("移除「%@」", "Remove “%@”", module.title)
    }

    private func announce(_ message: String) {
        NSAccessibility.post(
            element: NSApp.keyWindow as Any,
            notification: .announcementRequested,
            userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )
    }

    // MARK: Drag

    private func beginDrag(_ module: PanelMonitorModule) -> NSItemProvider {
        dragging = module
        if modules.contains(module) { selection = module }
        DragSessionCleanup.scheduleReset(
            isStillCurrent: { dragging == module },
            clear: { dragging = nil }
        )
        return SettingsDragPayload.itemProvider(
            for: module,
            prefix: SettingsDragPayload.panelPrefix
        )
    }

    private func dropDelegate(for target: PanelMonitorModule) -> PanelMonitorDropDelegate {
        PanelMonitorDropDelegate(target: target, dragging: $dragging) { module, target in
            if !modules.contains(module) {
                var next = modules
                let insertAt = next.firstIndex(of: target) ?? next.count
                next.insert(module, at: insertAt)
                save(next)
                selection = module
            } else {
                save(PanelMonitorPreferences.moving(module, to: target, in: modules))
            }
        }
    }
}

private struct PanelGridDropDelegate: DropDelegate {
    @Binding var isTargeted: Bool
    @Binding var dragging: PanelMonitorModule?
    let add: (PanelMonitorModule) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        dragging != nil || info.hasItemsConforming(to: [UTType.plainText])
    }

    func dropEntered(info _: DropInfo) {
        isTargeted = true
    }

    func dropUpdated(info _: DropInfo) -> DropProposal? {
        isTargeted = true
        return DropProposal(operation: .move)
    }

    func dropExited(info _: DropInfo) {
        isTargeted = false
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        if let dragged = dragging {
            dragging = nil
            add(dragged)
            return true
        }
        return SettingsDragPayload.load(
            from: info.itemProviders(for: [UTType.plainText]),
            prefix: SettingsDragPayload.panelPrefix,
            as: PanelMonitorModule.self
        ) { loaded in
            dragging = nil
            guard let loaded else { return }
            add(loaded)
        }
    }
}

/// Entering another module's place moves the dragged one there at once, so the rest reflow
/// live; releasing just ends the drag. Only drags started in this card are accepted.
private struct PanelMonitorDropDelegate: DropDelegate {
    let target: PanelMonitorModule
    @Binding var dragging: PanelMonitorModule?
    let move: (PanelMonitorModule, PanelMonitorModule) -> Void

    func validateDrop(info _: DropInfo) -> Bool {
        dragging != nil
    }

    func dropEntered(info _: DropInfo) {
        guard let dragging, dragging != target else { return }
        move(dragging, target)
    }

    func dropUpdated(info _: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info _: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

private extension PanelMonitorSettingsSection {
    func trayChip(for module: PanelMonitorModule) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "plus").font(.system(size: 10, weight: .semibold))
            Text(module.title).font(.system(size: 12)).lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.05)))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 0.5)
        )
        .opacity(dragging == module ? 0.4 : 1)
        .contentShape(Rectangle())
        .onTapGesture { add(module) }
        .onDrag { beginDrag(module) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fanBarFormat("添加 %@", "Add %@", module.title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { add(module) }
    }

    func handleTrayDrop(providers: [NSItemProvider]) -> Bool {
        if let module = dragging {
            dragging = nil
            remove(module)
            return true
        }
        return SettingsDragPayload.load(
            from: providers,
            prefix: SettingsDragPayload.panelPrefix,
            as: PanelMonitorModule.self
        ) { loaded in
            guard let loaded else { return }
            dragging = nil
            remove(loaded)
        }
    }
}
