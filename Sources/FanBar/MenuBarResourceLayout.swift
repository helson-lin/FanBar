import CoreGraphics
import Foundation

/// One column in the menu bar resource area: either a single reading or a
/// two-row vertically stacked pair.
enum MenuBarResourceColumn: Equatable, Hashable, Sendable, Identifiable {
    case single(MenuBarResource)
    case stacked(top: MenuBarResource, bottom: MenuBarResource)

    var resources: [MenuBarResource] {
        switch self {
        case .single(let resource): [resource]
        case .stacked(let top, let bottom): [top, bottom]
        }
    }

    var id: String {
        switch self {
        case .single(let resource): resource.rawValue
        case .stacked(let top, let bottom): "\(top.rawValue)+\(bottom.rawValue)"
        }
    }

    var autosaveName: String {
        switch self {
        case .single(let resource):
            MenuBarResourceItems.autosaveName(for: resource)
        case .stacked(let top, let bottom):
            "FanBarResourcePair-\(top.rawValue)-\(bottom.rawValue)"
        }
    }

    var isStacked: Bool {
        if case .stacked = self { return true }
        return false
    }

    func removing(_ target: MenuBarResource) -> MenuBarResourceColumn? {
        let remaining = resources.filter { $0 != target }
        return Self.column(from: remaining)
    }

    func filtering(_ isIncluded: (MenuBarResource) -> Bool) -> MenuBarResourceColumn? {
        Self.column(from: resources.filter(isIncluded))
    }

    static func column(from resources: [MenuBarResource]) -> MenuBarResourceColumn? {
        guard let first = resources.first else { return nil }
        if resources.count >= 2 {
            return .stacked(top: first, bottom: resources[1])
        }
        return .single(first)
    }
}

/// Ordered columns, 2-row stacking rules, and per-item style override codecs
/// shared by live menu bar rendering (Merged and Separate) and Settings.
struct MenuBarResourceLayout: Equatable, Sendable {
    static let preferenceKey = "fanbar.menuBarResource.layout.v1"
    static let styleOverridesKey = "fanbar.menuBarResource.styleOverrides.v1"
    static let guideDismissedKey = "fanbar.menuBarArrangeGuideDismissed"

    enum DropDestination: Equatable, Sendable {
        case before(columnIndex: Int)
        case stackAbove(MenuBarResource)
        case stackBelow(MenuBarResource)
        case remove
    }

    var columns: [MenuBarResourceColumn]

    var resources: [MenuBarResource] {
        columns.flatMap(\.resources)
    }

    var rawValue: String {
        columns.map(\.id).joined(separator: "|")
    }

    func contains(_ resource: MenuBarResource) -> Bool {
        columns.contains { $0.resources.contains(resource) }
    }

    func offscreenResources() -> [MenuBarResource] {
        MenuBarResource.allCases.filter { !contains($0) }
    }

    func partner(of resource: MenuBarResource) -> MenuBarResource? {
        for column in columns {
            if case .stacked(let top, let bottom) = column {
                if top == resource { return bottom }
                if bottom == resource { return top }
            }
        }
        return nil
    }

    func columnIndex(containing resource: MenuBarResource) -> Int? {
        columns.firstIndex { $0.resources.contains(resource) }
    }

    static func parse(_ rawValue: String) -> [MenuBarResourceColumn] {
        var seen = Set<MenuBarResource>()
        var result: [MenuBarResourceColumn] = []
        for token in rawValue.split(separator: "|") {
            let parts = token.split(separator: "+").compactMap { part in
                MenuBarResource(rawValue: part.trimmingCharacters(in: .whitespaces))
            }.filter { seen.insert($0).inserted }
            if let column = MenuBarResourceColumn.column(from: parts) {
                result.append(column)
            }
        }
        return result
    }

    static func resolve(
        layoutRaw: String?,
        enabledResources: [MenuBarResource: Bool]
    ) -> MenuBarResourceLayout {
        guard let layoutRaw else {
            let singles = MenuBarResource.allCases
                .filter { enabledResources[$0] == true }
                .map(MenuBarResourceColumn.single)
            return MenuBarResourceLayout(columns: singles)
        }
        var kept = parse(layoutRaw).compactMap { column in
            column.filtering { enabledResources[$0] == true }
        }
        let present = Set(kept.flatMap(\.resources))
        for resource in MenuBarResource.allCases where enabledResources[resource] == true && !present.contains(resource) {
            kept.append(.single(resource))
        }
        return MenuBarResourceLayout(columns: kept)
    }

    func placing(_ resource: MenuBarResource, at destination: DropDestination) -> MenuBarResourceLayout {
        if case .remove = destination {
            return removing(resource)
        }
        var adjustedIndex = adjustBeforeIndex(for: destination, removing: resource)
        var next = columns.compactMap { $0.removing(resource) }
        switch destination {
        case .before:
            adjustedIndex = min(max(adjustedIndex, 0), next.count)
            next.insert(.single(resource), at: adjustedIndex)
        case .stackAbove(let target):
            next = inserting(resource, beside: target, above: true, in: next)
        case .stackBelow(let target):
            next = inserting(resource, beside: target, above: false, in: next)
        case .remove:
            break
        }
        return MenuBarResourceLayout(columns: next)
    }

    func adding(_ resource: MenuBarResource) -> MenuBarResourceLayout {
        guard !contains(resource) else { return self }
        return MenuBarResourceLayout(columns: columns + [.single(resource)])
    }

