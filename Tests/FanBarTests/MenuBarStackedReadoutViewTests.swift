import AppKit
import XCTest
@testable import FanBar

@MainActor
final class MenuBarStackedReadoutViewTests: XCTestCase {
    func testStackedReadoutDimsWhenStatusButtonDims() throws {
        let button = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 60, height: 22))
        button.appearance = NSAppearance(named: .darkAqua)

        let readout = MenuBarStackedReadoutView(frame: NSRect(x: 24, y: 0, width: 32, height: 22))
        readout.text = "60°\n1,000"
        button.addSubview(readout)

        XCTAssertNil(readout.hitTest(NSPoint(x: 4, y: 4)))

        let activePeak = try peakLuminance(of: readout)
        XCTAssertGreaterThan(activePeak, 0.7)

        button.appearsDisabled = true
        let dimmedPeak = try peakLuminance(of: readout)
        XCTAssertGreaterThan(dimmedPeak, 0.1)
        XCTAssertLessThan(dimmedPeak, activePeak * 0.6)
    }

    func testStackedReadoutRendersStandaloneAndHandlesEmptyState() throws {
        let readout = MenuBarStackedReadoutView(frame: NSRect(x: 0, y: 0, width: 32, height: 22))
        readout.appearance = NSAppearance(named: .darkAqua)

        XCTAssertEqual(try peakLuminance(of: readout), 0)

        readout.text = "60°\n1,000"
        XCTAssertGreaterThan(try peakLuminance(of: readout), 0.7)

        // Updating with the same text keeps the cached template without failing.
        readout.text = "60°\n1,000"
        readout.text = "62°\n1,200"
        XCTAssertGreaterThan(try peakLuminance(of: readout), 0.7)
    }

    private func peakLuminance(of view: NSView) throws -> CGFloat {
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        var peak: CGFloat = 0
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let premultiplied = color.redComponent * color.alphaComponent
                if premultiplied > peak {
                    peak = premultiplied
                }
            }
        }
        return peak
    }
}
