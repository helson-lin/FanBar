import FanBarShared
import Foundation
import XCTest
@testable import FanBar

@MainActor
final class MemoryPressureDeliveryTests: XCTestCase {
    private let gibibyte: UInt64 = 1_073_741_824
    private let persistedKeys = [
        MemoryPressureAlertSettings.notificationsEnabledKey,
        MemoryPressureAlertSettings.sensitivityKey,
        MemoryPressureAlertSettings.soundKey,
        FanBarLanguage.preferenceKey,
    ]
    private var savedValues: [String: Any] = [:]

    override func setUp() async throws {
        try await super.setUp()
        for key in persistedKeys {
            savedValues[key] = UserDefaults.standard.object(forKey: key)
        }
        UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
        UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.sensitivityKey)
        UserDefaults.standard.removeObject(forKey: MemoryPressureAlertSettings.soundKey)
    }

    override func tearDown() async throws {
        for key in persistedKeys {
            if let value = savedValues[key] {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        try await super.tearDown()
    }

    private func makeController(
        usage: @escaping () -> SystemUsage = { SystemUsage() },
        topApps: @escaping @Sendable () -> [TopMemoryApp] = { [] }
    ) -> FanController {
        FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { FakeFanReadingSource() },
            readUsage: usage,
            refreshInterval: nil,
            observeMemoryPressure: false,
            readTopMemoryApps: topApps
        )
    }

    private func makeCriticalUsage() -> SystemUsage {
        SystemUsage(
            memory: MemoryBreakdown(
                appBytes: 14 * gibibyte, cachedBytes: 0, compressedBytes: 1 * gibibyte,
                totalBytes: 16 * gibibyte, swapUsedBytes: 5 * gibibyte, pressureLevel: .critical
            )
        )
    }

    private func makeTopApp() -> TopMemoryApp {
        TopMemoryApp(
            id: "/Applications/Xcode.app",
            name: "Xcode",
            bundlePath: "/Applications/Xcode.app",
            bytes: 12 * gibibyte
        )
    }

    func testStaleAsyncNotificationIsCancelledOnDisable() async throws {
        UserDefaults.standard.set(true, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }

        let topApp = makeTopApp()
        var current = SystemUsage()
        let controller = makeController(
            usage: { current },
            topApps: {
                entered.signal()
                _ = release.wait(timeout: .now() + 5)
                return [topApp]
            }
        )

        current = makeCriticalUsage()
        controller.refresh()
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        controller.setMemoryPressureNotificationsEnabled(false)
        release.signal()
        controller.topAppsQueue.sync {}
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertFalse(controller.memoryPressureNotificationsEnabled)
        XCTAssertNil(controller.topMemoryAppForBanner)
    }

    func testStaleAsyncNotificationIsCancelledOnSleepAndPreservedAcrossDarkWake() async throws {
        UserDefaults.standard.set(true, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }

        let topApp = makeTopApp()
        var current = SystemUsage()
        let controller = makeController(
            usage: { current },
            topApps: {
                entered.signal()
                _ = release.wait(timeout: .now() + 5)
                return [topApp]
            }
        )

        current = makeCriticalUsage()
        controller.refresh()
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        controller.handleSystemPowerEvent(.willSleep)
        release.signal()
        controller.topAppsQueue.sync {}
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertNil(controller.memoryPressureAlertMonitor.alertedSeverity)
        XCTAssertNil(controller.topMemoryAppForBanner)

        // DarkWake must not disturb an active episode, while .willSleep resets it cleanly.
        let criticalUsage = makeCriticalUsage()
        let activeController = makeController(usage: { criticalUsage }, topApps: { [topApp] })
        XCTAssertEqual(activeController.criticalMemoryPressureAlert?.severity, .critical)
        XCTAssertEqual(activeController.memoryPressureAlertMonitor.alertedSeverity, .critical)
        activeController.handleSystemPowerEvent(.didWake(.dark))
        XCTAssertEqual(activeController.criticalMemoryPressureAlert?.severity, .critical)
        XCTAssertEqual(activeController.memoryPressureAlertMonitor.alertedSeverity, .critical)
        activeController.handleSystemPowerEvent(.willSleep)
        XCTAssertNil(activeController.memoryPressureAlertMonitor.alertedSeverity)
    }

    func testMissingNotificationCenterDoesNotConsumeSoundGate() {
        UserDefaults.standard.set("Tink", forKey: MemoryPressureAlertSettings.soundKey)
        UserDefaults.standard.set(true, forKey: MemoryPressureAlertSettings.notificationsEnabledKey)
        let topApp = makeTopApp()
        let criticalUsage = makeCriticalUsage()
        let controller = makeController(usage: { criticalUsage }, topApps: { [topApp] })
        XCTAssertEqual(controller.memoryPressureAlertSound, .system("Tink"))

        let deadline = Date().addingTimeInterval(2)
        while controller.topMemoryAppForBanner == nil, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(controller.topMemoryAppForBanner, topApp)
        XCTAssertTrue(controller.memoryPressureAlertSoundGate.allowsSound(at: Date()))
    }

    func testBannerTopMemoryThrottleHandlesBackwardClockJumps() {
        let base = Date(timeIntervalSince1970: 10_000)
        XCTAssertTrue(
            FanController.shouldRefreshBannerTopMemoryApp(
                force: true,
                lastRefresh: base,
                now: base.addingTimeInterval(1)
            )
        )
        XCTAssertTrue(
            FanController.shouldRefreshBannerTopMemoryApp(
                force: false,
                lastRefresh: nil,
                now: base
            )
        )
        XCTAssertFalse(
            FanController.shouldRefreshBannerTopMemoryApp(
                force: false,
                lastRefresh: base,
                now: base.addingTimeInterval(3)
            )
        )
        XCTAssertTrue(
            FanController.shouldRefreshBannerTopMemoryApp(
                force: false,
                lastRefresh: base,
                now: base.addingTimeInterval(4)
            )
        )
        XCTAssertTrue(
            FanController.shouldRefreshBannerTopMemoryApp(
                force: false,
                lastRefresh: base,
                now: base.addingTimeInterval(-2)
            )
        )
    }

    func testKernelPressureEventPreservesExistingCPUAndGPUUsage() {
        let rootDisk = DiskVolumeUsage(
            id: "/", name: "Macintosh HD", isInternal: true,
            usedBytes: 200 * gibibyte, totalBytes: 512 * gibibyte
        )
        var current = SystemUsage(
            cpuFraction: 0.55,
            memory: MemoryBreakdown(
                appBytes: 8 * gibibyte, cachedBytes: 0, compressedBytes: 0,
                totalBytes: 16 * gibibyte, swapUsedBytes: 0, pressureLevel: .normal
            ),
            gpuFraction: 0.30,
            disks: [rootDisk]
        )
        let controller = makeController(usage: { current })
        XCTAssertEqual(controller.usage.cpuFraction, 0.55)
        XCTAssertEqual(controller.usage.gpuFraction, 0.30)

        current = SystemUsage(
            cpuFraction: 0.10,
            memory: MemoryBreakdown(
                appBytes: 14 * gibibyte, cachedBytes: 0, compressedBytes: 0,
                totalBytes: 16 * gibibyte, swapUsedBytes: 0, pressureLevel: .normal
            ),
            gpuFraction: 0.05,
            disks: [rootDisk]
        )
        controller.handleKernelMemoryPressureEvent(.critical)
        XCTAssertEqual(controller.usage.cpuFraction, 0.55)
        XCTAssertEqual(controller.usage.gpuFraction, 0.30)
        XCTAssertEqual(controller.criticalMemoryPressureAlert?.severity, .critical)
    }
}
