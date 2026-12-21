import AppKit
import FanBarShared

/// Which resource items show, how they are arranged, and in which style.
/// Missing switches mean off; unset or unknown arrangement defaults to
/// Separate until the user opts into Merged.
struct MenuBarResourcePreferences {
    static let unifiedStyleKey = "fanbar.menuBarResource.style"
    static let arrangementKey = MenuBarResourceArrangement.preferenceKey
    static let layoutKey = MenuBarResourceLayout.preferenceKey
    static let styleOverridesKey = MenuBarResourceLayout.styleOverridesKey

    var defaults: UserDefaults = .standard

    func isEnabled(_ resource: MenuBarResource) -> Bool {
        defaults.bool(forKey: resource.preferenceKey)
    }

    func arrangement() -> MenuBarResourceArrangement {
        resolvedState().arrangement
    }

    func unifiedStyle() -> MenuBarResourceStyle {
        resolvedState().unifiedStyle
    }

    func style(_ resource: MenuBarResource) -> MenuBarResourceStyle {
        resolvedState().style(for: resource)
    }

    func layout() -> MenuBarResourceLayout {
        resolvedState().layout
    }

    func visibleColumns(for snapshot: MenuBarResourceSnapshot) -> [MenuBarResourceColumn] {
        resolvedState().visibleColumns(for: snapshot)
    }

    func saveLayout(_ layout: MenuBarResourceLayout) {
        defaults.set(layout.rawValue, forKey: Self.layoutKey)
        for resource in MenuBarResource.allCases {
            defaults.set(layout.contains(resource), forKey: resource.preferenceKey)
        }
    }

    func setStyleOverride(_ style: MenuBarResourceStyle?, for resource: MenuBarResource) {
        var overrides = MenuBarResourceLayout.parseStyleOverrides(defaults.string(forKey: Self.styleOverridesKey))
        overrides[resource] = style
        let encoded = MenuBarResourceLayout.encodeStyleOverrides(overrides)
        if encoded.isEmpty {
            defaults.removeObject(forKey: Self.styleOverridesKey)
        } else {
            defaults.set(encoded, forKey: Self.styleOverridesKey)
        }
    }

    private var legacyDisplayMode: MenuBarDisplayMode {
        defaults.string(forKey: MenuBarDisplayMode.preferenceKey)
            .flatMap(MenuBarDisplayMode.init(rawValue:)) ?? .defaultMode
    }

    func fanItemDisplayMode() -> MenuBarDisplayMode {
        let legacy = legacyDisplayMode
        return legacy.thermalResources.allSatisfy { defaults.object(forKey: $0.preferenceKey) != nil }
            ? .iconOnly : legacy
    }

    /// Saves the previous choices before drawing the independent or merged items.
    func persistMigrationIfNeeded() {
        for resource in legacyDisplayMode.thermalResources where defaults.object(forKey: resource.preferenceKey) == nil {
            defaults.set(true, forKey: resource.preferenceKey)
        }
        let state = resolvedState()
        if (defaults.string(forKey: Self.arrangementKey) ?? "").isEmpty {
            defaults.set(state.arrangement.rawValue, forKey: Self.arrangementKey)
        }
        if (defaults.string(forKey: Self.unifiedStyleKey) ?? "").isEmpty {
            defaults.set(state.unifiedStyle.rawValue, forKey: Self.unifiedStyleKey)
        }
    }

    private func resolvedState() -> MenuBarResourceSettingsState {
        let enabled = Dictionary(uniqueKeysWithValues: MenuBarResource.allCases.map {
            ($0, defaults.bool(forKey: $0.preferenceKey))
        })
        var legacyStyles: [MenuBarResource: String] = [:]
        for resource in MenuBarResourceSettingsState.legacyResources {
            if let raw = defaults.string(forKey: resource.stylePreferenceKey) {
                legacyStyles[resource] = raw
            }
        }
        return MenuBarResourceSettingsState.resolve(
            arrangementRaw: defaults.string(forKey: Self.arrangementKey),
            unifiedStyleRaw: defaults.string(forKey: Self.unifiedStyleKey),
            enabledResources: enabled,
            legacyStyles: legacyStyles,
            layoutRaw: defaults.string(forKey: Self.layoutKey),
            styleOverridesRaw: defaults.string(forKey: Self.styleOverridesKey)
        )
    }
}

extension MenuBarResourceStyle {
    /// Unset reads as the default icon style. A value FanBar no longer offers,
    /// such as the earlier value-only style, reads as the label style.
    static func resolve(_ rawValue: String?) -> MenuBarResourceStyle {
        guard let rawValue else { return .icon }
        return MenuBarResourceStyle(rawValue: rawValue) ?? .label
    }
}

