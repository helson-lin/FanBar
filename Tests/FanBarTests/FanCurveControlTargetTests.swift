import FanBarShared
import XCTest
@testable import FanBar

final class FanCurveControlTargetTests: XCTestCase {
    private func extremeProfile(
        step: Float = FanCurveProfile.minimumFractionStep,
        hysteresis: Double = FanCurveProfile.defaultHysteresisCelsius
    ) -> FanCurveProfile {
        var profile = FanCoolingPreset.extreme.factoryCurve
        profile.maxFractionStepPerUpdate = step
        profile.hysteresisCelsius = hysteresis
        return profile.sanitized()
    }

    private func simulateConvergence(
        profile: FanCurveProfile,
        temperature: Double,
        startingAt initialFraction: Float,
        maxTicks: Int = 100
    ) -> (finalFraction: Float, appliedTicks: Int) {
        var current = initialFraction
        var appliedTicks = 0
        for _ in 0..<maxTicks {
            let next = FanCurveControlTarget.fraction(
                profile: profile,
                temperature: temperature,
                previousFraction: current,
                force: false
            )
            guard FanCurveControlTarget.shouldApply(
                targetFraction: next,
                previousFraction: current,
                profile: profile,
                force: false
            ) else {
                break
            }
            current = next
            appliedTicks += 1
        }
        return (current, appliedTicks)
    }

    /// Issue 209: at the 2% minimum step size, 32-bit Float arithmetic yields
    /// `abs((previous ± 0.02) - previous) == 0.019999981 < Float(0.02)` across
    /// `[0.50, 1.00]` (including 66%), which caused the deadband to swallow every
    /// subsequent update. Every integer percentage must advance both up and down.
    func testMinimumStepNeverStallsAtDeadbandAcrossAllIntegerPercentages() {
        let profile = extremeProfile(step: FanCurveProfile.minimumFractionStep)

        for percent in 0..<100 {
            let previous = Float(percent) / 100
            let next = FanCurveControlTarget.fraction(
                profile: profile,
                temperature: 88,
                previousFraction: previous,
                force: false
            )
            XCTAssertGreaterThan(next, previous, "ascending from \(percent)% must advance")
            XCTAssertTrue(
                FanCurveControlTarget.shouldApply(
                    targetFraction: next,
                    previousFraction: previous,
                    profile: profile,
                    force: false
                ),
                "ascending minimum step from \(percent)% must not be swallowed by deadband"
            )
        }

        for percent in 1...100 {
            let previous = Float(percent) / 100
            let next = FanCurveControlTarget.fraction(
                profile: profile,
                temperature: 30,
                previousFraction: previous,
                force: false
            )
            XCTAssertLessThan(next, previous, "descending from \(percent)% must decrease")
            XCTAssertTrue(
                FanCurveControlTarget.shouldApply(
                    targetFraction: next,
                    previousFraction: previous,
                    profile: profile,
                    force: false
                ),
                "descending minimum step from \(percent)% must not be swallowed by deadband"
            )
        }
    }

    /// Reproduces the Issue 209 screenshot state (Extreme at 88 °C stuck at 66%)
    /// and verifies full multi-tick convergence up to 100% and back down to 0%
    /// idle without leaving a positive Float32 sliver above 0%.
    func testExtremePresetAtMinimumStepConvergesFromSixtySixPercentToMaxAndIdle() {
        let profile = extremeProfile(step: FanCurveProfile.minimumFractionStep)

        let rampUp = simulateConvergence(
            profile: profile,
            temperature: 88,
            startingAt: 0.66
        )
        XCTAssertEqual(rampUp.finalFraction, 1.0)
        XCTAssertEqual(rampUp.appliedTicks, 17)
        XCTAssertFalse(
            FanCurveControlTarget.shouldApply(
                targetFraction: FanCurveControlTarget.fraction(
                    profile: profile,
                    temperature: 88,
                    previousFraction: rampUp.finalFraction,
                    force: false
                ),
                previousFraction: rampUp.finalFraction,
                profile: profile,
                force: false
            )
        )

        let coolDown = simulateConvergence(
            profile: profile,
            temperature: 35,
            startingAt: rampUp.finalFraction
        )
        XCTAssertEqual(coolDown.finalFraction, 0.0)
        XCTAssertEqual(coolDown.appliedTicks, 50)
        XCTAssertFalse(
            FanCurveControlTarget.shouldApply(
                targetFraction: FanCurveControlTarget.fraction(
                    profile: profile,
                    temperature: 35,
                    previousFraction: coolDown.finalFraction,
                    force: false
                ),
                previousFraction: coolDown.finalFraction,
                profile: profile,
                force: false
            )
        )
    }

