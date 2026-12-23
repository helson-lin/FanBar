import AppKit
import FanBarShared
import SwiftUI

/// Creating an NSStatusItem asks AppKit/SkyLight for the process's WindowServer
/// connection. When FanBar is auto-launched as a login item, launchd can start
/// it before that connection exists yet, so `+[NSStatusItem
/// _registerNotificationHandlersIfNeeded]` aborts inside `CGSConnectionByID`.
/// `App.init()` runs before AppKit's own launch sequence finishes, so the
/// status item must wait for `applicationDidFinishLaunching`, where the
/// connection is guaranteed to be live.
@MainActor
final class FanBarAppDelegate: NSObject, NSApplicationDelegate {
    static var pendingController: FanController?
    private var controller: FanController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppIconPreferences.applyAtLaunch()
        guard let controller = Self.pendingController else { return }
        Self.pendingController = nil
        self.controller = controller
        LegacyStatusItemController.shared.install(controller: controller)
        CLIServer.shared.start(controller: controller)
        RaycastScriptsInstaller.shared.syncIfSetUp()
        controller.beginStartupPresetApplication()
        // Optional local launch convenience; appearance always follows macOS.
        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                LegacyStatusItemController.shared.showPopover()
            }
        }
        RuntimeDiagnostics.shared.record(.app, .menuReady, .succeeded)
        switch MenuBarIconVisibility.launchPresentation(
            hasCompletedOnboarding: OnboardingPreferences.hasCompleted,
            isEnabled: MenuBarIconVisibility.isEnabled()
        ) {
        case .onboarding:
            DispatchQueue.main.async {
                OnboardingWindowPresenter.shared.show(controller: controller)
            }
        case .settings:
            // No menu bar item is left to reopen from, so a cold launch
            // (login item, Sparkle relaunch) surfaces Settings directly.
            DispatchQueue.main.async {
                SettingsWindowPresenter.shared.show(controller: controller)
            }
        case .none:
            break
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        CLIServer.shared.stop()
        RuntimeDiagnostics.shared.record(.app, .shutdown, .succeeded)
    }

    /// The only SwiftUI scene is an empty `Settings` placeholder. Opening the
    /// app again from Finder, Launchpad or Spotlight sends a reopen event, and
    /// SwiftUI's default handling presents that placeholder as a blank
    /// "FanBar Settings" window. Show the real AppKit settings window instead.
    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        if let controller {
            SettingsWindowPresenter.shared.show(controller: controller)
        }
        return false
    }
}

/// SwiftUI requires at least one scene, but FanBar presents its real settings
/// through `SettingsWindowPresenter`. Recent macOS releases open a lone
/// `Settings` scene at launch; the window stays behind other apps until the
/// status item activates FanBar, and then appears as a blank "FanBar Settings"
/// window. The placeholder removes its own window as soon as it is attached.
private struct SettingsScenePlaceholder: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        WindowDismissingView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowDismissingView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.orderOut(nil)
            // Closing while SwiftUI is still attaching the hierarchy is unsafe.
            DispatchQueue.main.async { [weak window] in
                window?.close()
            }
        }
    }
}

@main
struct FanBarApp: App {
    @NSApplicationDelegateAdaptor(FanBarAppDelegate.self) private var appDelegate
    @StateObject private var controller: FanController

    init() {
        if CommandLine.arguments.contains("--register-helper") {
            Self.registerHelperAndExit()
        }
        if CommandLine.arguments.contains("--unregister-helper") {
            Self.unregisterHelperAndExit()
        }
        if CommandLine.arguments.contains("--smoke-test") {
            Self.runSmokeTestAndExit()
        }
        if CommandLine.arguments.contains("--telemetry-test") {
            Self.runTelemetryTestAndExit()
        }
        if CommandLine.arguments.contains("--automatic-restore-smoke-test") {
            Self.runAutomaticRestoreSmokeTestAndExit()
        }
        if CommandLine.arguments.contains("--temperature-curve-smoke-test") {
            Self.runTemperatureCurveSmokeTestAndExit()
        }
        RuntimeDiagnostics.shared.beginLaunch()
        // Keep Sparkle alive for the full LSUIElement app lifetime. Diagnostic
        // command-line modes exit above and never start network update checks.
        // Before the first update check and before onboarding can mark completion.
        UsageStatistics.shared.recordCohortIfNeeded(onboardingCompleted: OnboardingPreferences.hasCompleted)
        SoftwareUpdateController.shared.start()
        let controller = FanController()
        RuntimeDiagnostics.shared.record(.app, .controllerReady, .succeeded)
        _controller = StateObject(wrappedValue: controller)
        FanBarAppDelegate.pendingController = controller
        if CommandLine.arguments.contains("--settings-window-smoke-test") {
            Self.runSettingsWindowSmokeTest(controller: controller)
        }
        if CommandLine.arguments.contains("--settings-render-test") {
            Self.runSettingsRenderTest(controller: controller)
        }
    }

