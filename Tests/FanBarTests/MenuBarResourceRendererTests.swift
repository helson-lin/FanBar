import AppKit
import XCTest
@testable import FanBar

@MainActor
final class MenuBarResourceRendererTests: XCTestCase {
    func testSparklinePointsHandleEmptySingleSampleNonFiniteAndBounds() {
        let rect = NSRect(x: 0, y: 0, width: 26, height: 15)

        XCTAssertTrue(MenuBarResourceRenderer.sparklinePoints(for: [], in: rect).isEmpty)
        XCTAssertTrue(MenuBarResourceRenderer.sparklinePoints(for: [.nan, .infinity, -.infinity], in: rect).isEmpty)

        // Single valid sample produces one finite point without dividing by zero.
        let single = MenuBarResourceRenderer.sparklinePoints(for: [0.5], in: rect)
        XCTAssertEqual(single.count, 1)
        XCTAssertTrue(single[0].x.isFinite && single[0].y.isFinite)
        XCTAssertTrue(rect.contains(single[0]))

        // Out-of-range and non-finite values are clamped / skipped cleanly.
        let multi = MenuBarResourceRenderer.sparklinePoints(for: [.nan, -0.5, 0.5, 1.8], in: rect)
        XCTAssertEqual(multi.count, 3)
        XCTAssertEqual(multi[0].x, rect.minX, accuracy: 0.01)
        XCTAssertEqual(multi[2].x, rect.maxX, accuracy: 0.01)
        XCTAssertGreaterThan(multi[0].y, multi[1].y)
        XCTAssertGreaterThan(multi[1].y, multi[2].y)
        for point in multi {
            XCTAssertTrue(point.x.isFinite && point.y.isFinite)
            XCTAssertGreaterThanOrEqual(point.y, rect.minY)
            XCTAssertLessThanOrEqual(point.y, rect.maxY)
        }
    }

    func testRenderResourceImageProducesVisibleTemplatesForEveryResourceAndStyle() throws {
        var usage = SystemUsage()
        usage.cpuFraction = 0.42
        usage.gpuFraction = 0.18
        usage.memory = MemoryBreakdown(
            appBytes: 68,
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: 100,
            swapUsedBytes: nil
        )
        let snapshot = MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: 32),
            cpuHistory: [0.2, 0.35, 0.42],
            memoryHistory: [0.68],
            gpuHistory: [],
            powerHistory: [0.4, 0.55, 0.64]
        )

        for resource in MenuBarResource.allCases {
            // Verify template icon itself renders non-empty pixels (including the new Power bolt).
            let iconImage = resource.icon
            XCTAssertTrue(iconImage.isTemplate)
            XCTAssertEqual(iconImage.size, NSSize(width: 14, height: 14))
            XCTAssertGreaterThan(try visiblePixelCount(of: iconImage), 0, "Icon missing ink for \(resource)")

            for style in MenuBarResourceStyle.allCases {
                let content = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: style)
                let fixed = MenuBarResourceRenderer.renderResourceImage(content, fixedSlotWidth: true)
                XCTAssertTrue(fixed.isTemplate)
                XCTAssertEqual(fixed.size.height, MenuBarResourceRenderer.canvasHeight)
                XCTAssertEqual(fixed.size.width, MenuBarResourceRenderer.slotWidth(for: resource, style: style))
                XCTAssertGreaterThan(
                    try visiblePixelCount(of: fixed),
                    0,
                    "No pixels drawn for \(resource) in \(style)"
                )

                let intrinsic = MenuBarResourceRenderer.renderResourceImage(content, fixedSlotWidth: false)
                XCTAssertTrue(intrinsic.isTemplate)
                XCTAssertGreaterThan(intrinsic.size.width, 0)
                XCTAssertGreaterThan(try visiblePixelCount(of: intrinsic), 0)
            }
        }
    }

    func testStandaloneMergedStripTintsIconStyleTemplatesInDarkAppearance() throws {
        let suite = try XCTUnwrap(UserDefaults(suiteName: "MenuBarResourceRendererTests.\(UUID().uuidString)"))
        suite.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        suite.set(MenuBarResourceStyle.icon.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        var usage = SystemUsage()
        usage.cpuFraction = 0.42
        let snapshot = MenuBarResourceSnapshot(usage: usage)
        let composition = MenuBarStatusComposition.make(style: .none, displayMode: .iconOnly, reading: nil)
        let state = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: snapshot,
            preferences: MenuBarResourcePreferences(defaults: suite)
        ))

        let standalone = MenuBarMergedStripView(frame: NSRect(x: 0, y: 0, width: state.tailWidth, height: 22))
        standalone.appearance = NSAppearance(named: .darkAqua)
        standalone.state = state

        let rep = try XCTUnwrap(standalone.bitmapImageRepForCachingDisplay(in: standalone.bounds))
        standalone.cacheDisplay(in: standalone.bounds, to: rep)
        let scaleX = CGFloat(rep.pixelsWide) / max(standalone.bounds.width, 1)
        let iconMaxPixelX = min(Int(floor(MenuBarResourceRenderer.iconSide * scaleX)), rep.pixelsWide)
        var iconPeakLuminance: CGFloat = 0
        for y in 0..<rep.pixelsHigh {
            for x in 0..<iconMaxPixelX {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                iconPeakLuminance = max(iconPeakLuminance, color.redComponent * color.alphaComponent)
            }
        }
        XCTAssertGreaterThan(iconPeakLuminance, 0.7, "Standalone fallback must tint .icon template glyphs with ink")
    }

    private func visiblePixelCount(of image: NSImage) throws -> Int {
        let width = max(Int(ceil(image.size.width * 2)), 2)
        let height = max(Int(ceil(image.size.height * 2)), 2)
        let rep = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        rep.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSGraphicsContext.restoreGraphicsState()

        var count = 0
        for y in 0..<height {
            for x in 0..<width where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.05 {
                count += 1
            }
        }
        return count
    }
}
