import AppKit

/// Draws a two-row vertically stacked menu bar resource pair into an 18 pt
/// template canvas, keeping `MenuBarResourceRenderer` concise while staying
/// `nonisolated` for safe off-main-thread rasterization.
enum MenuBarStackedPairRenderer {
    static let rowHeight: CGFloat = 9
    static let iconSide: CGFloat = 8.5
    static let iconSpacing: CGFloat = 2
    static let sparklineWidth: CGFloat = 15
    static let sparklineHeight: CGFloat = 7
    static let sparklineSpacing: CGFloat = 2

    static var labelFont: NSFont { NSFont.systemFont(ofSize: 6.5, weight: .bold) }
    static var valueFont: NSFont { NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold) }

    static func rowWidth(
        for content: MenuBarResourceItemContent,
        fixedSlotWidth: Bool = true
    ) -> CGFloat {
        let value = fixedSlotWidth ? content.compactSlotBudgetValueText : content.compactValueText
        let valueWidth = MenuBarResourceRenderer.measure(value, font: valueFont)
        let leadingWidth: CGFloat
        switch content.style {
        case .icon:
            leadingWidth = iconSide + iconSpacing
        case .sparkline:
            leadingWidth = MenuBarResourceRenderer.measure(content.stackedLabel, font: labelFont)
                + sparklineSpacing + sparklineWidth + sparklineSpacing
        case .label, .stacked:
            leadingWidth = MenuBarResourceRenderer.measure(content.stackedLabel, font: labelFont)
                + sparklineSpacing
        case .value:
            leadingWidth = 0
        }
        return ceil(leadingWidth + valueWidth)
    }

    static func slotWidth(
        top: MenuBarResourceItemContent,
        bottom: MenuBarResourceItemContent,
        fixedSlotWidth: Bool = true
    ) -> CGFloat {
        max(
            rowWidth(for: top, fixedSlotWidth: fixedSlotWidth),
            rowWidth(for: bottom, fixedSlotWidth: fixedSlotWidth)
        )
    }

    static func drawPair(
        top: MenuBarResourceItemContent,
        bottom: MenuBarResourceItemContent,
        in rect: NSRect,
        ink: NSColor
    ) {
        let topY = rect.minY + ((rect.height - rowHeight * 2) / 2).rounded()
        let topRect = NSRect(x: rect.minX, y: topY, width: rect.width, height: rowHeight)
        let bottomRect = NSRect(x: rect.minX, y: topY + rowHeight, width: rect.width, height: rowHeight)
        drawRow(top, in: topRect, ink: ink)
        drawRow(bottom, in: bottomRect, ink: ink)
    }

    private static func drawRow(
        _ content: MenuBarResourceItemContent,
        in rowRect: NSRect,
        ink: NSColor
    ) {
        switch content.style {
        case .icon:
            let iconRect = NSRect(
                x: rowRect.minX,
                y: rowRect.minY + (rowRect.height - iconSide) / 2,
                width: iconSide,
                height: iconSide
            )
            MenuBarResourceRenderer.drawTintedIcon(content.resource.icon, in: iconRect, ink: ink)
        case .sparkline:
            let label = NSAttributedString(string: content.stackedLabel, attributes: [
                .font: labelFont,
                .foregroundColor: ink.withAlphaComponent(MenuBarResourceRenderer.stackedLabelAlpha)
            ])
            let labelY = rowRect.minY + (rowRect.height - label.size().height) / 2
            label.draw(at: NSPoint(x: rowRect.minX, y: labelY))
            let sparkRect = NSRect(
                x: rowRect.minX + label.size().width + sparklineSpacing,
                y: rowRect.minY + (rowRect.height - sparklineHeight) / 2,
                width: sparklineWidth,
                height: sparklineHeight
            )
            MenuBarResourceRenderer.drawSparkline(content.sparklineSamples, in: sparkRect, ink: ink)
        case .label, .stacked:
            let label = NSAttributedString(string: content.stackedLabel, attributes: [
                .font: labelFont,
                .foregroundColor: ink.withAlphaComponent(MenuBarResourceRenderer.stackedLabelAlpha)
            ])
            let labelY = rowRect.minY + (rowRect.height - label.size().height) / 2
            label.draw(at: NSPoint(x: rowRect.minX, y: labelY))
        case .value:
            break
        }
        let value = NSAttributedString(string: content.compactValueText, attributes: [
            .font: valueFont,
            .foregroundColor: ink
        ])
        let valueSize = value.size()
        let valueY = rowRect.minY + (rowRect.height - valueSize.height) / 2
        value.draw(at: NSPoint(x: rowRect.maxX - valueSize.width, y: valueY))
    }
}
