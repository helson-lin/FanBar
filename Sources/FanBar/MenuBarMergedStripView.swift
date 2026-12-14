import AppKit

/// Draws the merged fan readout and resource strip beside the status button's
/// icon without exposing an intrinsic size, avoiding AppKit replicant redraw loops.
@MainActor
final class MenuBarMergedStripView: NSView {
    private struct CachedTemplate {
        let state: MenuBarMergedStripState
        let image: NSImage
    }

    var state: MenuBarMergedStripState? {
        didSet {
            guard state != oldValue else { return }
            cachedTemplate = nil
            needsDisplay = true
        }
    }

    private var cachedTemplate: CachedTemplate?
    private var appearsDisabledObservation: NSKeyValueObservation?

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        appearsDisabledObservation = (superview as? NSButton).flatMap { button in
            MenuBarButtonTint.observeAppearsDisabled(on: button) { [weak self] in
                self?.needsDisplay = true
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let state, bounds.width > 0, bounds.height > 0 else { return }
        let stripHeight = MenuBarResourceRenderer.canvasHeight
        let imageRect = NSRect(
            x: 0,
            y: ((bounds.height - stripHeight) / 2).rounded(),
            width: state.tailWidth,
            height: stripHeight
        )
        if let button = superview as? NSButton, let cell = button.cell as? NSButtonCell {
            let image = templateImage(for: state)
            cell.drawImage(image, withFrame: imageRect, in: button)
            return
        }
        MenuBarResourceRenderer.drawMergedTail(state, in: imageRect, ink: .labelColor)
    }

    private func templateImage(for state: MenuBarMergedStripState) -> NSImage {
        if let cachedTemplate, cachedTemplate.state == state {
            return cachedTemplate.image
        }
        let image = MenuBarResourceRenderer.renderMergedTailImage(state)
        cachedTemplate = CachedTemplate(state: state, image: image)
        return image
    }
}
