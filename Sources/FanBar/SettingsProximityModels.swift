import AppKit
import FanBarShared
import Foundation

/// What the contextual inspector beneath the Menu Bar preview is currently editing.
enum MenuBarInspectorSelection: Equatable, Sendable {
    case global
    case resource(MenuBarResource)
}

/// Active drop highlight rendered on the interactive Menu Bar preview strip.
struct MenuBarPreviewDropTarget: Equatable, Sendable {
    let columnIndex: Int
    let destination: MenuBarResourceLayout.DropDestination
}

/// Pure view model for the Menu Bar contextual inspector ("settings follow the object").
struct MenuBarInspectorModel: Equatable, Sendable {
    let selection: MenuBarInspectorSelection
    let showsIconAnimationRow: Bool
    let partner: MenuBarResource?
    let layoutBadgeText: String?
    let canUnstack: Bool
    let canMoveLeft: Bool
    let canMoveRight: Bool
    let styleOverride: MenuBarResourceStyle?
    let showsExternalDrivePicker: Bool
    let sourceNote: String?

    var hasStyleOverride: Bool { styleOverride != nil }

    static func make(
        selection: MenuBarInspectorSelection,
        layout: MenuBarResourceLayout,
        iconStyle: MenuBarIconStyle,
        styleOverrides: [MenuBarResource: MenuBarResourceStyle],
        snapshot: MenuBarResourceSnapshot
    ) -> MenuBarInspectorModel {
        guard case .resource(let resource) = selection, layout.contains(resource) else {
            return MenuBarInspectorModel(
                selection: .global,
                showsIconAnimationRow: iconStyle.showsGlyph,
                partner: nil,
                layoutBadgeText: nil,
                canUnstack: false,
                canMoveLeft: false,
                canMoveRight: false,
                styleOverride: nil,
                showsExternalDrivePicker: false,
                sourceNote: nil
            )
        }
        let partner = layout.partner(of: resource)
        let badge = partner.map {
            fanBarFormat("与 %@ 竖排", "Stacked with %@", $0.title)
        } ?? fanBarText("独立一列", "Own column")
        let note = sourceNote(for: resource, snapshot: snapshot)
        return MenuBarInspectorModel(
            selection: .resource(resource),
            showsIconAnimationRow: iconStyle.showsGlyph,
            partner: partner,
            layoutBadgeText: badge,
            canUnstack: partner != nil,
            canMoveLeft: layout.movingColumn(containing: resource, by: -1) != nil,
            canMoveRight: layout.movingColumn(containing: resource, by: 1) != nil,
            styleOverride: styleOverrides[resource],
            showsExternalDrivePicker: resource == .externalDriveTemperature,
            sourceNote: note
        )
    }

    static func sourceNote(
        for resource: MenuBarResource,
        snapshot: MenuBarResourceSnapshot
    ) -> String {
        switch resource {
        case .cpu:
            return fanBarText("每 2 秒采样性能核与能效核综合负载。", "Samples overall performance and efficiency core load every 2 s.")
        case .memory:
            return fanBarText("显示已用内存占物理内存的百分比。", "Shows the percentage of installed memory in use.")
        case .gpu:
            return fanBarText("来自系统图形核心实时负载。", "Reads live graphics core load from macOS.")
        case .power:
            return snapshot.isAvailable(.power)
                ? fanBarText("来自 SMC PSTR 整机功耗读数，每 2 秒更新。", "Reads whole-system power (PSTR) from SMC every 2 s.")
                : fanBarText("本机当前未读取到整机功耗（PSTR），已自动隐藏。", "Whole-system power (PSTR) is unavailable on this Mac and hidden.")
        case .cpuTemperature:
            return fanBarText("取当前 CPU 全部核心中的最高读数。", "Uses the highest reading across all CPU cores.")
        case .externalDriveTemperature:
            return fanBarText("经 macOS 原生 NVMe SMART 读取，每 30 秒采样。", "Reads native macOS NVMe SMART temperature every 30 s.")
        case .fanSpeed:
            return fanBarText("当前全部可读取风扇的平均 RPM。", "Average RPM across all readable fans.")
        }
    }
}

/// Progressive-disclosure rules and collapsed summaries shared across all five Settings panes.
enum SettingsDisclosureRules {
    static func showsHandBackReminder(duration: FanController.AutomaticRestoreDuration) -> Bool {
        duration != .never
    }

    static func showsThermalAlertChildren(enabled: Bool) -> Bool {
        enabled
    }

    static func showsMemoryAlertChildren(enabled: Bool) -> Bool {
        enabled
    }

    static func showsLogDetails(enabled: Bool) -> Bool {
        enabled
    }

    static func privacySummary(usageStatisticsEnabled: Bool) -> String {
        usageStatisticsEnabled
            ? fanBarText("匿名统计已开启", "Usage statistics on")
            : fanBarText("匿名统计已关闭", "Usage statistics off")
    }

    static func toolIntegrationsSummary(
        cliState: CommandLineToolInstaller.State,
        showsCLI: Bool,
        showsRaycast: Bool
    ) -> String {
        var parts: [String] = []
        if showsCLI {
            parts.append(
                cliState == .installed
                    ? fanBarText("fanbar 已安装", "fanbar installed")
                    : "fanbar CLI"
            )
        }
        if showsRaycast {
            parts.append("Raycast")
        }
        return parts.joined(separator: " · ")
    }
}

