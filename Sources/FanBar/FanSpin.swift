import SwiftUI

/// Where the fan glyph is in its turn, so a new speed continues from the angle on screen.
struct FanSpin: Equatable {
    private(set) var rpm = 0
    private(set) var startAngle = 0.0
    private(set) var startedAt = Date.distantPast

    /// One turn every 40 / (RPM / 60) seconds, so faster fans visibly turn faster.
    var period: Double { Self.period(rpm: rpm) }

    func angle(at date: Date) -> Double {
        guard rpm > 0 else { return startAngle }
        let turns = date.timeIntervalSince(startedAt) / period
        return (startAngle + 360 * turns).truncatingRemainder(dividingBy: 360)
    }

    /// Ignores changes too small to see: RPM wavers on every refresh, and each restart costs a new animation.
    mutating func follow(rpm newRPM: Int, at date: Date) {
        let startsOrStops = (rpm > 0) != (newRPM > 0)
        let changesSpeed = abs(Self.period(rpm: newRPM) / period - 1) > 0.1
        guard startsOrStops || (newRPM > 0 && changesSpeed) else { return }
        startAngle = angle(at: date)
        startedAt = date
        rpm = newRPM
    }

    private static func period(rpm: Int) -> Double {
        min(max(60 / Double(max(rpm, 1)) * 40, 0.4), 4)
    }
}

/// Turns its content at the speed of one `FanSpin`. A running repeat-forever animation keeps its
/// first duration, so each new spin needs a new identity: `.id(spin.startedAt)`.
struct TurningModifier: ViewModifier {
    let spin: FanSpin
    @State private var isTurning = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(spin.startAngle + (isTurning ? 360 : 0)))
            .animation(
                isTurning ? .linear(duration: spin.period).repeatForever(autoreverses: false) : nil,
                value: isTurning
            )
            .onAppear { isTurning = spin.rpm > 0 }
    }
}
