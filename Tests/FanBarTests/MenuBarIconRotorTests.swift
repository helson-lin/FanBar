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
        XCTAssertNil(hostView.hitTest(NSPoint(x: 8, y: 8)))

        let activeDark = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertGreaterThan(activeDark.redComponent, 0.8)
        XCTAssertGreaterThan(activeDark.alphaComponent, 0.7)

        button.appearsDisabled = true
        hostView.updateLayer()
        let dimmedDark = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertLessThan(
            dimmedDark.redComponent * dimmedDark.alphaComponent,
            activeDark.redComponent * activeDark.alphaComponent * 0.6
        )

        button.appearsDisabled = false
        button.appearance = NSAppearance(named: .aqua)
        hostView.viewDidChangeEffectiveAppearance()
        let activeLight = try XCTUnwrap(sRGBColor(tintLayer.backgroundColor))
        XCTAssertLessThan(activeLight.redComponent, 0.2)
        XCTAssertGreaterThan(activeLight.alphaComponent, 0.7)

        hostView.viewDidChangeBackingProperties()
        rotor.detach()
        XCTAssertFalse(rotor.isAttached)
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
