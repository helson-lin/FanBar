import AppKit
import FanBarShared

/// Fan reading rendered inside the leading portion of a merged status strip.
enum MenuBarMergedFanReadout: Equatable, Sendable {
    case none
    case singleLine(String)
    case stacked(top: String, bottom: String)
}

/// One rendered column inside a merged strip or a separate status item.
enum MenuBarMergedColumn: Equatable, Sendable {
    case single(MenuBarResourceItemContent)
    case stacked(top: MenuBarResourceItemContent, bottom: MenuBarResourceItemContent)

    var items: [MenuBarResourceItemContent] {
        switch self {
        case .single(let item): [item]
        case .stacked(let top, let bottom): [top, bottom]
        }
    }

    var toolTip: String {
        items.map(\.toolTip).joined(separator: "\n")
    }

    var accessibilityTitle: String {
        items.map(\.accessibilityTitle).joined(separator: ", ")
    }
}

/// Complete, equatable rendering state for the merged tail overlay view.
struct MenuBarMergedStripState: Equatable, Sendable {
    let fanReadout: MenuBarMergedFanReadout
    let fanSlotWidth: CGFloat
    let leadingGap: CGFloat
    let columns: [MenuBarMergedColumn]
    let columnSlotWidths: [CGFloat]
    let tailWidth: CGFloat
    let accessibilityTitle: String

    var items: [MenuBarResourceItemContent] {
        columns.flatMap(\.items)
    }

    var itemSlotWidths: [CGFloat] {
        columnSlotWidths
    }
}

/// Computes fixed-width layout, accessibility labels, and button placeholders
/// for Merged mode while keeping the fan glyph in `NSStatusBarButton.image`.
@MainActor
enum MenuBarMergedLayout {
    /// Tight horizontal gap between items inside a merged status strip.
    static let itemSpacing: CGFloat = 8
    /// Extra breathing space between an icon-only fan glyph and the first resource.
    static let iconOnlyLeadingGap: CGFloat = 4
    /// Horizontal button inset added to glyph + tail width for the merged status item length.
    static let buttonHorizontalInset: CGFloat = 6
    /// Separate status items already sit inside macOS's system inter-item padding,
    /// so their rendered template slots add no extra internal horizontal margin.
    static let separateHorizontalInset: CGFloat = 0

    /// Returns nil when no enabled resource has a displayable reading so the
    /// status item stays on the ordinary main-item path.
    static func makeState(
        displayMode: MenuBarDisplayMode,
        composition: MenuBarStatusComposition,
        isManual: Bool,
        snapshot: MenuBarResourceSnapshot,
        preferences: MenuBarResourcePreferences
    ) -> MenuBarMergedStripState? {
        let visibleColumns = preferences.visibleColumns(for: snapshot)
        guard !visibleColumns.isEmpty else { return nil }

        let columns = visibleColumns.map { column -> MenuBarMergedColumn in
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
        let columnSlotWidths = columns.map { MenuBarResourceRenderer.columnSlotWidth(for: $0) }
        let fanReadout = makeFanReadout(
            displayMode: displayMode,
            showsGlyph: composition.showsGlyph,
            text: composition.text
        )
        let fanSlotWidth = MenuBarResourceRenderer.fanSlotWidth(
            for: displayMode,
            readout: fanReadout,
            showsGlyph: composition.showsGlyph
        )
        let leadingGap = (fanSlotWidth == 0 && composition.showsGlyph) ? iconOnlyLeadingGap : 0
        let tailWidth = computeTailWidth(
            leadingGap: leadingGap,
            fanSlotWidth: fanSlotWidth,
            itemSlotWidths: columnSlotWidths
        )
        let accessibilityTitle = makeAccessibilityTitle(
            fanReadout: fanReadout,
            isManual: isManual,
            columns: columns
        )
        return MenuBarMergedStripState(
            fanReadout: fanReadout,
            fanSlotWidth: fanSlotWidth,
            leadingGap: leadingGap,
            columns: columns,
            columnSlotWidths: columnSlotWidths,
            tailWidth: tailWidth,
            accessibilityTitle: accessibilityTitle
        )
    }

    static func mergedStatusItemLength(
        tailWidth: CGFloat,
        iconWidth: CGFloat,
        showsGlyph: Bool
    ) -> CGFloat {
        let glyphWidth = showsGlyph ? iconWidth : 0
        return ceil(glyphWidth + tailWidth + buttonHorizontalInset)
    }

    /// Separate `NSStatusItem.length` for one rendered resource content item.
    static func separateStatusItemLength(for content: MenuBarResourceItemContent) -> CGFloat {
        ceil(MenuBarResourceRenderer.slotWidth(for: content) + separateHorizontalInset)
    }

    /// Separate `NSStatusItem.length` for one resource in the given style and snapshot tier.
    static func separateStatusItemLength(
        for resource: MenuBarResource,
        style: MenuBarResourceStyle,
        snapshot: MenuBarResourceSnapshot = MenuBarResourceSnapshot()
    ) -> CGFloat {
        let content = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: style)
        return separateStatusItemLength(for: content)
    }

