import AppKit
import XCTest
@testable import FanBar

@MainActor
final class MenuBarIconStyleTests: XCTestCase {
    func testDefaultsToTheSystemFan() {
        XCTAssertEqual(MenuBarIconStyle.defaultStyle, .fan)
    }

    func testRetiredHandDrawnStylesResolveToTheSystemFan() {
        for raw in ["swirl", "ringed", "bold", "propeller", "guard", "blades", nil] {
            XCTAssertEqual(MenuBarIconStyle.stored(raw), .fan, raw ?? "nil")
        }
        XCTAssertEqual(MenuBarIconStyle.stored("outline"), .outline)
        XCTAssertEqual(MenuBarIconStyle.stored("none"), .none)
    }

    func testNoneHidesTheGlyph() {
        XCTAssertEqual(MenuBarIconStyle.none.rawValue, "none")
        XCTAssertFalse(MenuBarIconStyle.none.showsGlyph)
        XCTAssertTrue(MenuBarIconStyle.fan.showsGlyph)
        XCTAssertEqual(MenuBarIconStyle(rawValue: "none"), MenuBarIconStyle.none)
        for isManual in [false, true] {
            let image = MenuBarIconStyle.none.image(isManual: isManual)
            XCTAssertEqual(image.size, .zero)
            XCTAssertTrue(image.isTemplate)
        }
    }

    func testEveryStyleRendersATemplateOnTheSharedCanvas() {
        for style in MenuBarIconStyle.allCases where style.showsGlyph {
            let image = style.image(isManual: false)
            XCTAssertTrue(image.isTemplate, "\(style)")
            XCTAssertEqual(image.size, NSSize(width: MenuBarIconStyle.canvasSide, height: MenuBarIconStyle.canvasSide), "\(style)")
            XCTAssertGreaterThan(inkCoverage(of: image), 0.15, "\(style) should not be blank")
        }
    }

    /// Manual control must change the silhouette, not just a tint.
    func testManualModeAddsInkAtTheHub() {
        for style in MenuBarIconStyle.allCases where style.showsGlyph {
            let automatic = inkCoverage(of: style.image(isManual: false))
            let manual = inkCoverage(of: style.image(isManual: true))
            XCTAssertGreaterThan(manual, automatic, "\(style)")
        }
    }

    /// Optical alignment: every glyph must read as the same size and weight
    /// in the menu bar. Bounding boxes alone are not enough — a heavy closed
    /// ring reads larger than an open pinwheel of equal diameter — so styles
    /// are tuned against ink extent and ink coverage within these bands.
    func testStylesShareOpticalSizeAndWeight() {
        for style in MenuBarIconStyle.allCases where style.showsGlyph {
            let image = style.image(isManual: false)
            let diameter = inkDiameter(of: image)
            XCTAssertGreaterThanOrEqual(diameter, 15.5, "\(style) reads too small")
            XCTAssertLessThanOrEqual(diameter, 17.6, "\(style) reads too large")
        }
    }

    /// The Fan choice is the system symbol scaled into the menu-bar slot,
    /// not a hand-drawn stand-in.
    func testFanGlyphMatchesTheSystemSymbol() throws {
        let glyph = MenuBarIconStyle.fan.image(isManual: false)
        let configuration = NSImage.SymbolConfiguration(pointSize: MenuBarIconStyle.glyphSide, weight: .regular)
        let symbol = try XCTUnwrap(
            NSImage(systemSymbolName: FanBarSymbols.fanFill, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration)
        )
        let reference = NSImage(size: glyph.size, flipped: false) { _ in
            let canvas = glyph.size.width
            let side = MenuBarIconStyle.glyphSide
            let origin = (canvas - side) / 2
            symbol.draw(in: NSRect(x: origin, y: origin, width: side, height: side))
            return true
        }
        // Cropped and scaled, so the pixels are not identical, but the glyph
        // must stay inside the system symbol's silhouette.
        XCTAssertGreaterThan(inkOverlap(glyph, inside: reference), 0.9)
    }

    /// A quarter turn must keep the same amount of ink. System symbols are not
    /// pixel-identical after resampling, especially the thin outline strokes.
    func testQuarterTurnKeepsTheGlyphInk() {
        for style in MenuBarIconStyle.allCases where style.showsGlyph {
            for isManual in [false, true] {
                let upright = inkCoverage(of: style.image(isManual: isManual))
                let turned = inkCoverage(of: style.image(isManual: isManual, degrees: 90))
                XCTAssertEqual(turned, upright, accuracy: 0.02, "\(style) manual=\(isManual)")
            }
        }
    }

    /// Regression (issue #194): positive angles must render a visually
    /// clockwise turn in screen coordinates, both standalone and when drawn
    /// into a flipped `NSStatusBarButton`.
    func testPositiveDegreesRotateGlyphClockwise() throws {
        for style in MenuBarIconStyle.allCases where style.showsGlyph {
            let upright = style.image(isManual: false, degrees: 0)
            let turned = style.image(isManual: false, degrees: 30)
            let clockwiseDiff = try MenuBarIconRotationCheck.meanAlphaDifference(
                from: upright, to: turned, rotatedClockwiseBy: 30
            )
            let counterClockwiseDiff = try MenuBarIconRotationCheck.meanAlphaDifference(
                from: upright, to: turned, rotatedClockwiseBy: -30
            )
            XCTAssertLessThan(clockwiseDiff, 0.05, "\(style) did not match a 30° clockwise turn")
            XCTAssertLessThan(
                clockwiseDiff * 3, counterClockwiseDiff,
                "\(style) appears rotated counterclockwise instead of clockwise"
            )
        }

        // Verify the rendered image keeps the same clockwise orientation when
        // drawn by a flipped NSStatusBarButton (the Intel menu-bar path).
        let uprightButtonBitmap = try renderInStatusButton(MenuBarIconStyle.fan.image(isManual: false, degrees: 0))
        let turnedButtonBitmap = try renderInStatusButton(MenuBarIconStyle.fan.image(isManual: false, degrees: 30))
        let clockwiseDiff = MenuBarIconRotationCheck.meanAlphaDifference(
            from: uprightButtonBitmap, to: turnedButtonBitmap, rotatedClockwiseBy: 30
        )
        let counterClockwiseDiff = MenuBarIconRotationCheck.meanAlphaDifference(
            from: uprightButtonBitmap, to: turnedButtonBitmap, rotatedClockwiseBy: -30
        )
        XCTAssertLessThan(clockwiseDiff, 0.08)
        XCTAssertLessThan(clockwiseDiff * 3, counterClockwiseDiff)
    }

