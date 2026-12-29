import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

/// What must survive, or follow, a redraw of the parent view.
@MainActor
final class ViewRedrawTests: XCTestCase {
    private struct TimedRow: View {
        let redraw: Int
        let onFire: () -> Void

        var body: some View {
            Text("\(redraw)").onTimer(every: 0.2) { _ in onFire() }
        }
    }

    func testATimerSlowerThanTheRedrawsStillFires() {
        var fired = 0
        let host = NSHostingView(rootView: TimedRow(redraw: 0) { fired += 1 })
        let window = show(host, size: CGSize(width: 80, height: 40))
        defer { window.orderOut(nil) }
        fired = 0 // Only what fires between redraws counts.

        for redraw in 1...40 where fired < 2 {
            host.rootView = TimedRow(redraw: redraw) { fired += 1 }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertGreaterThanOrEqual(fired, 2)
    }

    /// The editor keeps one canvas while its preset is edited, so the canvas has to follow the new points itself.
    func testTheCurveCanvasFollowsEditedPointsWithoutBeingRebuilt() throws {
        let cool = FanCurvePoint(celsius: 40, fraction: 0.3)
        let hot = FanCurvePoint(celsius: 84, fraction: 0.8)
        let edited = FanCurvePoint(id: hot.id, celsius: 70, fraction: 0.5)
        let host = NSHostingView(rootView: canvas([cool, hot]))
        let window = show(host, size: CGSize(width: 420, height: 204))
        defer { window.orderOut(nil) }
        let original = try picture(of: host)
        XCTAssertEqual(try picture(of: host), original, "the drawing must be stable to be compared")

        host.rootView = canvas([cool, edited])
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertNotEqual(try picture(of: host), original)
    }

    private func canvas(_ points: [FanCurvePoint]) -> FanCurveCanvas {
        FanCurveCanvas(
            profile: FanCurveProfile(sensor: .maxChip, points: points),
            selectedPointID: .constant(nil),
            onPointChange: { _, _, _ in }
        )
    }

    private func show(_ view: NSView, size: CGSize) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.orderFront(nil)
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        return window
    }

    private func picture(of view: NSView) throws -> Data {
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return try XCTUnwrap(bitmap.tiffRepresentation)
    }
}