    /// Every built-in preset — including odd peaks (Silent 65%, Balanced 85%,
    /// Performance 95%) and Extreme 100% — must converge smoothly from idle to
    /// its peak and back to exact idle at both minimum (2%) and default (5%) steps.
    func testAllBuiltInPresetsConvergeEndToEndAtMinimumAndDefaultSteps() {
        let steps: [Float] = [
            FanCurveProfile.minimumFractionStep,
            FanCurveProfile.defaultFractionStep
        ]
        for preset in FanCoolingPreset.allCases {
            for step in steps {
                var profile = preset.factoryCurve
                profile.maxFractionStepPerUpdate = step
                profile = profile.sanitized()

                let rampUp = simulateConvergence(
                    profile: profile,
                    temperature: FanCurveProfile.maximumCelsius,
                    startingAt: 0.0
                )
                XCTAssertEqual(
                    rampUp.finalFraction,
                    profile.peakFraction,
                    "\(preset) at step \(step) must reach its peak"
                )

                let coolDown = simulateConvergence(
                    profile: profile,
                    temperature: FanCurveProfile.minimumCelsius,
                    startingAt: rampUp.finalFraction
                )
                XCTAssertEqual(
                    coolDown.finalFraction,
                    0.0,
                    "\(preset) at step \(step) must return to exact 0% idle"
                )
            }
        }
    }

    /// Genuine sub-deadband jitter away from curve endpoints must remain
    /// suppressed so minor temperature noise does not churn SMC writes.
    func testSubDeadbandInteriorJitterRemainsSuppressed() {
        let profile = extremeProfile(step: FanCurveProfile.defaultFractionStep)

        let suppressedPairs: [(previous: Float, target: Float)] = [
            (0.66, 0.67),
            (0.66, 0.65),
            (0.50, 0.519),
            (0.50, 0.481),
            (0.00, 0.01),
            (1.00, 0.99),
            (0.66, 0.66),
            (0.00, 0.00),
            (1.00, 1.00)
        ]
        for pair in suppressedPairs {
            XCTAssertFalse(
                FanCurveControlTarget.shouldApply(
                    targetFraction: pair.target,
                    previousFraction: pair.previous,
                    profile: profile,
                    force: false
                ),
                "expected \(pair.previous) -> \(pair.target) to stay inside deadband"
            )
        }

        // An exact 2% decimal step at 66% -> 68% has Float32 delta 0.019999981
        // and must still cross the 2% deadband.
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.68,
                previousFraction: 0.66,
                profile: profile,
                force: false
            )
        )
    }

    /// Transitions that reach exact idle (0%) or maximum (100%) must apply even
    /// when the remaining gap is smaller than the 2% deadband.
    func testEndpointReachabilityFinishesIdleAndMaximumTransitions() {
        let extreme = extremeProfile(step: FanCurveProfile.defaultFractionStep)
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.0,
                previousFraction: 0.01,
                force: false
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 1.0,
                previousFraction: 0.99,
                force: false
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.0,
                previousFraction: 0.01,
                profile: extreme,
                force: false
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 1.0,
                previousFraction: 0.99,
                profile: extreme,
                force: false
            )
        )
    }

    /// Custom curve floor and ceiling boundaries must be reachable across the
    /// final 1%, while 1% blips moving off those boundaries stay suppressed.
    func testCustomCurveFloorAndCeilingBoundariesRemainReachableWithoutChatter() {
        let custom = FanCurveProfile(
            sensor: .cpu,
            points: [
                FanCurvePoint(celsius: 40, fraction: 0.25),
                FanCurvePoint(celsius: 80, fraction: 0.85)
            ],
            hysteresisCelsius: 0,
            maxFractionStepPerUpdate: FanCurveProfile.defaultFractionStep
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.25,
                previousFraction: 0.26,
                profile: custom,
                force: false
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.85,
                previousFraction: 0.84,
                profile: custom,
                force: false
            )
        )
        XCTAssertFalse(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.26,
                previousFraction: 0.25,
                profile: custom,
                force: false
            )
        )
        XCTAssertFalse(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.84,
                previousFraction: 0.85,
                profile: custom,
                force: false
            )
        )
    }

    /// Forced re-application (such as after sleep wake or profile edits) and
    /// initial/post-failure recovery (`previousFraction == nil`) always write.
    func testForceAndMissingPreviousFractionAlwaysApply() {
        let extreme = extremeProfile()
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.66,
                previousFraction: 0.66,
                profile: extreme,
                force: true
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.0,
                previousFraction: 0.0,
                profile: extreme,
                force: true
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.0,
                previousFraction: nil,
                profile: extreme,
                force: false
            )
        )
        XCTAssertTrue(
            FanCurveControlTarget.shouldApply(
                targetFraction: 0.66,
                previousFraction: nil,
                profile: extreme,
                force: false
            )
        )
    }

    func testCurveProfileFractionBoundsMatchAnchorExtremaAndDefaultWhenEmpty() {
        XCTAssertEqual(FanCoolingPreset.silent.factoryCurve.fractionBounds, 0.0...0.65)
        XCTAssertEqual(FanCoolingPreset.extreme.factoryCurve.fractionBounds, 0.0...1.0)
        let empty = FanCurveProfile(sensor: .cpu, points: [])
        XCTAssertEqual(empty.fractionBounds, 0.0...1.0)
    }
}