    var body: some Scene {
        Settings {
            SettingsScenePlaceholder()
        }
        .commands {
            // Route ⌘, to the real settings window rather than the placeholder scene.
            CommandGroup(replacing: .appSettings) {
                Button(fanBarText("设置…", "Settings…")) {
                    SettingsWindowPresenter.shared.show(controller: controller)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }

    /// Renders the full settings window to PNG files (light and dark) so title-
    /// bar navigation and content can be verified without screen-recording permission. Schedules
    /// the capture and lets the app finish launching normally — parking the
    /// main thread in dispatchMain() would drain the main queue on a worker
    /// thread, where AppKit window work crashes.
    private static func runSettingsRenderTest(controller: FanController) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let window = SettingsWindowPresenter.shared.show(controller: controller)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                guard let contentView = window.contentView,
                      let snapshotView = contentView.superview else {
                    print("settings-render-test=no-content-view")
                    exit(EXIT_FAILURE)
                }
                let appearances: [(String, NSAppearance?)] = [
                    ("light", NSAppearance(named: .aqua)),
                    ("dark", NSAppearance(named: .darkAqua))
                ]
                for (name, appearance) in appearances {
                    window.appearance = appearance
                    snapshotView.layoutSubtreeIfNeeded()
                    guard let bitmap = snapshotView.bitmapImageRepForCachingDisplay(
                        in: snapshotView.bounds
                    ) else { continue }
                    snapshotView.cacheDisplay(in: snapshotView.bounds, to: bitmap)
                    guard let data = bitmap.representation(using: .png, properties: [:])
                    else { continue }
                    do {
                        try data.write(
                            to: URL(fileURLWithPath: "/tmp/fanbar-settings-\(name).png")
                        )
                        print("settings-render-\(name)=\(data.count) bytes")
                    } catch {
                        print("settings-render-\(name)-error=\(error.localizedDescription)")
                    }
                }
                print("settings-render-test=done")
                SettingsWindowPresenter.shared.close()
                exit(EXIT_SUCCESS)
            }
        }
    }

