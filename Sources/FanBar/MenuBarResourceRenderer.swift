import AppKit

/// CoreGraphics template renderer shared by independent resource items,
/// merged status strips, and settings previews.
///
/// Kept `nonisolated` so `NSImage(size:flipped:drawingHandler:)` blocks never
/// inherit `@MainActor` isolation and can be rasterized safely if AppKit,
/// SwiftUI, or accessibility evaluates a template representation off the main
/// thread under Swift 6 strict concurrency.
enum MenuBarResourceRenderer {
    static let canvasHeight: CGFloat = 18
    static let sparklineWidth: CGFloat = 26
    static let sparklineHeight: CGFloat = 15
    static let sparklineSpacing: CGFloat = 3.5
    static let iconSide: CGFloat = 14
    static let iconSpacing: CGFloat = 2
    static let stackedLabelAlpha: CGFloat = 0.78
    static let sparklineFillAlpha: CGFloat = 0.25
    static let sparklineBaselineAlpha: CGFloat = 0.45
    static let sparklineLineWidth: CGFloat = 1.25
    static let sparklineBaselineWidth: CGFloat = 0.75
    private static let mergedItemSpacing: CGFloat = 8

    static var stackedLabelFont: NSFont { NSFont.systemFont(ofSize: 7, weight: .bold) }
    static var stackedValueFont: NSFont { NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold) }
    static var singleLineFont: NSFont { NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium) }
    static var fanStackedFont: NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: MenuBarDisplayMode.stackedFontSize, weight: .medium)
    }

    /// Converts normalized `0...1` samples into drawable points inside `rect`
    /// (flipped Y-down coordinates). Non-finite values are dropped and `< 2`
    /// samples never divide by zero.
    static func sparklinePoints(for samples: [Double], in rect: NSRect) -> [NSPoint] {
        let valid = samples.compactMap { value -> CGFloat? in
            guard value.isFinite else { return nil }
            return CGFloat(min(max(value, 0), 1))
        }
        guard !valid.isEmpty, rect.width > 0, rect.height > 0 else { return [] }
        let padTop: CGFloat = 1.5
        let padBottom: CGFloat = 1.5
        let usableHeight = max(rect.height - padTop - padBottom, 1)
        if valid.count == 1 {
            let pointY = rect.maxY - padBottom - valid[0] * usableHeight
            return [NSPoint(x: rect.maxX - 1.5, y: pointY)]
        }
        let step = rect.width / CGFloat(valid.count - 1)
        return valid.enumerated().map { index, fraction in
            let pointX = rect.minX + CGFloat(index) * step
            let pointY = rect.maxY - padBottom - fraction * usableHeight
            return NSPoint(x: pointX, y: pointY)
        }
    }

    static func stackedTextWidth(for resource: MenuBarResource, budgetValueText: String? = nil) -> CGFloat {
        let resolvedBudget = budgetValueText ?? MenuBarResourceSnapshot().widestValueText(for: resource, compact: true)
        let labelWidth = measure(resource.stackedLabel, font: stackedLabelFont)
        let valueWidth = measure(resolvedBudget, font: stackedValueFont)
        return ceil(max(labelWidth, valueWidth))
    }

    /// Tiered slot width for a live menu bar item (`0–99` uses a 2-digit budget; `100+` steps up to 3 digits).
    static func slotWidth(for content: MenuBarResourceItemContent) -> CGFloat {
        slotWidth(
            for: content.resource,
            style: content.style,
            budgetValueText: content.slotBudgetValueText
        )
    }

    /// Fixed width for one resource slot. Omit `budgetValueText` for the 3-digit ceiling used to align Settings pills.
    static func slotWidth(
        for resource: MenuBarResource,
        style: MenuBarResourceStyle,
        budgetValueText: String? = nil
    ) -> CGFloat {
        let snapshot = MenuBarResourceSnapshot()
        switch style {
        case .sparkline:
            return ceil(
                sparklineWidth + sparklineSpacing
                    + stackedTextWidth(for: resource, budgetValueText: budgetValueText)
            )
        case .stacked:
            return stackedTextWidth(for: resource, budgetValueText: budgetValueText)
        case .icon:
            let resolvedBudget = budgetValueText ?? snapshot.widestValueText(for: resource, style: .icon)
            return ceil(iconSide + iconSpacing + measure(resolvedBudget, font: singleLineFont))
        case .label:
            let resolvedBudget = budgetValueText ?? snapshot.widestValueText(for: resource, style: .label)
            let combined = measure("\(resource.label) \(resolvedBudget)", font: singleLineFont)
            let split = measure("\(resource.label) ", font: singleLineFont)
                + measure(resolvedBudget, font: singleLineFont)
            return ceil(max(combined, split))
        case .value:
            let resolvedBudget = budgetValueText ?? snapshot.widestValueText(for: resource, style: .value)
            return ceil(measure(resolvedBudget, font: singleLineFont))
        }
    }

    static func widestFanReadoutWidth(
        for displayMode: MenuBarDisplayMode,
        showsGlyph: Bool
    ) -> CGFloat? {
        switch displayMode {
        case .iconOnly:
            showsGlyph ? nil : ceil(measure(MenuBarStatusComposition.fallbackTitle, font: singleLineFont))
        case .cpuTemperature:
            ceil(measure("100°", font: singleLineFont))
        case .fanSpeed:
            ceil(measure("8,888", font: singleLineFont))
        case .temperatureAndFanSpeed:
            ceil(measure("100° · 8,888", font: singleLineFont))
        case .temperatureOverFanSpeed:
            ceil(measure("8,888", font: fanStackedFont))
        }
    }

    /// Fixed width for the leading fan readout in Merged mode: uses the standard
    /// digit budget on Macs with fans, and expands cleanly when a fanless Mac
    /// shows `"— RPM"` so text never bleeds into the first resource slot.
    static func fanSlotWidth(
        for displayMode: MenuBarDisplayMode,
        readout: MenuBarMergedFanReadout,
        showsGlyph: Bool
    ) -> CGFloat {
        switch readout {
        case .none:
            return 0
        case .singleLine(let text):
            let nominal = widestFanReadoutWidth(for: displayMode, showsGlyph: showsGlyph) ?? 0
            return max(nominal, ceil(measure(text, font: singleLineFont)))
        case .stacked(let top, let bottom):
            let nominal = widestFanReadoutWidth(for: displayMode, showsGlyph: showsGlyph) ?? 0
            let actual = max(measure(top, font: fanStackedFont), measure(bottom, font: fanStackedFont))
            return max(nominal, ceil(actual))
        }
    }

    /// Renders a single resource item as an 18 pt high template image.
    static func renderResourceImage(
        _ content: MenuBarResourceItemContent,
        fixedSlotWidth: Bool = true,
        slotWidth customSlotWidth: CGFloat? = nil
    ) -> NSImage {
        let width: CGFloat
        if let customSlotWidth {
            width = customSlotWidth
        } else if fixedSlotWidth {
            width = slotWidth(for: content.resource, style: content.style)
        } else {
            width = intrinsicWidth(for: content)
        }
        let size = NSSize(width: max(width, 1), height: canvasHeight)
        let image = NSImage(size: size, flipped: true) { rect in
            drawResource(content, in: rect, ink: .black)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Renders the merged tail (optional fan readout + visible resources) as
    /// a single 18 pt high template image.
    static func renderMergedTailImage(_ state: MenuBarMergedStripState) -> NSImage {
        let size = NSSize(width: max(state.tailWidth, 1), height: canvasHeight)
        let image = NSImage(size: size, flipped: true) { rect in
            drawMergedTail(state, in: rect, ink: .black)
            return true
        }
        image.isTemplate = true
        return image
    }

    static func columnSlotWidth(for column: MenuBarMergedColumn) -> CGFloat {
        switch column {
        case .single(let item):
            slotWidth(for: item)
        case .stacked(let top, let bottom):
            MenuBarStackedPairRenderer.slotWidth(top: top, bottom: bottom, fixedSlotWidth: true)
        }
    }

    /// Renders a two-row stacked resource pair as an 18 pt high template image.
    static func renderStackedPairImage(
        top: MenuBarResourceItemContent,
        bottom: MenuBarResourceItemContent,
        fixedSlotWidth: Bool = true,
        slotWidth customSlotWidth: CGFloat? = nil
    ) -> NSImage {
        let width = customSlotWidth ?? MenuBarStackedPairRenderer.slotWidth(
            top: top,
            bottom: bottom,
            fixedSlotWidth: fixedSlotWidth
        )
        let size = NSSize(width: max(width, 1), height: canvasHeight)
        let image = NSImage(size: size, flipped: true) { rect in
            MenuBarStackedPairRenderer.drawPair(top: top, bottom: bottom, in: rect, ink: .black)
            return true
        }
        image.isTemplate = true
        return image
    }

    static func drawMergedTail(_ state: MenuBarMergedStripState, in rect: NSRect, ink: NSColor) {
        var cursorX = rect.minX + state.leadingGap
        if state.fanSlotWidth > 0 {
            let fanRect = NSRect(x: cursorX, y: rect.minY, width: state.fanSlotWidth, height: rect.height)
            drawFanReadout(state.fanReadout, in: fanRect, ink: ink)
            cursorX += state.fanSlotWidth + mergedItemSpacing
        }
        for (index, column) in state.columns.enumerated() {
            if index > 0 { cursorX += mergedItemSpacing }
            let width = index < state.columnSlotWidths.count
                ? state.columnSlotWidths[index]
                : columnSlotWidth(for: column)
            let slotRect = NSRect(x: cursorX, y: rect.minY, width: width, height: rect.height)
            switch column {
            case .single(let item):
                drawResource(item, in: slotRect, ink: ink)
            case .stacked(let top, let bottom):
                MenuBarStackedPairRenderer.drawPair(top: top, bottom: bottom, in: slotRect, ink: ink)
            }
            cursorX += width
        }
    }

    private static func intrinsicWidth(for content: MenuBarResourceItemContent) -> CGFloat {
        switch content.style {
        case .sparkline:
            let labelWidth = measure(content.stackedLabel, font: stackedLabelFont)
            let valueWidth = measure(content.title, font: stackedValueFont)
            return ceil(sparklineWidth + sparklineSpacing + max(labelWidth, valueWidth))
        case .stacked:
            let labelWidth = measure(content.stackedLabel, font: stackedLabelFont)
            let valueWidth = measure(content.title, font: stackedValueFont)
            return ceil(max(labelWidth, valueWidth))
        case .icon:
            return ceil(iconSide + iconSpacing + measure(content.title, font: singleLineFont))
        case .label, .value:
            return ceil(measure(content.title, font: singleLineFont))
        }
    }

    private static func drawResource(_ content: MenuBarResourceItemContent, in rect: NSRect, ink: NSColor) {
        switch content.style {
        case .sparkline:
            let sparkRect = NSRect(
                x: rect.minX,
                y: rect.minY + (rect.height - sparklineHeight) / 2,
                width: sparklineWidth,
                height: sparklineHeight
            )
            drawSparkline(content.sparklineSamples, in: sparkRect, ink: ink)
            let textX = sparkRect.maxX + sparklineSpacing
            let textRect = NSRect(
                x: textX,
                y: rect.minY,
                width: max(rect.maxX - textX, 0),
                height: rect.height
            )
            drawStackedText(label: content.stackedLabel, value: content.title, in: textRect, ink: ink)
        case .stacked:
            drawStackedText(label: content.stackedLabel, value: content.title, in: rect, ink: ink)
        case .icon:
            let iconRect = NSRect(
                x: rect.minX,
                y: rect.minY + (rect.height - iconSide) / 2,
                width: iconSide,
                height: iconSide
            )
            drawTintedIcon(content.resource.icon, in: iconRect, ink: ink)
            drawRightAlignedSingleLineText(
                content.valueText,
                minX: iconRect.maxX + iconSpacing,
                in: rect,
                ink: ink
            )
        case .label:
            drawSingleLineText(content.labelText, atX: rect.minX, in: rect, ink: ink)
            let labelWidth = measure("\(content.labelText) ", font: singleLineFont)
            drawRightAlignedSingleLineText(
                content.valueText,
                minX: rect.minX + labelWidth,
                in: rect,
                ink: ink
            )
        case .value:
            drawRightAlignedSingleLineText(
                content.valueText,
                minX: rect.minX,
                in: rect,
                ink: ink
            )
        }
    }

    static func drawTintedIcon(_ icon: NSImage, in rect: NSRect, ink: NSColor) {
        guard let cgContext = NSGraphicsContext.current?.cgContext else {
            icon.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            return
        }
        cgContext.saveGState()
        cgContext.clip(to: rect)
        cgContext.beginTransparencyLayer(in: rect, auxiliaryInfo: nil)
        icon.draw(
            in: rect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: true,
            hints: nil
        )
        cgContext.saveGState()
        ink.setFill()
        cgContext.setBlendMode(.sourceIn)
        cgContext.fill(rect)
        cgContext.restoreGState()
        cgContext.endTransparencyLayer()
        cgContext.restoreGState()
    }

    static func drawSparkline(_ samples: [Double], in rect: NSRect, ink: NSColor) {
        let baselineY = rect.maxY - 0.5
        let baseline = NSBezierPath()
        baseline.move(to: NSPoint(x: rect.minX, y: baselineY))
        baseline.line(to: NSPoint(x: rect.maxX, y: baselineY))
        baseline.lineWidth = sparklineBaselineWidth
        ink.withAlphaComponent(sparklineBaselineAlpha).setStroke()
        baseline.stroke()

        let points = sparklinePoints(for: samples, in: rect)
        if points.count == 1 {
            let dot = NSRect(x: points[0].x - 1.25, y: points[0].y - 1.25, width: 2.5, height: 2.5)
            ink.setFill()
            NSBezierPath(ovalIn: dot).fill()
            return
        }
        guard points.count >= 2 else { return }

        let line = NSBezierPath()
        line.move(to: points[0])
        for point in points.dropFirst() {
            line.line(to: point)
        }
        line.lineWidth = sparklineLineWidth
        line.lineJoinStyle = .round
        line.lineCapStyle = .round

        if let area = line.copy() as? NSBezierPath, let last = points.last {
            area.line(to: NSPoint(x: last.x, y: baselineY))
            area.line(to: NSPoint(x: points[0].x, y: baselineY))
            area.close()
            ink.withAlphaComponent(sparklineFillAlpha).setFill()
            area.fill()
        }
        ink.setStroke()
        line.stroke()
    }

    private static func drawStackedText(label: String, value: String, in rect: NSRect, ink: NSColor) {
        let topText = NSAttributedString(string: label, attributes: [
            .font: stackedLabelFont,
            .foregroundColor: ink.withAlphaComponent(stackedLabelAlpha)
        ])
        let bottomText = NSAttributedString(string: value, attributes: [
            .font: stackedValueFont,
            .foregroundColor: ink
        ])
        let topX = rect.maxX - topText.size().width
        let bottomX = rect.maxX - bottomText.size().width
        let topY = rect.minY + 1.5 - (stackedLabelFont.ascender - stackedLabelFont.capHeight)
        let bottomY = rect.maxY - 1.5 - stackedValueFont.ascender
        topText.draw(at: NSPoint(x: topX, y: topY))
        bottomText.draw(at: NSPoint(x: bottomX, y: bottomY))
    }

    private static func drawFanReadout(_ readout: MenuBarMergedFanReadout, in rect: NSRect, ink: NSColor) {
        switch readout {
        case .none:
            return
        case .singleLine(let text):
            drawSingleLineText(text, atX: rect.minX, in: rect, ink: ink)
        case .stacked(let top, let bottom):
            let font = fanStackedFont
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: ink
            ]
            let topY = rect.minY + 1.5 - (font.ascender - font.capHeight)
            let bottomY = rect.maxY - 2.0 - font.ascender
            NSAttributedString(string: top, attributes: attributes).draw(at: NSPoint(x: rect.minX, y: topY))
            NSAttributedString(string: bottom, attributes: attributes).draw(at: NSPoint(x: rect.minX, y: bottomY))
        }
    }

    private static func drawSingleLineText(_ text: String, atX originX: CGFloat, in rect: NSRect, ink: NSColor) {
        let attributed = NSAttributedString(string: text, attributes: [
            .font: singleLineFont,
            .foregroundColor: ink
        ])
        let originY = rect.minY + (rect.height - attributed.size().height) / 2
        attributed.draw(at: NSPoint(x: originX, y: originY))
    }

    private static func drawRightAlignedSingleLineText(
        _ text: String,
        minX: CGFloat,
        in rect: NSRect,
        ink: NSColor
    ) {
        let attributed = NSAttributedString(string: text, attributes: [
            .font: singleLineFont,
            .foregroundColor: ink
        ])
        let size = attributed.size()
        let originX = max(minX, rect.maxX - size.width)
        let originY = rect.minY + (rect.height - size.height) / 2
        attributed.draw(at: NSPoint(x: originX, y: originY))
    }

    static func measure(_ text: String, font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}
