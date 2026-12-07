import AppKit
import XCTest
@testable import FanBar

@MainActor
final class MenuBarIconRotorTests: XCTestCase {
    /// Regression (issue #162): a backdrop filter in the status item made
    /// WindowServer redraw the menu bar behind it on every frame and, on some
    /// Macs, paint magenta blocks over FanBar's and other apps' items.
    func testSpinningIconUsesNoBackdropOrCoreImageFilters() {
        let rotor = MenuBarIconRotor()
        let button = NSButton(title: "", target: nil, action: nil)
        button.frame = NSRect(x: 0, y: 0, width: 24, height: 22)
        let initialSubviews = Set(button.subviews.map(ObjectIdentifier.init))
        let image = MenuBarIconAnimator.staticIcon(style: .defaultStyle, isManual: false)

        rotor.show(image, in: CGRect(x: 4, y: 3, width: 16, height: 16), on: button)
        rotor.setTurnsPerSecond(0.5)

        XCTAssertTrue(rotor.isAttached)
        XCTAssertFalse(button.layerUsesCoreImageFilters)
        let layers = allLayers(under: button.layer)
        XCTAssertFalse(layers.isEmpty)
        for layer in layers {
            XCTAssertNil(layer.backgroundFilters, "\(layer) has a backdrop filter")
            XCTAssertNil(layer.filters, "\(layer) has a filter")
        }

        rotor.detach()
        XCTAssertFalse(rotor.isAttached)
        XCTAssertEqual(
            button.subviews.filter { !initialSubviews.contains(ObjectIdentifier($0)) }.count,
            0
        )
    }