    /// Transparent attachment title reserving exact width in the button's title slot.
    static func placeholderAttributedString(width: CGFloat) -> NSAttributedString {
        let attachment = NSTextAttachment()
        let clamped = max(ceil(width), 1)
        attachment.image = NSImage(size: NSSize(width: clamped, height: 1))
        attachment.bounds = CGRect(x: 0, y: 0, width: clamped, height: 1)
        return NSAttributedString(attachment: attachment)
    }

    private static func makeFanReadout(
        displayMode: MenuBarDisplayMode,
        showsGlyph: Bool,
        text: String?
    ) -> MenuBarMergedFanReadout {
        // Icon-only + None uses "FanBar" only so a standalone item is not blank;
        // when merged resources are visible, they already anchor the status item.
        if displayMode == .iconOnly, !showsGlyph {
            return .none
        }
        guard let text else { return .none }
        if displayMode == .temperatureOverFanSpeed {
            let parts = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            return .stacked(top: parts.first ?? "", bottom: parts.count > 1 ? parts[1] : "")
        }
        return .singleLine(text)
    }

    private static func computeTailWidth(
        leadingGap: CGFloat,
        fanSlotWidth: CGFloat,
        itemSlotWidths: [CGFloat]
    ) -> CGFloat {
        var width = leadingGap
        if fanSlotWidth > 0 {
            width += fanSlotWidth + itemSpacing
        }
        for (index, slotWidth) in itemSlotWidths.enumerated() {
            if index > 0 { width += itemSpacing }
            width += slotWidth
        }
        return ceil(width)
    }

    private static func makeAccessibilityTitle(
        fanReadout: MenuBarMergedFanReadout,
        isManual: Bool,
        columns: [MenuBarMergedColumn]
    ) -> String {
        let mainLabel: String
        switch fanReadout {
        case .none:
            let mode = isManual ? fanBarText("手动", "manual") : fanBarText("自动", "automatic")
            mainLabel = fanBarFormat("FanBar，%@模式", "FanBar, %@ mode", mode)
        case .singleLine(let text):
            if text == MenuBarStatusComposition.fallbackTitle {
                let mode = isManual ? fanBarText("手动", "manual") : fanBarText("自动", "automatic")
                mainLabel = fanBarFormat("FanBar，%@模式", "FanBar, %@ mode", mode)
            } else {
                mainLabel = fanBarFormat("FanBar，%@", "FanBar, %@", text)
            }
        case .stacked(let top, let bottom):
            mainLabel = fanBarFormat("FanBar，%@", "FanBar, %@", "\(top), \(bottom)")
        }
        return ([mainLabel] + columns.map(\.accessibilityTitle)).joined(separator: ", ")
    }
}