    func unstacking(_ resource: MenuBarResource) -> MenuBarResourceLayout {
        guard let index = columnIndex(containing: resource), columns[index].isStacked else {
            return self
        }
        var next = columns.compactMap { $0.removing(resource) }
        next.insert(.single(resource), at: min(index + 1, next.count))
        return MenuBarResourceLayout(columns: next)
    }

    func removing(_ resource: MenuBarResource) -> MenuBarResourceLayout {
        MenuBarResourceLayout(columns: columns.compactMap { $0.removing(resource) })
    }

    /// Moves a column left (`offset < 0`) or right (`offset > 0`). A stacked
    /// resource unstacks toward the requested side first so keyboard and button
    /// actions behave predictably.
    func movingColumn(containing resource: MenuBarResource, by offset: Int) -> MenuBarResourceLayout? {
        guard offset != 0, let index = columnIndex(containing: resource) else { return nil }
        if columns[index].isStacked {
            var next = columns.compactMap { $0.removing(resource) }
            let insertAt = offset < 0 ? index : min(index + 1, next.count)
            next.insert(.single(resource), at: insertAt)
            return MenuBarResourceLayout(columns: next)
        }
        let targetIndex = index + (offset < 0 ? -1 : 1)
        guard columns.indices.contains(targetIndex) else { return nil }
        var next = columns
        let column = next.remove(at: index)
        next.insert(column, at: targetIndex)
        return MenuBarResourceLayout(columns: next)
    }

    func visibleColumns(for snapshot: MenuBarResourceSnapshot) -> [MenuBarResourceColumn] {
        columns.compactMap { column in
            column.filtering { snapshot.isAvailable($0) }
        }
    }

    static func parseStyleOverrides(_ rawValue: String?) -> [MenuBarResource: MenuBarResourceStyle] {
        guard let rawValue, !rawValue.isEmpty else { return [:] }
        var overrides: [MenuBarResource: MenuBarResourceStyle] = [:]
        for entry in rawValue.split(separator: ",") {
            let parts = entry.split(separator: ":", maxSplits: 1)
            guard parts.count == 2,
                  let resource = MenuBarResource(rawValue: parts[0].trimmingCharacters(in: .whitespaces)),
                  let style = MenuBarResourceStyle(rawValue: parts[1].trimmingCharacters(in: .whitespaces)) else {
                continue
            }
            overrides[resource] = style
        }
        return overrides
    }

    static func encodeStyleOverrides(_ overrides: [MenuBarResource: MenuBarResourceStyle]) -> String {
        MenuBarResource.allCases.compactMap { resource in
            guard let style = overrides[resource] else { return nil }
            return "\(resource.rawValue):\(style.rawValue)"
        }.joined(separator: ",")
    }

    private func adjustBeforeIndex(for destination: DropDestination, removing resource: MenuBarResource) -> Int {
        guard case .before(let index) = destination else { return columns.count }
        guard let sourceIndex = columnIndex(containing: resource),
              !columns[sourceIndex].isStacked,
              sourceIndex < index else {
            return index
        }
        return index - 1
    }

    private func inserting(
        _ resource: MenuBarResource,
        beside target: MenuBarResource,
        above: Bool,
        in columns: [MenuBarResourceColumn]
    ) -> [MenuBarResourceColumn] {
        guard let targetIndex = columns.firstIndex(where: { $0.resources.contains(target) }) else {
            return columns + [.single(resource)]
        }
        var next = columns
        if case .single(let existing) = next[targetIndex] {
            next[targetIndex] = above
                ? .stacked(top: resource, bottom: existing)
                : .stacked(top: existing, bottom: resource)
        } else {
            next.insert(.single(resource), at: targetIndex)
        }
        return next
    }
}

/// Maps pointer drop locations over a menu bar column tile to a concrete layout action.
enum MenuBarLayoutDragGeometry {
    static let edgeFraction: CGFloat = 0.22

    static func destination(
        location: CGPoint,
        in size: CGSize,
        targetColumn: MenuBarResourceColumn,
        targetIndex: Int,
        dragged: MenuBarResource
    ) -> MenuBarResourceLayout.DropDestination? {
        guard size.width > 0, size.height > 0 else { return nil }
        let edge = size.width * edgeFraction

        switch targetColumn {
        case .single(let target):
            guard target != dragged else { return nil }
            return edgeOrStackDestination(
                location: location,
                in: size,
                edge: edge,
                targetIndex: targetIndex,
                partner: target
            )
        case .stacked(let top, let bottom):
            if dragged == top || dragged == bottom {
                let partner = dragged == top ? bottom : top
                return edgeOrStackDestination(
                    location: location,
                    in: size,
                    edge: edge,
                    targetIndex: targetIndex,
                    partner: partner
                )
            }
            return location.x < size.width / 2
                ? .before(columnIndex: targetIndex)
                : .before(columnIndex: targetIndex + 1)
        }
    }

    private static func edgeOrStackDestination(
        location: CGPoint,
        in size: CGSize,
        edge: CGFloat,
        targetIndex: Int,
        partner: MenuBarResource
    ) -> MenuBarResourceLayout.DropDestination {
        if location.x < edge {
            return .before(columnIndex: targetIndex)
        }
        if location.x > size.width - edge {
            return .before(columnIndex: targetIndex + 1)
        }
        return location.y < size.height / 2 ? .stackAbove(partner) : .stackBelow(partner)
    }
}
