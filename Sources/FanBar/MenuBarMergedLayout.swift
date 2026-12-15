import AppKit
import FanBarShared

/// Fan reading rendered inside the leading portion of a merged status strip.
enum MenuBarMergedFanReadout: Equatable, Sendable {
    case none
    case singleLine(String)
    case stacked(top: String, bottom: String)
}

/// Complete, equatable rendering state for the merged tail overlay view.
struct MenuBarMergedStripState: Equatable, Sendable {
    let fanReadout: MenuBarMergedFanReadout
    let fanSlotWidth: CGFloat
    let leadingGap: CGFloat
    let items: [MenuBarResourceItemContent]
    let itemSlotWidths: [CGFloat]
    let tailWidth: CGFloat
    let accessibilityTitle: String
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
        let visible = MenuBarResource.allCases.filter {
            preferences.isEnabled($0) && snapshot.isAvailable($0)
        }
        guard !visible.isEmpty else { return nil }

        let items = visible.map { resource in
            MenuBarResourceItemContent.make(
                resource,
                snapshot: snapshot,
                style: preferences.style(resource)
            )
        }
        let itemSlotWidths = items.map { item in
            MenuBarResourceRenderer.slotWidth(for: item)
        }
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
            itemSlotWidths: itemSlotWidths
        )
        let accessibilityTitle = makeAccessibilityTitle(
            fanReadout: fanReadout,
            isManual: isManual,
            items: items
        )
        return MenuBarMergedStripState(
            fanReadout: fanReadout,
            fanSlotWidth: fanSlotWidth,
            leadingGap: leadingGap,
            items: items,
            itemSlotWidths: itemSlotWidths,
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
        items: [MenuBarResourceItemContent]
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
        return ([mainLabel] + items.map(\.accessibilityTitle)).joined(separator: ", ")
    }
}
