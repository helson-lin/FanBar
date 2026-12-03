import AppKit

/// Samples the foreground color a status button cell paints for template
/// content, so custom layers follow inactive menu bar dimming and `appearsDisabled`
/// alongside dark/light appearances.
@MainActor
enum MenuBarButtonTint {
    private static let sampleSide = 4

    private static let sampleSwatch: NSImage = {
        let size = NSSize(width: sampleSide, height: sampleSide)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setFill()
            rect.fill()
            return true
        }
        image.isTemplate = true
        return image
    }()

    /// Resolves the foreground color `button` currently applies to template
    /// images, falling back to `labelColor` if the cell draws nothing.
    static func resolvedCGColor(for button: NSButton) -> CGColor {
        if let sampled = sampleCellColor(for: button) {
            return sampled
        }
        return fallbackLabelColor(for: button)
    }

    private static func sampleCellColor(for button: NSButton) -> CGColor? {
        guard let cell = button.cell as? NSButtonCell else { return nil }
        let colorSpace = button.window?.colorSpace?.cgColorSpace
            ?? CGColorSpace(name: CGColorSpace.sRGB)
            ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: sampleSide,
            height: sampleSide,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        button.effectiveAppearance.performAsCurrentDrawingAppearance {
            let rect = NSRect(x: 0, y: 0, width: sampleSide, height: sampleSide)
            cell.drawImage(sampleSwatch, withFrame: rect, in: button)
        }
        NSGraphicsContext.restoreGraphicsState()

        guard let cgImage = context.makeImage(),
              let sampled = NSBitmapImageRep(cgImage: cgImage).colorAt(x: sampleSide / 2, y: sampleSide / 2),
              sampled.alphaComponent > 0
        else {
            return nil
        }
        return sampled.cgColor
    }

    private static func fallbackLabelColor(for button: NSButton) -> CGColor {
        var color = NSColor.labelColor.cgColor
        button.effectiveAppearance.performAsCurrentDrawingAppearance {
            color = NSColor.labelColor.cgColor
        }
        return color
    }
}
