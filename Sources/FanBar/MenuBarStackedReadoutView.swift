import AppKit

/// Draws the two-line menu bar readout.
///
/// AppKit snapshots the status button once per menu bar replicant and assigns
/// each snapshot's appearance to the button first. An NSTextField answers that
/// appearance change by invalidating its intrinsic size and display, which
/// schedules the next snapshot, so the status item never stops redrawing. This
/// view has no intrinsic size and draws a cached template image through the
/// status button's cell, so it follows inactive menu bar dimming and each
/// replicant's appearance without triggering extra redraws.
@MainActor
final class MenuBarStackedReadoutView: NSView {
    private nonisolated static let lineHeight: CGFloat = 10

    var text = "" {
        didSet {
            guard text != oldValue else { return }
            cachedTemplate = nil
            cachedSize = .zero
            needsDisplay = true
        }
    }

    private var cachedTemplate: NSImage?
    private var cachedSize: NSSize = .zero

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !text.isEmpty, bounds.width > 0, bounds.height > 0 else { return }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard !lines.isEmpty else { return }

        if let button = superview as? NSButton, let cell = button.cell as? NSButtonCell {
            let image = templateImage(for: lines, size: bounds.size)
            cell.drawImage(image, withFrame: bounds, in: button)
            return
        }

        Self.drawLines(lines, in: bounds, font: MenuBarButtonContent.stackedFont, color: .labelColor)
    }

    private func templateImage(for lines: [String], size: NSSize) -> NSImage {
        if let cachedTemplate, cachedSize == size {
            return cachedTemplate
        }
        let font = MenuBarButtonContent.stackedFont
        let image = NSImage(size: size, flipped: true) { rect in
            Self.drawLines(lines, in: rect, font: font, color: .black)
            return true
        }
        image.isTemplate = true
        cachedTemplate = image
        cachedSize = size
        return image
    }

    private nonisolated static func drawLines(
        _ lines: [String],
        in rect: NSRect,
        font: NSFont,
        color: NSColor
    ) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        var y = ((rect.height - lineHeight * CGFloat(lines.count)) / 2).rounded()
        for line in lines {
            // Center each glyph run within its fixed line box.
            let baselineOffset = (lineHeight - (font.ascender - font.descender)) / 2
            NSAttributedString(string: line, attributes: attributes)
                .draw(at: NSPoint(x: 0, y: y + baselineOffset))
            y += lineHeight
        }
    }
}
