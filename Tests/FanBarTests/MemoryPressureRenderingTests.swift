import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

/// Renders light and dark PNG previews of the critical memory banner and settings
/// section when `FANBAR_MEMORY_PREVIEW_DIR` is set.
@MainActor
final class MemoryPressureRenderingTests: XCTestCase {
    private let gibibyte: UInt64 = 1_073_741_824
    private let persistedKeys = [
        MemoryPressureAlertSettings.notificationsEnabledKey,
        MemoryPressureAlertSettings.soundKey,
        FanBarLanguage.preferenceKey,
    ]
    private var savedValues: [String: Any] = [:]

    override func setUp() async throws {
        try await super.setUp()
        for key in persistedKeys {
            savedValues[key] = UserDefaults.standard.object(forKey: key)
        }
        FanMenu.visibleScreenHeight = { 4_000 }
    }

    override func tearDown() async throws {
        for key in persistedKeys {
            if let value = savedValues[key] {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        FanMenu.visibleScreenHeight = { NSScreen.main?.visibleFrame.height ?? 800 }
        try await super.tearDown()
    }

    func testRendersMemoryPressurePreviewsForReview() throws {
        guard let directory = ProcessInfo.processInfo.environment["FANBAR_MEMORY_PREVIEW_DIR"] else {
            throw XCTSkip("Set FANBAR_MEMORY_PREVIEW_DIR to write PNGs")
        }
        UserDefaults.standard.set(FanBarLanguage.chinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(true, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)

        let topApp = TopMemoryApp(
            id: "/Applications/Google Chrome.app", name: "Google Chrome",
            bundlePath: "/Applications/Google Chrome.app", bytes: UInt64(11.4 * Double(gibibyte))
        )
        let usage = previewCriticalUsage()
        let controller = FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { FakeFanReadingSource() },
            readUsage: { usage },
            refreshInterval: nil,
            observeMemoryPressure: false,
            readTopMemoryApps: { [topApp] }
        )
        controller.setMemoryPressureAlertSound(.system("Glass"))
        controller.setPanelVisible(true)
        let deadline = Date().addingTimeInterval(2)
        while controller.topMemoryAppForBanner == nil, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }

        let outputURL = URL(fileURLWithPath: directory)
        for scheme in [ColorScheme.light, .dark] {
            let suffix = scheme == .dark ? "dark" : "light"
            try writePreview(
                FanMenu(controller: controller).environment(\.colorScheme, scheme),
                width: FanMenu.panelWidth,
                scheme: scheme,
                to: outputURL.appendingPathComponent("panel-memory-critical-\(suffix).png")
            )
            let settingsView = MemoryPressureAlertSettingsSection(controller: controller)
                .padding(20)
                .frame(width: SettingsChrome.contentWidth, alignment: .topLeading)
                .background(Color(NSColor.windowBackgroundColor))
                .environment(\.colorScheme, scheme)
            try writePreview(
                settingsView,
                width: SettingsChrome.contentWidth,
                scheme: scheme,
                to: outputURL.appendingPathComponent("settings-memory-alert-\(suffix).png")
            )
        }
    }

    private func previewCriticalUsage() -> SystemUsage {
        SystemUsage(
            cpuFraction: 0.46,
            cpuCoreFractions: [0.65, 0.52, 0.48, 0.40, 0.55, 0.38, 0.30, 0.25, 0.20, 0.18],
            cpuCoreKinds: Array(repeating: .performance, count: 6) + Array(repeating: .efficiency, count: 4),
            cpuCoreCount: 10,
            memory: MemoryBreakdown(
                appBytes: UInt64(11.8 * Double(gibibyte)),
                cachedBytes: UInt64(1.1 * Double(gibibyte)),
                compressedBytes: UInt64(2.9 * Double(gibibyte)),
                totalBytes: 16 * gibibyte,
                swapUsedBytes: UInt64(9.2 * Double(gibibyte)),
                pressureLevel: .critical
            ),
            gpuFraction: 0.18,
            gpuCoreCount: 16,
            gpuMemoryInUseBytes: UInt64(1.4 * Double(gibibyte)),
            disks: [
                DiskVolumeUsage(
                    id: "/", name: "Macintosh HD", isInternal: true,
                    usedBytes: UInt64(508.2 * Double(gibibyte)), totalBytes: 512 * gibibyte
                ),
            ]
        )
    }

    private func writePreview<Content: View>(
        _ view: Content,
        width: CGFloat,
        scheme: ColorScheme,
        to url: URL
    ) throws {
        let host = NSHostingView(rootView: view.transaction { $0.disablesAnimations = true })
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: 900),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = host
        host.frame = NSRect(x: 0, y: 0, width: width, height: 900)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        host.layoutSubtreeIfNeeded()
        let height = ceil(host.fittingSize.height)
        window.setContentSize(NSSize(width: width, height: height))
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        host.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: url)
        window.contentView = nil
    }
}