/// Everything one resource status item shows.
struct MenuBarResourceItemContent: Equatable, Sendable {
    let resource: MenuBarResource
    let style: MenuBarResourceStyle
    let title: String
    let labelText: String
    let valueText: String
    let stackedLabel: String
    let showsIcon: Bool
    let toolTip: String
    let accessibilityTitle: String
    /// Full-scale widest title (3-digit ceiling) used to align Settings preview columns.
    let widestTitle: String
    /// Tiered value budget (`99%` / `99 W` below 100, stepping up to `100%` / `500 W` at 100+)
    /// so live menu bar slots stay compact without jittering inside 0–99 or 100–500.
    let slotBudgetValueText: String
    /// Compact reading and budget used when rendered inside a 2-row stacked pair.
    let compactValueText: String
    let compactSlotBudgetValueText: String
    /// Sanitized `0...1` history samples for `.sparkline`; empty for other styles.
    let sparklineSamples: [Double]

    static func make(
        _ resource: MenuBarResource,
        usage: SystemUsage,
        style: MenuBarResourceStyle
    ) -> MenuBarResourceItemContent {
        make(resource, snapshot: MenuBarResourceSnapshot(usage: usage), style: style)
    }

    static func make(
        _ resource: MenuBarResource,
        snapshot: MenuBarResourceSnapshot,
        style: MenuBarResourceStyle
    ) -> MenuBarResourceItemContent {
        let value = snapshot.valueText(for: resource, style: style)
        let widestValue = snapshot.widestValueText(for: resource, style: style)
        let slotBudgetValue = snapshot.slotBudgetValueText(for: resource, style: style)
        let compactValue = snapshot.valueText(for: resource, compact: true)
        let compactBudgetValue = snapshot.slotBudgetValueText(for: resource, compact: true)
        let showsLabel = style == .label
        let samples: [Double] = style == .sparkline
            ? snapshot.history(for: resource).compactMap { $0.isFinite ? min(max($0, 0), 1) : nil }
            : []
        let label = resource.label
        let accessibilityTitle = snapshot.accessibilityTitle(for: resource)
        return MenuBarResourceItemContent(
            resource: resource,
            style: style,
            title: showsLabel ? "\(label) \(value)" : value,
            labelText: label,
            valueText: value,
            stackedLabel: resource.stackedLabel,
            showsIcon: style == .icon,
            toolTip: resource == .externalDriveTemperature ? accessibilityTitle : resource.title,
            accessibilityTitle: accessibilityTitle,
            widestTitle: showsLabel ? "\(label) \(widestValue)" : widestValue,
            slotBudgetValueText: slotBudgetValue,
            compactValueText: compactValue,
            compactSlotBudgetValueText: compactBudgetValue,
            sparklineSamples: samples
        )
    }
}

/// What a click on one of FanBar's status items does to the panel.
enum MenuBarPanelClick: Equatable {
    case open
    case close
    /// The panel is open under another item and moves to this one.
    case move

    static func action(isShown: Bool, fromAnchorItem: Bool) -> MenuBarPanelClick {
        guard isShown else { return .open }
        return fromAnchorItem ? .close : .move
    }
}

extension NSPopover {
    /// An animated close still reports `isShown` until it finishes, so showing
    /// the popover again right away would be refused.
    func closeImmediately() {
        let animated = animates
        animates = false
        close()
        animates = animated
    }
}

/// Minimal abstraction over `NSStatusItem` so independent-item lifecycle and
/// rendering transitions can be tested without flashing live system items.
@MainActor
protocol StatusItemSlot: AnyObject {
    var button: NSStatusBarButton? { get }
    var length: CGFloat { get set }
    var isVisible: Bool { get set }
    func setAutosaveName(_ name: String)
    func remove()
}

@MainActor
private final class SystemStatusItemSlot: StatusItemSlot {
    private let item: NSStatusItem

    init() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    }

    var button: NSStatusBarButton? { item.button }

    var length: CGFloat {
        get { item.length }
        set { item.length = newValue }
    }

    var isVisible: Bool {
        get { item.isVisible }
        set { item.isVisible = newValue }
    }

    func setAutosaveName(_ name: String) {
        item.autosaveName = name
    }

    func remove() {
        NSStatusBar.system.removeStatusItem(item)
    }
}

/// Owns the optional independent resource status items. Every assignment to a
/// status button re-snapshots the menu bar, so only changed properties are written.
@MainActor
final class MenuBarResourceItems {
    private let preferences: MenuBarResourcePreferences
    private weak var target: AnyObject?
    private let action: Selector
    private let makeSlot: () -> StatusItemSlot
    private var items: [MenuBarResourceColumn: StatusItemSlot] = [:]
    private var shown: [MenuBarResourceColumn: MenuBarMergedColumn] = [:]
    private var enabledResources: Set<MenuBarResource>
    private var pendingForceVisible: Set<MenuBarResource> = []

    init(
        preferences: MenuBarResourcePreferences = MenuBarResourcePreferences(),
        target: AnyObject,
        action: Selector,
        makeSlot: @escaping () -> StatusItemSlot = { SystemStatusItemSlot() }
    ) {
        self.preferences = preferences
        self.target = target
        self.action = action
        self.makeSlot = makeSlot
        enabledResources = Set(MenuBarResource.allCases.filter { preferences.isEnabled($0) })
    }

