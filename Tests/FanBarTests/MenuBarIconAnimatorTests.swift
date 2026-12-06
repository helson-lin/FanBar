import AppKit
import XCTest
@testable import FanBar

@MainActor
final class MenuBarIconAnimatorTests: XCTestCase {
    /// Reduce Motion is fixed off so the host's accessibility settings,
    /// such as a CI runner's, cannot skip these tests. Without a rotor the
    /// animator swaps frames, as on Intel Macs.
    private func makeAnimator(reduceMotion: Bool = false) -> (MenuBarIconAnimator, NSButton) {
        (MenuBarIconAnimator(reduceMotion: { reduceMotion }, rotor: nil), NSButton())
    }

    private func runMainLoop(for seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    /// Regression: a steady reading used to spin only for a short burst and
    /// then leave the icon still while the fans kept running.
    func testSteadyRunningFansKeepSpinningPastBurst() {
        let (animator, button) = makeAnimator()
        let wait = MenuBarIconAnimator.burstDuration + 1.5
        var elapsed = 0.0
        while elapsed < wait {
            animator.update(rpm: 1_850, on: button, style: .defaultStyle, isManual: false)
            runMainLoop(for: 0.5)
            elapsed += 0.5
        }
        XCTAssertTrue(animator.isAnimating)
        animator.stop()
    }

    func testFirstRunningReadingStartsSpinning() {
        let (animator, button) = makeAnimator()
        animator.update(rpm: 1_850, on: button, style: .defaultStyle, isManual: false)
        XCTAssertTrue(animator.isAnimating)
        animator.stop()
    }

    func testNoneDoesNotSpinOrFlash() {
        let (animator, button) = makeAnimator()
        animator.update(rpm: 1_850, on: button, style: .fan, isManual: false)
        XCTAssertTrue(animator.isAnimating)

        animator.update(rpm: 1_850, on: button, style: .none, isManual: true)
        XCTAssertFalse(animator.isAnimating)
        animator.playSwitchBurst()
        animator.flashFailure()
        XCTAssertFalse(animator.isAnimating)
    }

    func testStoppedFansStayStill() {
        let (animator, button) = makeAnimator()
        animator.update(rpm: 0, on: button, style: .defaultStyle, isManual: false)
        XCTAssertFalse(animator.isAnimating)
    }

    func testStoppingFansCoastToRestAndRunningFansResume() {
        let (animator, button) = makeAnimator()
        animator.update(rpm: 1_850, on: button, style: .defaultStyle, isManual: false)
        animator.update(rpm: 0, on: button, style: .defaultStyle, isManual: false)
        runMainLoop(for: 2)
        XCTAssertFalse(animator.isAnimating)

        animator.update(rpm: 1_850, on: button, style: .defaultStyle, isManual: false)
        XCTAssertTrue(animator.isAnimating)
        animator.stop()
    }

    func testReduceMotionKeepsRunningFansStill() {
        let (animator, button) = makeAnimator(reduceMotion: true)
        animator.update(rpm: 1_850, on: button, style: .defaultStyle, isManual: false)
        XCTAssertFalse(animator.isAnimating)
        animator.playSwitchBurst()
        XCTAssertFalse(animator.isAnimating)
    }

    func testNonePresentationClearsTheExistingIcon() {
        let (animator, button) = makeAnimator(reduceMotion: true)
        button.image = NSImage(size: NSSize(width: 20, height: 20))

        MenuBarIconUpdate.apply(
            .init(
                style: .none,
                showsGlyph: false,
                switchFeedbackEnabled: true,
                rpm: 1_850,
                isManual: false
            ),
            animator: animator,
            on: button,
            stillIcon: { XCTFail("None must not ask for a glyph"); return NSImage() }
        )

        XCTAssertNil(button.image)
        XCTAssertFalse(animator.isAnimating)
    }

    func testDisabledFeedbackRestoresTheStillIcon() {
        let (animator, button) = makeAnimator(reduceMotion: false)
        let still = MenuBarIconAnimator.staticIcon(style: .outline, isManual: true)

        MenuBarIconUpdate.apply(
            .init(
                style: .outline,
                showsGlyph: true,
                switchFeedbackEnabled: false,
                rpm: 1_850,
                isManual: true
            ),
            animator: animator,
            on: button,
            stillIcon: { still }
        )

        XCTAssertTrue(button.image === still)
        XCTAssertFalse(animator.isAnimating)
    }

    func testEnabledFeedbackWithoutMotionUsesTheStillIcon() {
        let (animator, button) = makeAnimator(reduceMotion: false)
        let still = MenuBarIconAnimator.staticIcon(style: .fan, isManual: false)

        MenuBarIconUpdate.apply(
            .init(
                style: .fan,
                showsGlyph: true,
                switchFeedbackEnabled: true,
                rpm: 0,
                isManual: false
            ),
            animator: animator,
            on: button,
            stillIcon: { still }
        )

        XCTAssertTrue(button.image === still)
        XCTAssertFalse(animator.isAnimating)
    }

    /// A switch spins the icon even with the fans stopped, then it coasts
    /// to rest once the burst ends.
    func testSwitchBurstWithStoppedFansCoastsToRest() {
        let (animator, button) = makeAnimator()
        animator.update(rpm: 0, on: button, style: .defaultStyle, isManual: false)
        animator.playSwitchBurst()
        XCTAssertTrue(animator.isAnimating)
        runMainLoop(for: MenuBarIconAnimator.burstDuration + 1.5)
        XCTAssertFalse(animator.isAnimating)
    }

    func testSpeedFollowsTheFansUpToTheFrameRateCap() {
        let cap = MenuBarIconAnimator.frameQuantum * MenuBarIconAnimator.maximumFramesPerSecond
        XCTAssertEqual(cap, 120)
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 0, capped: true), 0)
        // Slow fans still visibly turn.
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 600, capped: true), 0.18 * 360, accuracy: 1e-9)
        XCTAssertLessThan(
            MenuBarIconAnimator.perceptualVelocity(forRPM: 1_000, capped: true),
            MenuBarIconAnimator.perceptualVelocity(forRPM: 1_600, capped: true)
        )
        // Above the cap, faster fans cost no more frames.
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 3_000, capped: true), cap)
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 6_000, capped: true), cap)
        // The rotor swaps nothing, so it keeps following faster fans.
        XCTAssertGreaterThan(MenuBarIconAnimator.perceptualVelocity(forRPM: 3_000, capped: false), cap)
    }

    /// Issue #194: across a laptop fan's range the rotor speed used to change
    /// too little to see; 1,000 RPM now takes 2.6 s a turn and 2,000 RPM 1.3 s.
    func testRotorSpeedMakesFanRampVisible() {
        func secondsPerTurn(_ rpm: Double) -> Double {
            360 / MenuBarIconAnimator.perceptualVelocity(forRPM: rpm, capped: false)
        }
        XCTAssertEqual(secondsPerTurn(1_000), 2.6, accuracy: 1e-9)
        XCTAssertEqual(secondsPerTurn(2_000), 1.3, accuracy: 1e-9)
        XCTAssertLessThan(secondsPerTurn(3_000), secondsPerTurn(2_000))
        XCTAssertLessThan(secondsPerTurn(5_000), secondsPerTurn(3_000))
        // Slow fans still visibly turn; stopped ones do not.
        XCTAssertEqual(secondsPerTurn(200), 1 / 0.18, accuracy: 1e-9)
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 0, capped: false), 0)
        // The ceiling keeps a blade's step per 60 Hz frame under half the
        // 60° blade spacing, so very fast fans never strobe.
        let ceiling = MenuBarIconAnimator.maximumRotorTurnsPerSecond * 360
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 5_200, capped: false), ceiling, accuracy: 1e-9)
        XCTAssertEqual(MenuBarIconAnimator.perceptualVelocity(forRPM: 9_000, capped: false), ceiling)
        XCTAssertLessThan(ceiling / 60, 30)
    }

    /// Each frame swap re-snapshots the status item on every menu bar, so the
    /// swap rate is what costs CPU. Uncapped, 4,900 RPM swapped 10 frames a second.
    func testFastFansSwapAtMostFourFramesASecond() {
        let (animator, button) = makeAnimator()
        animator.update(rpm: 4_900, on: button, style: .defaultStyle, isManual: false)
        // Let the spin-up reach full speed before counting.
        runMainLoop(for: 1.5)
        var swaps = 0
        var shown = button.image
        let end = Date().addingTimeInterval(3)
        while Date() < end {
            runMainLoop(for: 0.01)
            if button.image !== shown {
                swaps += 1
                shown = button.image
            }
        }
        animator.stop()
        XCTAssertGreaterThan(swaps, 0)
        XCTAssertLessThanOrEqual(swaps, 13, "4 frames a second over 3 s, plus one for timing slack")
    }

    /// Regression (issue #194): the Intel frame-swapped path must advance
    /// through frames in the clockwise direction, matching the Apple silicon rotor.
    func testSwappedFramesAdvanceClockwise() throws {
        let (animator, button) = makeAnimator()
        defer { animator.stop() }
        let upright = MenuBarIconAnimator.staticIcon(style: .fan, isManual: false)

        // At 600 RPM the capped velocity is 64.8°/s, so even a max-clamped
        // 0.25 s tick advances at most 16.2° (< 30°) and cannot skip index 1.
        animator.update(rpm: 600, on: button, style: .fan, isManual: false)
        var firstRotated: NSImage?
        let deadline = Date().addingTimeInterval(2.5)
        while Date() < deadline {
            runMainLoop(for: 0.01)
            guard let candidate = button.image else { continue }
            let diffFromUpright = try MenuBarIconRotationCheck.meanAlphaDifference(
                from: upright, to: candidate, rotatedClockwiseBy: 0
            )
            if diffFromUpright > 0.1 {
                firstRotated = candidate
                break
            }
        }

        let rotated = try XCTUnwrap(firstRotated, "Animator must advance past the 0° frame")
        let step = MenuBarIconAnimator.frameQuantum
        let clockwiseDiff = try MenuBarIconRotationCheck.meanAlphaDifference(
            from: upright, to: rotated, rotatedClockwiseBy: step
        )
        let counterClockwiseDiff = try MenuBarIconRotationCheck.meanAlphaDifference(
            from: upright, to: rotated, rotatedClockwiseBy: -step
        )
        XCTAssertLessThan(clockwiseDiff, 0.05)
        XCTAssertLessThan(clockwiseDiff * 3, counterClockwiseDiff)
    }

    /// The rotor turns the icon in the render server: the button keeps one
    /// image, so no menu bar has to be re-snapshotted while it spins. That
    /// image is a transparent placeholder the size of the icon, so the still
    /// icon is not drawn under the rotor (issue #162 removed the filter that
    /// used to hide it).
    func testRotorSpinsWithoutSwappingTheButtonImage() throws {
        try XCTSkipUnless(MenuBarIconRotor.isSupported, "Intel Macs swap frames instead")
        let rotor = MenuBarIconRotor()
        let animator = MenuBarIconAnimator(reduceMotion: { false }, rotor: rotor)
        let button = NSButton(title: "", target: nil, action: nil)
        button.frame = NSRect(x: 0, y: 0, width: 24, height: 22)
        let window = NSWindow(contentRect: button.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = button
        defer { window.contentView = nil }

        animator.update(rpm: 3_000, on: button, style: .defaultStyle, isManual: false)
        runMainLoop(for: 0.3)
        let still = button.image
        let icon = MenuBarIconAnimator.staticIcon(style: .defaultStyle, isManual: false)
        XCTAssertNotNil(still)
        XCTAssertFalse(still === icon)
        XCTAssertEqual(still?.size, icon.size)
        XCTAssertTrue(rotor.isAttached)
        var swaps = 0
        let end = Date().addingTimeInterval(1.5)
        while Date() < end {
            animator.update(rpm: 3_000, on: button, style: .defaultStyle, isManual: false)
            runMainLoop(for: 0.05)
            if button.image !== still { swaps += 1 }
        }
        XCTAssertEqual(swaps, 0)
        // Uncapped: 3,000 RPM is 3,000 / 2,600 turns a second once smoothing settles.
        XCTAssertEqual(rotor.turnsPerSecond, 3_000 / MenuBarIconAnimator.rotorRPMPerTurnPerSecond, accuracy: 0.05)

        animator.stop()
        XCTAssertFalse(rotor.isAttached)
    }
}
