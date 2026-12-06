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
    static func resolvedCGColor(
        for button: NSButton,
        preferredColorSpace: CGColorSpace? = nil
    ) -> CGColor {
        let colorSpace = preferredColorSpace ?? button.window?.colorSpace?.cgColorSpace
        if let sampled = sampleCellColor(for: button, preferredColorSpace: colorSpace) {
            return sampled
        }
        return fallbackLabelColor(for: button)
    }

    /// Observes `NSStatusBarButton.appearsDisabled` so layer-backed subviews
    /// refresh when AppKit toggles dimming without invalidating child views.
    static func observeAppearsDisabled(
        on button: NSButton,
        onChange: @escaping @MainActor () -> Void
    ) -> NSKeyValueObservation? {
        guard let statusButton = button as? NSStatusBarButton else { return nil }
        return statusButton.observe(\.appearsDisabled, options: [.old, .new]) { _, change in
            guard change.oldValue != change.newValue else { return }
            MainActor.assumeIsolated(onChange)
        }
    }

    private static func sampleCellColor(
        for button: NSButton,
        preferredColorSpace: CGColorSpace?
    ) -> CGColor? {
        guard let cell = button.cell as? NSButtonCell,
              let context = makeSampleContext(preferredColorSpace: preferredColorSpace)
        else {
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

    private static func makeSampleContext(preferredColorSpace: CGColorSpace?) -> CGContext? {
        let candidates = [
            preferredColorSpace,
            CGColorSpace(name: CGColorSpace.sRGB),
            CGColorSpaceCreateDeviceRGB()
        ].compactMap { $0 }

        for colorSpace in candidates {
            if let context = CGContext(
                data: nil,
                width: sampleSide,
                height: sampleSide,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) {
                return context
            }
        }
        return nil
    }

    private static func fallbackLabelColor(for button: NSButton) -> CGColor {
        var color = NSColor.labelColor.cgColor
        button.effectiveAppearance.performAsCurrentDrawingAppearance {
            color = NSColor.labelColor.cgColor
        }
        return color
    }
}