    private func renderInStatusButton(_ image: NSImage) throws -> NSBitmapImageRep {
        let button = NSStatusBarButton(frame: NSRect(origin: .zero, size: image.size))
        button.title = ""
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.image = image
        let bitmap = try XCTUnwrap(button.bitmapImageRepForCachingDisplay(in: button.bounds))
        button.cacheDisplay(in: button.bounds, to: bitmap)
        return bitmap
    }

    /// Share of `glyph` ink that also lies on `container` ink.
    private func inkOverlap(_ glyph: NSImage, inside container: NSImage) -> Double {
        let pixels = 72
        guard let left = render(glyph, pixels: pixels), let right = render(container, pixels: pixels) else { return 0 }
        var ink = 0.0
        var shared = 0.0
        for y in 0..<pixels {
            for x in 0..<pixels {
                let alpha = Double(left.colorAt(x: x, y: y)?.alphaComponent ?? 0)
                guard alpha > 0.3 else { continue }
                ink += 1
                if (right.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.05 {
                    shared += 1
                }
            }
        }
        return ink == 0 ? 0 : shared / ink
    }

    /// The farthest inked pixel from the canvas centre, as a diameter in points.
    private func inkDiameter(of image: NSImage) -> Double {
        let pixels = 72
        guard let rep = render(image, pixels: pixels) else { return 0 }
        let center = Double(pixels) / 2
        var maxRadius = 0.0
        for y in 0..<pixels {
            for x in 0..<pixels where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.3 {
                let dx = Double(x) + 0.5 - center
                let dy = Double(y) + 0.5 - center
                maxRadius = max(maxRadius, (dx * dx + dy * dy).squareRoot())
            }
        }
        return maxRadius * 2 * Double(image.size.width) / Double(pixels)
    }

    private func render(_ image: NSImage, pixels: Int) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        rep.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    private func inkCoverage(of image: NSImage) -> Double {
        let pixels = 72
        guard let rep = render(image, pixels: pixels) else { return 0 }
        var ink = 0.0
        for y in 0..<pixels {
            for x in 0..<pixels {
                ink += Double(rep.colorAt(x: x, y: y)?.alphaComponent ?? 0)
            }
        }
        // Measured against the glyph area, not the padded canvas, so the
        // weight bands stay meaningful if the transparent border changes.
        let glyphFraction = Double(MenuBarIconStyle.glyphSide / MenuBarIconStyle.canvasSide)
        return ink / Double(pixels * pixels) / (glyphFraction * glyphFraction)
    }
}

/// Shared pixel-level check that compares two rendered icon frames in screen
/// coordinates (`x` right, `y` down) against an expected clockwise rotation.
@MainActor
enum MenuBarIconRotationCheck {
    static func meanAlphaDifference(
        from base: NSImage,
        to target: NSImage,
        rotatedClockwiseBy degrees: Double,
        pixels: Int = 80
    ) throws -> Double {
        let baseBitmap = try renderBitmap(of: base, pixels: pixels)
        let targetBitmap = try renderBitmap(of: target, pixels: pixels)
        return meanAlphaDifference(from: baseBitmap, to: targetBitmap, rotatedClockwiseBy: degrees)
    }

    static func meanAlphaDifference(
        from base: NSBitmapImageRep,
        to target: NSBitmapImageRep,
        rotatedClockwiseBy degrees: Double
    ) -> Double {
        let width = min(base.pixelsWide, target.pixelsWide)
        let height = min(base.pixelsHigh, target.pixelsHigh)
        let centerX = Double(width - 1) / 2
        let centerY = Double(height - 1) / 2
        let radians = degrees * Double.pi / 180
        let cosine = cos(radians)
        let sine = sin(radians)
        var total = 0.0
        var samples = 0
        for y in 0..<height {
            for x in 0..<width {
                let offsetX = Double(x) - centerX
                let offsetY = Double(y) - centerY
                // Inverse of clockwise rotation in y-down screen coordinates:
                // forward maps (dx, dy) -> (dx*cos - dy*sin, dx*sin + dy*cos).
                let sourceX = Int((offsetX * cosine + offsetY * sine + centerX).rounded())
                let sourceY = Int((-offsetX * sine + offsetY * cosine + centerY).rounded())
                guard sourceX >= 0, sourceX < width, sourceY >= 0, sourceY < height else { continue }
                let targetAlpha = Double(target.colorAt(x: x, y: y)?.alphaComponent ?? 0)
                let baseAlpha = Double(base.colorAt(x: sourceX, y: sourceY)?.alphaComponent ?? 0)
                total += abs(targetAlpha - baseAlpha)
                samples += 1
            }
        }
        return samples == 0 ? 1 : total / Double(samples)
    }

    private static func renderBitmap(of image: NSImage, pixels: Int) throws -> NSBitmapImageRep {
        let bitmap = try XCTUnwrap(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
            )
        )
        bitmap.size = image.size
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        return bitmap
    }
}