    /// Stable per resource, so positions arranged with ⌘-drag stay with the
    /// same item whatever order the items are turned on in.
    nonisolated static func autosaveName(for resource: MenuBarResource) -> String {
        "FanBarResource-\(resource.rawValue)"
    }

    var windows: [NSWindow] {
        items.values.compactMap { $0.button?.window }
    }

    func resource(for button: NSStatusBarButton?) -> MenuBarResource? {
        guard let button,
              let column = items.first(where: { $0.value.button === button })?.key else {
            return nil
        }
        return column.resources.first { $0.panelResource != nil } ?? column.resources.first
    }

    /// `willRemove` runs before an item leaves the menu bar, so a panel
    /// anchored to it can close first.
    func update(snapshot: MenuBarResourceSnapshot, willRemove: (NSStatusBarButton) -> Void) {
        let currentlyEnabled = Set(MenuBarResource.allCases.filter { preferences.isEnabled($0) })
        pendingForceVisible.formUnion(currentlyEnabled.subtracting(enabledResources))
        pendingForceVisible.formIntersection(currentlyEnabled)
        enabledResources = currentlyEnabled

        guard preferences.arrangement() == .separate else {
            removeAll(willRemove: willRemove)
            return
        }
        let visibleColumns = preferences.visibleColumns(for: snapshot)
        let activeColumns = Set(visibleColumns)
        for existing in Array(items.keys) where !activeColumns.contains(existing) {
            remove(existing, willRemove: willRemove)
        }
        for column in visibleColumns {
            let forceVisible = !pendingForceVisible.isDisjoint(with: column.resources)
            pendingForceVisible.subtract(column.resources)
            let slot = items[column] ?? makeItem(for: column, forceVisible: forceVisible)
            if forceVisible, !slot.isVisible {
                slot.isVisible = true
            }
            let columnContent = makeColumnContent(column, snapshot: snapshot)
            apply(columnContent, to: slot, column: column)
        }
    }

    func removeAll(willRemove: (NSStatusBarButton) -> Void) {
        for column in Array(items.keys) {
            remove(column, willRemove: willRemove)
        }
    }

    private func makeColumnContent(
        _ column: MenuBarResourceColumn,
        snapshot: MenuBarResourceSnapshot
    ) -> MenuBarMergedColumn {
        switch column {
        case .single(let resource):
            return .single(MenuBarResourceItemContent.make(
                resource,
                snapshot: snapshot,
                style: preferences.style(resource)
            ))
        case .stacked(let top, let bottom):
            return .stacked(
                top: MenuBarResourceItemContent.make(top, snapshot: snapshot, style: preferences.style(top)),
                bottom: MenuBarResourceItemContent.make(bottom, snapshot: snapshot, style: preferences.style(bottom))
            )
        }
    }

    private func makeItem(for column: MenuBarResourceColumn, forceVisible: Bool) -> StatusItemSlot {
        let slot = makeSlot()
        slot.setAutosaveName(column.autosaveName)
        // Only force visibility when the user toggles the switch from off to on,
        // so availability recovery never drags back an item ⌘-dragged out.
        if forceVisible {
            slot.isVisible = true
        }
        slot.button?.target = target
        slot.button?.action = action
        slot.button?.title = ""
        slot.button?.imagePosition = .imageOnly
        slot.button?.imageScaling = .scaleNone
        items[column] = slot
        return slot
    }

    private func remove(_ column: MenuBarResourceColumn, willRemove: (NSStatusBarButton) -> Void) {
        guard let slot = items.removeValue(forKey: column) else { return }
        shown[column] = nil
        if let button = slot.button { willRemove(button) }
        slot.remove()
    }

    private func apply(_ content: MenuBarMergedColumn, to slot: StatusItemSlot, column: MenuBarResourceColumn) {
        let old = shown[column]
        guard old != content, let button = slot.button else { return }
        if !button.title.isEmpty { button.title = "" }
        if button.imageScaling != .scaleNone { button.imageScaling = .scaleNone }
        let width = MenuBarResourceRenderer.columnSlotWidth(for: content)
        button.image = renderImage(for: content, slotWidth: width)
        if button.imagePosition != .imageOnly { button.imagePosition = .imageOnly }
        let length = ceil(width + MenuBarMergedLayout.separateHorizontalInset)
        if slot.length != length { slot.length = length }
        let toolTip = content.toolTip
        if old?.toolTip != toolTip { button.toolTip = toolTip }
        let accessibilityTitle = content.accessibilityTitle
        if old?.accessibilityTitle != accessibilityTitle {
            button.setAccessibilityTitle(accessibilityTitle)
        }
        shown[column] = content
    }

    private func renderImage(for content: MenuBarMergedColumn, slotWidth: CGFloat) -> NSImage {
        switch content {
        case .single(let item):
            return MenuBarResourceRenderer.renderResourceImage(
                item,
                fixedSlotWidth: true,
                slotWidth: slotWidth
            )
        case .stacked(let top, let bottom):
            return MenuBarResourceRenderer.renderStackedPairImage(
                top: top,
                bottom: bottom,
                fixedSlotWidth: true,
                slotWidth: slotWidth
            )
        }
    }
}