    /// Ensures the LSUIElement app can activate and present a key settings window.
    private static func runSettingsWindowSmokeTest(controller: FanController) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let window = SettingsWindowPresenter.shared.show(controller: controller)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                let pointer = NSEvent.mouseLocation
                let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) }
                    ?? NSScreen.main
                let centered = screen.map {
                    abs(window.frame.midX - $0.visibleFrame.midX) < 2
                        && abs(window.frame.midY - $0.visibleFrame.midY) < 2
                } ?? false
                let passed = window.isVisible
                    && window.isKeyWindow
                    && NSApplication.shared.isActive
                    && centered
                print("settings-window-visible=\(window.isVisible)")
                print("settings-window-key=\(window.isKeyWindow)")
                print("application-active=\(NSApplication.shared.isActive)")
                print("settings-window-centered=\(centered)")
                print("settings-window-center=\(window.frame.midX),\(window.frame.midY)")
                if let visibleFrame = screen?.visibleFrame {
                    print("settings-screen-center=\(visibleFrame.midX),\(visibleFrame.midY)")
                    print("settings-window-frame=\(NSStringFromRect(window.frame))")
                    print("settings-visible-frame=\(NSStringFromRect(visibleFrame))")
                }
                SettingsWindowPresenter.shared.close()
                exit(passed ? EXIT_SUCCESS : EXIT_FAILURE)
            }
        }
    }

    /// A deterministic installer entry point for managed/local deployment.
    private static func registerHelperAndExit() -> Never {
        let service = FanBarServiceManager()
        do {
            try service.register()
            switch service.status {
            case .enabled:
                print("helper-status=enabled")
                exit(EXIT_SUCCESS)
            case .requiresApproval:
                print("helper-status=requires-approval")
                service.openSettings()
                exit(2)
            case .notRegistered:
                print("helper-status=not-registered")
                exit(3)
            case .unavailable:
                print("helper-status=unknown")
                exit(5)
            }
        } catch {
            print("helper-register-error=\(error.localizedDescription)")
            exit(1)
        }
    }

    /// Cleanly removes a managed daemon before replacing it with a newer bundle version.
    private static func unregisterHelperAndExit() -> Never {
        let service = FanBarServiceManager()
        Task {
            do {
                try await service.unregister()
                print("helper-unregister=success")
                exit(EXIT_SUCCESS)
            } catch {
                print("helper-unregister-error=\(error.localizedDescription)")
                exit(EXIT_FAILURE)
            }
        }
        dispatchMain()
    }

    /// Exercises the exact signed XPC path used by the menu, then always restores auto.
    private static func runSmokeTestAndExit() -> Never {
        Task.detached {
            let client = HelperClient()
            do {
                let before = try await client.fans()
                client.setExpectedFanCount(before.count)
                print("before=\(before.map(\.currentRPM))")
                let writeStart = Date()
                try await client.setAllFans(rpm: 3500)
                print(String(format: "set-all-fans-seconds=%.2f", Date().timeIntervalSince(writeStart)))
                try await Task.sleep(nanoseconds: 5_000_000_000)
                let afterFixed = try await client.fans()
                print("after-fixed=\(afterFixed.map(\.currentRPM))")
                for preset in FanCoolingPreset.allCases {
                    try await client.setCoolingPreset(preset)
                    try await Task.sleep(nanoseconds: 3_000_000_000)
                    let readings = try await client.fans()
                    let targets = readings.map {
                        Int((Float($0.maximumRPM) * preset.maximumFraction).rounded())
                    }
                    print("preset-\(preset.rawValue)-actual=\(readings.map(\.currentRPM))")
                    print("preset-\(preset.rawValue)-targets=\(targets)")
                }
                try await client.restoreAutomatic()
                print("restore-auto=success")
                exit(EXIT_SUCCESS)
            } catch {
                try? await client.restoreAutomatic()
                print("smoke-test-error=\(error.localizedDescription)")
                exit(1)
            }
        }
        dispatchMain()
    }

    /// Read-only diagnostic used to verify sensor discovery on the current Mac.
    private static func runTelemetryTestAndExit() -> Never {
        do {
            let client = try SMCClient()
            let fans = try client.fans()
            let thermal = client.thermalReading()
            print("fans=\(fans.map(\.currentRPM))")
            print("cpu-celsius=\(thermal.cpuCelsius.map { String(format: "%.1f", $0) } ?? "unavailable")")
            print("gpu-celsius=\(thermal.gpuCelsius.map { String(format: "%.1f", $0) } ?? "unavailable")")
            print("ssd-celsius=\(thermal.ssdCelsius.map { String(format: "%.1f", $0) } ?? "unavailable")")
            print("battery-celsius=\(thermal.batteryCelsius.map { String(format: "%.1f", $0) } ?? "unavailable")")
            exit(EXIT_SUCCESS)
        } catch {
            print("telemetry-test-error=\(error.localizedDescription)")
            exit(EXIT_FAILURE)
        }
    }

    /// Verifies the real controller timer path with a short test-only deadline.
    private static func runAutomaticRestoreSmokeTestAndExit() -> Never {
        Task { @MainActor in
            let controller = FanController(automaticRestoreTestInterval: 3, fixedRPMDefaults: FixedRPMPreference.smokeTestDefaults())
            controller.setFixedRPM(3_500)

            let fixedDeadline = Date().addingTimeInterval(10)
            while controller.isBusy, Date() < fixedDeadline {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard controller.mode == .fixed(3_500),
                  controller.automaticRestoreDeadline != nil
            else {
                print("automatic-restore-test=failed-to-enter-fixed")
                exit(EXIT_FAILURE)
            }

            let restoreDeadline = Date().addingTimeInterval(10)
            while controller.mode != .automatic, Date() < restoreDeadline {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard controller.mode == .automatic else {
                try? await HelperClient().restoreAutomatic()
                print("automatic-restore-test=timeout")
                print("mode=\(controller.mode)")
                print("busy=\(controller.isBusy)")
                print("message=\(controller.message)")
                print("deadline=\(controller.automaticRestoreDeadline?.description ?? "none")")
                exit(EXIT_FAILURE)
            }

            let readings = try? await HelperClient().fans()
            print("automatic-restore-test=success")
            print("after-restore=\(readings?.map(\.currentRPM) ?? [])")
            exit(EXIT_SUCCESS)
        }
        dispatchMain()
    }

    /// Exercises interpolation plus the complete curve enable/disable controller path.
    // swiftlint:disable:next function_body_length
    private static func runTemperatureCurveSmokeTestAndExit() -> Never {
        Task { @MainActor in
            let curve = FanCoolingPreset.balanced.factoryCurve
            // Idle through the first knee, then a smooth rise that still hits later anchors.
            guard abs(curve.fraction(at: 40) - 0) < 0.001,
                  abs(curve.fraction(at: 41) - 0) < 0.001,
                  abs(curve.fraction(at: 50) - 0.30) < 0.02,
                  curve.fraction(at: 41) <= curve.fraction(at: 55),
                  curve.fraction(at: 55) <= curve.fraction(at: 80) else {
                print("temperature-curve-test=interpolation-failed")
                print(String(format: "f40=%.3f f50=%.3f f88=%.3f", curve.fraction(at: 40), curve.fraction(at: 50), curve.fraction(at: 88)))
                exit(EXIT_FAILURE)
            }

            // Sanitization must preserve a usable curve, allow 0%, and
            // never wipe user points back to the built-in default.
            let invalid = FanCurveProfile(
                sensor: .cpu,
                points: [
                    FanCurvePoint(celsius: 90, fraction: -0.10),
                    FanCurvePoint(celsius: 90, fraction: 0.20)
                ],
                hysteresisCelsius: 9,
                maxFractionStepPerUpdate: 0.5
            )
            let sanitized = invalid.sanitized()
            let factoryCelsius = FanCoolingPreset.balanced.factoryCurve.points.map(\.celsius)
            guard sanitized.points.count >= FanCurveProfile.minimumPointCount,
                  sanitized.points.allSatisfy({
                      $0.fraction >= FanCurveProfile.minimumFraction
                          && $0.fraction <= FanCurveProfile.maximumFraction
                  }),
                  sanitized.points.map(\.celsius) != factoryCelsius,
                  zip(sanitized.points, sanitized.points.dropFirst()).allSatisfy({
                      $0.celsius < $1.celsius
                  }),
                  sanitized.hysteresisCelsius == FanCurveProfile.maximumHysteresisCelsius,
                  abs(sanitized.maxFractionStepPerUpdate - FanCurveProfile.maximumFractionStep) < 0.001 else {
                print("temperature-curve-test=sanitize-failed")
                exit(EXIT_FAILURE)
            }

            // Legacy profile JSON without smoothing keys must still decode.
            let legacyJSON = """
            {"sensor":"maxChip","points":[{"id":"00000000-0000-0000-0000-000000000001","celsius":45,"fraction":0.35},{"id":"00000000-0000-0000-0000-000000000002","celsius":85,"fraction":1.0}]}
            """.data(using: .utf8)!
            guard let legacy = try? JSONDecoder().decode(FanCurveProfile.self, from: legacyJSON),
                  abs(legacy.hysteresisCelsius - FanCurveProfile.defaultHysteresisCelsius) < 0.01,
                  abs(legacy.maxFractionStepPerUpdate - FanCurveProfile.defaultFractionStep) < 0.001 else {
                print("temperature-curve-test=legacy-decode-failed")
                exit(EXIT_FAILURE)
            }

            let controller = FanController()
            controller.setTemperatureCurveEnabled(true)
            let enableDeadline = Date().addingTimeInterval(15)
            while controller.isBusy, Date() < enableDeadline {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            let hasExpectedRestoreState = controller.automaticRestoreDuration == .never
                ? controller.automaticRestoreDeadline == nil
                : controller.automaticRestoreDeadline != nil
            guard controller.mode == .temperatureCurve,
                  let temperature = controller.curveTemperatureCelsius,
                  let fraction = controller.curveOutputFraction,
                  hasExpectedRestoreState else {
                try? await HelperClient().restoreAutomatic()
                print("temperature-curve-test=enable-failed")
                print("message=\(controller.message)")
                exit(EXIT_FAILURE)
            }

            let readings = try? await HelperClient().fans()
            print(String(format: "curve-temperature=%.1f", temperature))
            print(String(format: "curve-output=%.1f%%", fraction * 100))
            print("curve-fans=\(readings?.map(\.currentRPM) ?? [])")

            controller.setTemperatureCurveEnabled(false)
            let disableDeadline = Date().addingTimeInterval(15)
            while controller.isBusy, Date() < disableDeadline {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard controller.mode == .automatic else {
                try? await HelperClient().restoreAutomatic()
                print("temperature-curve-test=disable-failed")
                exit(EXIT_FAILURE)
            }
            print("temperature-curve-test=success")
            print("restore-auto=success")
            exit(EXIT_SUCCESS)
        }
        dispatchMain()
    }
}