    func testSpinningIconTintDimsWhenStatusButtonDims() throws {
        let rotor = MenuBarIconRotor()
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 24, height: 22))
        button.appearance = NSAppearance(named: .darkAqua)
        let initialSubviews = Set(button.subviews.map(ObjectIdentifier.init))
        let image = MenuBarIconAnimator.staticIcon(style: .defaultStyle, isManual: false)

        rotor.show(image, in: CGRect(x: 4, y: 3, width: 16, height: 16), on: button)
        let hostView = try XCTUnwrap(button.subviews.first { !initialSubviews.contains(ObjectIdentifier($0)) })
        let tintLayer = try XCTUnwrap(hostView.layer?.sublayers?.first)
        let glyphLayer = try XCTUnwrap(tintLayer.mask)
        XCTAssertNil(hostView.hitTest(NSPoint(x: 8, y: 8)))

        let activeDark = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertGreaterThan(activeDark.redComponent, 0.8)
        XCTAssertGreaterThan(activeDark.alphaComponent, 0.7)

        // Setting `appearsDisabled` must refresh tint without requiring a manual `updateLayer()`.
        button.appearsDisabled = true
        let dimmedDark = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertLessThan(
            dimmedDark.redComponent * dimmedDark.alphaComponent,
            activeDark.redComponent * activeDark.alphaComponent * 0.6
        )

        // `updateLayer()` also refreshes tint for AppKit's inactive-menu-bar invalidation path.
        tintLayer.backgroundColor = NSColor.black.cgColor
        hostView.updateLayer()
        let refreshedDark = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertGreaterThan(refreshedDark.redComponent, 0.5)

        button.appearsDisabled = false
        button.appearance = NSAppearance(named: .aqua)
        hostView.viewDidChangeEffectiveAppearance()
        let activeLight = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertLessThan(activeLight.redComponent, 0.2)
        XCTAssertGreaterThan(activeLight.alphaComponent, 0.7)

        button.appearsDisabled = true
        let dimmedLight = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertLessThan(dimmedLight.redComponent, 0.4)
        XCTAssertLessThan(dimmedLight.alphaComponent, activeLight.alphaComponent * 0.7)

        tintLayer.contentsScale = 1
        glyphLayer.contentsScale = 1
        tintLayer.backgroundColor = NSColor.white.cgColor
        hostView.viewDidChangeBackingProperties()
        let expectedScale = button.window?.backingScaleFactor ?? 2
        XCTAssertEqual(tintLayer.contentsScale, expectedScale)
        XCTAssertEqual(glyphLayer.contentsScale, expectedScale)
        let refreshedLight = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertLessThan(refreshedLight.redComponent, 0.4)

        rotor.detach()
        XCTAssertFalse(rotor.isAttached)
    }

    func testButtonTintRetriesSRGBWhenPreferredColorSpaceIsIncompatible() throws {
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 24, height: 22))
        button.appearance = NSAppearance(named: .darkAqua)
        let activeDark = try XCTUnwrap(sRGBColor(MenuBarButtonTint.resolvedCGColor(for: button)))

        button.appearsDisabled = true
        let sampledWithCMYK = try XCTUnwrap(
            sRGBColor(
                MenuBarButtonTint.resolvedCGColor(
                    for: button,
                    preferredColorSpace: CGColorSpaceCreateDeviceCMYK()
                )
            )
        )
        XCTAssertLessThan(
            sampledWithCMYK.redComponent * sampledWithCMYK.alphaComponent,
            activeDark.redComponent * activeDark.alphaComponent * 0.6
        )
    }

    func testDetachRemovesHostViewAfterPartialAttachment() throws {
        let rotor = MenuBarIconRotor()
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 24, height: 22))
        let initialSubviews = Set(button.subviews.map(ObjectIdentifier.init))
        let image = MenuBarIconAnimator.staticIcon(style: .defaultStyle, isManual: false)

        rotor.show(image, in: CGRect(x: 4, y: 3, width: 16, height: 16), on: button)
        let hostView = try XCTUnwrap(button.subviews.first { !initialSubviews.contains(ObjectIdentifier($0)) })
        hostView.layer?.sublayers?.forEach { $0.removeFromSuperlayer() }
        XCTAssertFalse(rotor.isAttached)

        rotor.detach()
        XCTAssertNil(hostView.superview)
    }

    func testButtonTintFallsBackToLabelColorWhenCellDrawsNothing() throws {
        final class BlankButtonCell: NSButtonCell {
            override func drawImage(_ image: NSImage, withFrame frame: NSRect, in controlView: NSView) {}
        }
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 24, height: 22))
        button.cell = BlankButtonCell()
        button.appearance = NSAppearance(named: .darkAqua)

        let fallback = try XCTUnwrap(sRGBColor(MenuBarButtonTint.resolvedCGColor(for: button)))
        XCTAssertGreaterThan(fallback.redComponent, 0.8)
        XCTAssertGreaterThan(fallback.alphaComponent, 0.7)
    }

    /// Regression (issue #194): the Core Animation rotor must rotate visually
    /// clockwise in the status button's flipped layer geometry.
    func testSpinningRotorTurnsClockwiseOnScreen() throws {
        let rootView = NSView(frame: NSRect(x: 0, y: 0, width: 40, height: 40))
        rootView.wantsLayer = true
        let window = NSWindow(contentRect: rootView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = rootView
        defer { window.contentView = nil }

        let button = NSStatusBarButton(frame: NSRect(x: 8, y: 9, width: 24, height: 22))
        button.title = ""
        button.isBordered = false
        rootView.addSubview(button)

        let rotor = MenuBarIconRotor()
        defer { rotor.detach() }
        let initialSubviews = Set(button.subviews.map(ObjectIdentifier.init))
        rotor.show(twelveOClockMarker(), in: CGRect(x: 2, y: 1, width: 20, height: 20), on: button)
        rotor.setTurnsPerSecond(1)
        rootView.layoutSubtreeIfNeeded()
        CATransaction.flush()

        let hostView = try XCTUnwrap(button.subviews.first { !initialSubviews.contains(ObjectIdentifier($0)) })
        let tintLayer = try XCTUnwrap(hostView.layer?.sublayers?.first)
        let glyphLayer = try XCTUnwrap(tintLayer.mask)
        let spin = try XCTUnwrap(glyphLayer.animation(forKey: "spin") as? CABasicAnimation)
        let fromAngle = try XCTUnwrap(spin.fromValue as? Double)
        let toAngle = try XCTUnwrap(spin.toValue as? Double)

        XCTAssertEqual(spin.keyPath, "transform.rotation.z")
        XCTAssertEqual(fromAngle, 0, accuracy: 1e-9)
        XCTAssertEqual(toAngle, 2 * Double.pi, accuracy: 1e-9)
        XCTAssertTrue(glyphLayer.contentsAreFlipped())

        // Empirically verify the rendered direction: in screen coordinates
        // (y increases downward), a quarter turn must move a 12-o'clock marker
        // to 3 o'clock (to the right of center), never 9 o'clock (left).
        let rootLayer = try XCTUnwrap(rootView.layer)
        glyphLayer.removeAllAnimations()
        let upright = try renderedInkCentroid(of: rootLayer, size: 40)
        XCTAssertEqual(upright.x, 19.5, accuracy: 1.5)
        XCTAssertLessThan(upright.y, 15, "Marker must start near 12 o'clock")

        let quarterTurn = fromAngle + (toAngle - fromAngle) * 0.25
        glyphLayer.transform = CATransform3DMakeRotation(quarterTurn, 0, 0, 1)
        let turned = try renderedInkCentroid(of: rootLayer, size: 40)
        XCTAssertGreaterThan(turned.x, 24, "Quarter turn must move marker to 3 o'clock (clockwise)")
        XCTAssertEqual(turned.y, 19.5, accuracy: 1.5)
    }

    private func twelveOClockMarker() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.midX - 2, y: rect.maxY - 5, width: 4, height: 4)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func renderedInkCentroid(of layer: CALayer, size: Int) throws -> CGPoint {
        let bitmap = try XCTUnwrap(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
            )
        )
        let context = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: bitmap)).cgContext
        layer.render(in: context)
        var weightedX = 0.0
        var weightedY = 0.0
        var totalAlpha = 0.0
        for y in 0..<size {
            for x in 0..<size {
                let alpha = Double(bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0)
                weightedX += Double(x) * alpha
                weightedY += Double(y) * alpha
                totalAlpha += alpha
            }
        }
        XCTAssertGreaterThan(totalAlpha, 0, "Rendered layer must contain visible ink")
        return CGPoint(x: weightedX / totalAlpha, y: weightedY / totalAlpha)
    }

    private func sRGBColor(_ cgColor: CGColor?) -> NSColor? {
        guard let cgColor else { return nil }
        return NSColor(cgColor: cgColor)?.usingColorSpace(.sRGB)
    }

    private func allLayers(under root: CALayer?) -> [CALayer] {
        guard let root else { return [] }
        let children = (root.sublayers ?? []) + [root.mask].compactMap { $0 }
        return [root] + children.flatMap { allLayers(under: $0) }
    }
}
