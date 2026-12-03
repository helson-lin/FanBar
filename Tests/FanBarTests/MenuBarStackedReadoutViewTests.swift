import AppKit
import XCTest
@testable import FanBar

@MainActor
final class MenuBarStackedReadoutViewTests: XCTestCase {
    func testStackedReadoutDimsWhenStatusButtonDims() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 60, height: 22),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 60, height: 22))
        button.wantsLayer = true
        button.appearance = NSAppearance(named: .darkAqua)
        window.contentView?.addSubview(button)

        let readout = MenuBarStackedReadoutView(frame: NSRect(x: 24, y: 0, width: 32, height: 22))
        readout.text = "60°\n1,000"
        button.addSubview(readout)

        XCTAssertNil(readout.hitTest(NSPoint(x: 4, y: 4)))

        let activeDark = try renderMetrics(of: readout)
        XCTAssertGreaterThan(activeDark.peakLuminance, 0.7)

        readout.needsDisplay = false
        button.appearsDisabled = true
        XCTAssertTrue(readout.needsDisplay)
        let dimmedDark = try renderMetrics(of: readout)
        XCTAssertGreaterThan(dimmedDark.peakLuminance, 0.1)
        XCTAssertLessThan(dimmedDark.peakLuminance, activeDark.peakLuminance * 0.6)

        button.appearsDisabled = false
        button.appearance = NSAppearance(named: .aqua)
        let activeLight = try renderMetrics(of: readout)
        XCTAssertGreaterThan(activeLight.peakAlpha, 0.7)

        readout.needsDisplay = false
        button.appearsDisabled = true
        XCTAssertTrue(readout.needsDisplay)
        let dimmedLight = try renderMetrics(of: readout)
        XCTAssertGreaterThan(dimmedLight.peakAlpha, 0.1)
        XCTAssertLessThan(dimmedLight.peakAlpha, activeLight.peakAlpha * 0.7)
    }

    func testStackedReadoutInvalidatesCachedTemplateWhenTextChanges() throws {
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 60, height: 22))
        button.appearance = NSAppearance(named: .darkAqua)

        let readout = MenuBarStackedReadoutView(frame: NSRect(x: 24, y: 0, width: 32, height: 22))
        readout.text = "88°\n8,888"
        button.addSubview(readout)

        let densePixels = try renderMetrics(of: readout).visiblePixels
        XCTAssertGreaterThan(densePixels, 0)

        // Assigning identical text keeps the cached template intact.
        readout.text = "88°\n8,888"
        XCTAssertEqual(try renderMetrics(of: readout).visiblePixels, densePixels)

        // Changing text must invalidate the cached template image so the menu bar updates.
        readout.text = "1°\n0"
        let sparsePixels = try renderMetrics(of: readout).visiblePixels
        XCTAssertGreaterThan(sparsePixels, 0)
        XCTAssertLessThan(sparsePixels, densePixels)
    }

    func testStackedReadoutRendersStandaloneAndHandlesEmptyState() throws {
        let readout = MenuBarStackedReadoutView(frame: NSRect(x: 0, y: 0, width: 32, height: 22))
        readout.appearance = NSAppearance(named: .darkAqua)

        XCTAssertEqual(try renderMetrics(of: readout).peakLuminance, 0)

        readout.text = "60°\n1,000"
        XCTAssertGreaterThan(try renderMetrics(of: readout).peakLuminance, 0.7)
    }

    private struct RenderMetrics {
        let peakLuminance: CGFloat
        let peakAlpha: CGFloat
        let visiblePixels: Int
    }

    private func renderMetrics(of view: NSView) throws -> RenderMetrics {
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        var peakLuminance: CGFloat = 0
        var peakAlpha: CGFloat = 0
        var visiblePixels = 0
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let premultiplied = color.redComponent * color.alphaComponent
                if premultiplied > peakLuminance {
                    peakLuminance = premultiplied
                }
                if color.alphaComponent > peakAlpha {
                    peakAlpha = color.alphaComponent
                }
                if color.alphaComponent > 0.1 {
                    visiblePixels += 1
                }
            }
        }
        return RenderMetrics(
            peakLuminance: peakLuminance,
            peakAlpha: peakAlpha,
            visiblePixels: visiblePixels
        )
    }
}