/// Deterministic, synchronous row-wrapping helper compatible with macOS 11+
/// so tray chips flow naturally without multi-pass GeometryReader feedback.
enum TrayChipFlowLayout {
    static func rows<Item>(
        for items: [Item],
        availableWidth: CGFloat,
        spacing: CGFloat,
        itemWidth: (Item) -> CGFloat
    ) -> [[Item]] {
        let limit = max(1, availableWidth)
        var result: [[Item]] = []
        var currentRow: [Item] = []
        var currentWidth: CGFloat = 0

        for item in items {
            let width = max(0, itemWidth(item))
            if currentRow.isEmpty {
                currentRow.append(item)
                currentWidth = width
            } else if currentWidth + spacing + width <= limit {
                currentRow.append(item)
                currentWidth += spacing + width
            } else {
                result.append(currentRow)
                currentRow = [item]
                currentWidth = width
            }
        }
        if !currentRow.isEmpty {
            result.append(currentRow)
        }
        return result
    }

    static func textWidth(
        _ text: String,
        size: CGFloat,
        weight: NSFont.Weight = .regular,
        monospacedDigits: Bool = false
    ) -> CGFloat {
        let font = monospacedDigits
            ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : NSFont.systemFont(ofSize: size, weight: weight)
        return ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }
}

/// Prefixed plain-text payloads shared by drag-and-drop in Menu Bar and Panel
/// settings so drops survive state resets while rejecting unrelated text.
enum SettingsDragPayload {
    static let menuBarPrefix = "fanbar.menubar.resource:"
    static let panelPrefix = "fanbar.panel.module:"

    static func encode<T: RawRepresentable>(_ value: T, prefix: String) -> String where T.RawValue == String {
        "\(prefix)\(value.rawValue)"
    }

    static func decode<T: RawRepresentable>(_ raw: String, prefix: String) -> T? where T.RawValue == String {
        guard raw.hasPrefix(prefix) else { return nil }
        return T(rawValue: String(raw.dropFirst(prefix.count)))
    }

    static func itemProvider<T: RawRepresentable>(for value: T, prefix: String) -> NSItemProvider where T.RawValue == String {
        NSItemProvider(object: encode(value, prefix: prefix) as NSString)
    }

    @discardableResult
    static func load<T: RawRepresentable & Sendable>(
        from providers: [NSItemProvider],
        prefix: String,
        as _: T.Type,
        completion: @escaping @MainActor (T?) -> Void
    ) -> Bool where T.RawValue == String {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else {
            return false
        }
        _ = provider.loadObject(ofClass: NSString.self) { object, _ in
            let text = (object as? String) ?? (object as? NSString).map(String.init)
            let decoded: T? = text.flatMap { decode($0, prefix: prefix) }
            Task { @MainActor in
                completion(decoded)
            }
        }
        return true
    }
}

/// Clears stale drag state after a cancelled drag without racing `performDrop`
/// or breaking three-finger drags (where `pressedMouseButtons` starts at 0).
@MainActor
enum DragSessionCleanup {
    static func scheduleReset(
        pressedMouseButtonsAtStart: Int = NSEvent.pressedMouseButtons,
        currentMouseButtons: @escaping @MainActor () -> Int = { NSEvent.pressedMouseButtons },
        waitForPointerSessionEnd: @escaping @MainActor (@escaping @MainActor () -> Bool) async -> Void = { isStillCurrent in
            await DragSessionCleanup.waitForPointerSessionEnd(isStillCurrent: isStillCurrent)
        },
        settleNanoseconds: UInt64 = 450_000_000,
        isStillCurrent: @escaping @MainActor () -> Bool,
        clear: @escaping @MainActor () -> Void
    ) {
        Task { @MainActor in
            if pressedMouseButtonsAtStart != 0 {
                while currentMouseButtons() != 0, isStillCurrent() {
                    try? await Task.sleep(nanoseconds: 150_000_000)
                }
            } else {
                await waitForPointerSessionEnd(isStillCurrent)
            }
            try? await Task.sleep(nanoseconds: settleNanoseconds)
            if isStillCurrent() {
                clear()
            }
        }
    }

    /// Three-finger drags report no pressed buttons, so wait for the AppKit
    /// session to end instead of skipping cleanup.
    static func waitForPointerSessionEnd(
        currentMouseButtons: @escaping @MainActor () -> Int = { NSEvent.pressedMouseButtons },
        isStillCurrent: @escaping @MainActor () -> Bool = { true }
    ) async {
        let monitor = PointerSessionEndMonitor()
        monitor.start()
        defer { monitor.stop() }
        while !monitor.isEnded, isStillCurrent() {
            if currentMouseButtons() != 0 {
                while currentMouseButtons() != 0, isStillCurrent() {
                    try? await Task.sleep(nanoseconds: 150_000_000)
                }
                return
            }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }
}

/// Observes the end of a pointer drag that never reports pressed mouse buttons.
@MainActor
private final class PointerSessionEndMonitor {
    private(set) var isEnded = false
    private var sawDrag = false
    private var eventMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    func start() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [
            .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
            .leftMouseUp, .rightMouseUp, .otherMouseUp,
            .mouseMoved, .keyDown,
        ]) { [weak self] event in
            Task { @MainActor in
                self?.handle(event)
            }
            return event
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isEnded = true
            }
        }
    }

    func stop() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            sawDrag = true
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            isEnded = true
        case .mouseMoved:
            if sawDrag { isEnded = true }
        case .keyDown:
            if event.keyCode == 53 { isEnded = true }
        default:
            break
        }
    }
}
