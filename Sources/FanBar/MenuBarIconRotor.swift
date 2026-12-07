import AppKit

/// Spins the status-item icon with Core Animation instead of swapping images.
///
/// Every image swap makes AppKit re-snapshot the status item for each other
/// display's menu bar, about 0.85% of a core per frame per second on a Mac mini
/// M4 with two displays. A layer animation runs in the render server and costs
/// next to nothing, but sublayers are not part of those snapshots: only the
/// menu bar that hosts the live item turns.
///
/// While the rotor spins, the button holds a transparent placeholder the size
/// of the icon (see `MenuBarIconAnimator`), so the live menu bar shows only the
/// rotor and the other menu bars show an empty slot until the spin stops.
///
/// An earlier version kept the still icon and cut it out of the live menu bar
/// with a Core Image backdrop filter. WindowServer re-rendered that backdrop
/// on every frame, and on some Macs drew magenta blocks across FanBar's and
/// neighboring apps' status items (issue #162), so the rotor uses no filters.
@MainActor
final class MenuBarIconRotor {
    /// Intel Macs keep swapping capped frames, as they did before the rotor
    /// stopped using a backdrop filter.
    static var isSupported: Bool {
        #if arch(arm64)
        true
        #else
        false
        #endif
    }

    private weak var button: NSButton?
    /// Hosts the spinning layers inside an NSView so AppKit's recursive
    /// display invalidation on inactive menu bar transitions reaches `updateLayer()`.
    private let hostView = RotorHostView()
    /// Painted in the menu bar's text color and cut to the icon by `glyph`.
    private let tint = CALayer()
    /// Carries the template icon as a mask and holds the rotation.
    private let glyph = CALayer()
    private var appearsDisabledObservation: NSKeyValueObservation?
    private var image: NSImage?
    private(set) var turnsPerSecond = 0.0

    private static let spinKey = "spin"

    init() {
        hostView.wantsLayer = true
        tint.mask = glyph
        for layer in [tint, glyph] {
            layer.actions = ["position": NSNull(), "bounds": NSNull(), "contents": NSNull(), "backgroundColor": NSNull()]
        }
        hostView.onUpdateTint = { [weak self] in
            self?.refreshTint()
        }
        hostView.onUpdateBackingProperties = { [weak self] in
            guard let self, let button = self.button else { return }
            self.updateScale(for: button)
            self.updateTint(for: button)
        }
    }

    var isAttached: Bool {
        hostView.superview != nil && tint.superlayer != nil
    }

    /// Places the rotor over `iconRect` (in the button's coordinates) and starts
    /// or keeps spinning at `turnsPerSecond`.
    func show(_ image: NSImage, in iconRect: CGRect, on button: NSButton) {
        attachIfNeeded(to: button)
        withoutAnimation {
            if hostView.frame != iconRect {
                hostView.frame = iconRect
                tint.frame = CGRect(origin: .zero, size: iconRect.size)
                glyph.frame = tint.bounds
            }
            if self.image !== image {
                self.image = image
                glyph.contents = image
                updateScale(for: button)
            }
        }
    }

    /// Changes the speed without a jump: the current angle is kept and the
    /// animation continues from it. Zero holds the icon where it is.
    func setTurnsPerSecond(_ value: Double) {
        guard isAttached, abs(value - turnsPerSecond) > 0.005 else { return }
        turnsPerSecond = value
        withoutAnimation {
            if glyph.animation(forKey: Self.spinKey) == nil {
                let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                spin.fromValue = 0
                // The button layer is flipped, so a positive Z rotation turns
                // clockwise on screen, matching the swapped frames.
                spin.toValue = 2 * Double.pi
                spin.duration = 1
                spin.repeatCount = .infinity
                spin.isRemovedOnCompletion = false
                glyph.speed = 0
                glyph.timeOffset = 0
                glyph.add(spin, forKey: Self.spinKey)
            }
            glyph.timeOffset = glyph.convertTime(CACurrentMediaTime(), from: nil)
            glyph.beginTime = CACurrentMediaTime()
            glyph.speed = Float(value)
        }
    }

    /// Removes the layers; the owner puts the still icon back on the button.
    func detach() {
        guard isAttached || hostView.superview != nil || button != nil || appearsDisabledObservation != nil else {
            return
        }
        withoutAnimation {
            glyph.removeAnimation(forKey: Self.spinKey)
            tint.removeFromSuperlayer()
        }
        hostView.removeFromSuperview()
        appearsDisabledObservation = nil
        button = nil
        turnsPerSecond = 0
        image = nil
    }

    private func attachIfNeeded(to button: NSButton) {
        guard !isAttached || self.button !== button else { return }
        let buttonChanged = self.button !== button
        self.button = button
        if buttonChanged {
            appearsDisabledObservation = MenuBarButtonTint.observeAppearsDisabled(on: button) { [weak self] in
                self?.refreshTint()
            }
        }
        if hostView.superview !== button {
            hostView.removeFromSuperview()
            button.wantsLayer = true
            button.addSubview(hostView)
        }
        hostView.wantsLayer = true
        guard let hostLayer = hostView.layer else { return }
        if tint.superlayer !== hostLayer {
            withoutAnimation { hostLayer.addSublayer(tint) }
        }
        updateScale(for: button)
        updateTint(for: button)
    }

    private func refreshTint() {
        guard let button else { return }
        updateTint(for: button)
    }

    /// The live menu bar's foreground color, including dimmed inactive displays,
    /// so the spinning icon matches its neighbors in every state.
    private func updateTint(for button: NSButton) {
        let color = MenuBarButtonTint.resolvedCGColor(for: button)
        withoutAnimation { tint.backgroundColor = color }
    }

    private func updateScale(for button: NSButton) {
        let scale = button.window?.backingScaleFactor ?? 2
        withoutAnimation {
            glyph.contentsScale = scale
            tint.contentsScale = scale
        }
    }

    private func withoutAnimation(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}

/// Transparent flipped layer host so AppKit propagates appearance, backing
/// scale, and inactive-menu-bar invalidation into `MenuBarIconRotor`.
@MainActor
private final class RotorHostView: NSView {
    var onUpdateTint: (() -> Void)?
    var onUpdateBackingProperties: (() -> Void)?

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func updateLayer() {
        onUpdateTint?()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onUpdateTint?()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        onUpdateBackingProperties?()
    }
}
