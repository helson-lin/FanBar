import FanBarShared
import Foundation

/// Round X-axis ticks for the fan curve editor's 30–100 °C (86–212 °F) domain.
enum FanCurveAxisScale {
    struct Tick: Equatable, Identifiable {
        let celsius: Double
        let label: String

        var id: Double { celsius }
    }

    static func ticks(for unit: FanBarTemperatureUnit) -> [Tick] {
        switch unit.resolved {
        case .fahrenheit:
            // Round 20 °F marks strictly inside 86…212 °F keep labels spaced and unclipped.
            return stride(from: 100.0, through: 200.0, by: 20).map { fahrenheit in
                Tick(
                    celsius: FanBarTemperatureUnit.fahrenheit.celsius(fromValue: fahrenheit),
                    label: "\(Int(fahrenheit))°F"
                )
            }
        case .celsius, .system:
            return stride(
                from: FanCurveProfile.minimumCelsius,
                through: FanCurveProfile.maximumCelsius,
                by: 10
            ).map { celsius in
                Tick(celsius: celsius, label: "\(Int(celsius))°C")
            }
        }
    }
}

/// Fitted Y-axis domain, tick spacing and warning-line clearance for `TemperatureChart`.
enum TemperatureChartScale {
    private struct Spec {
        let emptyRange: ClosedRange<Double>
        let padding: Double
        let baseStep: Double
        let minimumSpan: Double
        let wideSpanThreshold: Double
        let wideStep: Double
        let clearanceFloor: Double
        let clearanceFraction: Double

        static func forUnit(_ unit: FanBarTemperatureUnit) -> Self {
            switch unit.resolved {
            case .fahrenheit:
                Self(
                    emptyRange: 60...220,
                    padding: 10,
                    baseStep: 20,
                    minimumSpan: 80,
                    wideSpanThreshold: 100,
                    wideStep: 40,
                    clearanceFloor: 8,
                    clearanceFraction: 0.08
                )
            case .celsius, .system:
                Self(
                    emptyRange: 20...100,
                    padding: 5,
                    baseStep: 10,
                    minimumSpan: 40,
                    wideSpanThreshold: 60,
                    wideStep: 20,
                    clearanceFloor: 4,
                    clearanceFraction: 0
                )
            }
        }
    }

    /// Fits the visible readings with air on round multiples, tall enough that the
    /// traces fill the plot instead of hugging the floor under a distant alert line.
    static func fitted(
        to values: [Double],
        unit: FanBarTemperatureUnit = .celsius
    ) -> ClosedRange<Double> {
        let spec = Spec.forUnit(unit)
        guard let low = values.min(), let high = values.max() else { return spec.emptyRange }
        let lower = max(0, ((low - spec.padding) / spec.baseStep).rounded(.down) * spec.baseStep)
        let upper = max(
            ((high + spec.padding) / spec.baseStep).rounded(.up) * spec.baseStep,
            lower + spec.minimumSpan
        )
        return lower...upper
    }

    /// Every 10°C / 20°F, widening to 20°C / 40°F when the range is tall enough to crowd the axis.
    static func ticks(
        in domain: ClosedRange<Double>,
        unit: FanBarTemperatureUnit = .celsius
    ) -> [Double] {
        let spec = Spec.forUnit(unit)
        let span = domain.upperBound - domain.lowerBound
        let step = span > spec.wideSpanThreshold ? spec.wideStep : spec.baseStep
        return Array(stride(from: domain.lowerBound, through: domain.upperBound, by: step))
    }

    /// Minimum distance between a grid tick and the alert line before the grid label yields.
    static func warningLineClearance(
        in domain: ClosedRange<Double>,
        unit: FanBarTemperatureUnit = .celsius
    ) -> Double {
        let spec = Spec.forUnit(unit)
        return max(spec.clearanceFloor, (domain.upperBound - domain.lowerBound) * spec.clearanceFraction)
    }
}

/// Pure formatting helpers for curve editor chips, summaries and status text.
enum FanCurveDisplayFormatting {
    static func pointSummary(
        celsius: Double,
        fraction: Float,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        let temperature = unit.formatWhole(celsius: celsius)
        let percent = Int((fraction * 100).rounded())
        return "\(temperature) · \(percent)%"
    }

    static func pointAccessibilityValue(
        celsius: Double,
        fraction: Float,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        fanBarFormat(
            "%@，%.0f%%",
            "%@, %.0f%%",
            unit.formatWhole(celsius: celsius),
            fraction * 100
        )
    }

    static func currentMarkerLabel(
        celsius: Double,
        fraction: Float,
        summary: String?,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        fanBarFormat(
            "当前 %@ → %@",
            "Now %@ → %@",
            unit.formatWhole(celsius: celsius),
            summary ?? String(format: "%.0f%%", fraction * 100)
        )
    }

    static func alertLineLabel(
        thresholdCelsius: Double,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        fanBarFormat("告警 %d°", "Alert %d°", unit.roundedDegrees(fromCelsius: thresholdCelsius))
    }

    static func advancedSummary(
        hysteresisCelsius: Double,
        maxFractionStep: Float,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        fanBarFormat(
            "缓冲 %@ · 步进 %d%%",
            "Buffer %@ · Step %d%%",
            unit.formatDelta(celsius: hysteresisCelsius),
            Int((maxFractionStep * 100).rounded())
        )
    }

    static func curveStatusMessage(
        presetTitle: String,
        temperatureCelsius: Double,
        fraction: Float,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        fanBarFormat(
            "%@：%@ · %.0f%%",
            "%@: %@ · %.0f%%",
            presetTitle,
            unit.formatWhole(celsius: temperatureCelsius),
            fraction * 100
        )
    }
}

/// Pure formatting helpers for thermal alert settings, banners and notifications.
enum ThermalAlertFormatting {
    static func thresholdHelp(unit: FanBarTemperatureUnit = .current) -> String {
        fanBarFormat(
            "默认 %@；面板和曲线上的告警线使用同一数值。",
            "Default %@. The panel and the curve's alert line use the same value.",
            unit.formatWhole(celsius: ThermalAlertSettings.defaultThresholdCelsius)
        )
    }

    static func notificationBody(
        alerts: [ThermalAlert],
        thresholdCelsius: Double,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        let details = alerts.map { alert in
            "\(alert.sensor.title) \(unit.formatWhole(celsius: alert.temperatureCelsius))"
        }.joined(separator: fanBarText("、", ", "))
        return fanBarFormat(
            "检测到 %@，已达到 %@ 高温阈值。请检查当前负载和散热。",
            "%@ reached the high-temperature threshold of %@. Check the current workload and cooling.",
            details,
            unit.formatWhole(celsius: thresholdCelsius)
        )
    }

    static func overheatDetail(
        for focus: ThermalFocus,
        mode: FanController.Mode,
        isOwnerKnown: Bool = true,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        let reading = fanBarFormat(
            "%@ %d°，已超过 %d° 告警线。",
            "%@ is at %d°, past its %d° limit.",
            focus.part.name,
            unit.roundedDegrees(fromCelsius: focus.celsius),
            unit.roundedDegrees(fromCelsius: focus.part.hotThreshold)
        )
        guard mode == .automatic, isOwnerKnown else { return reading }
        return reading + fanBarText(
            "当前为自动模式，macOS 可能正在降频。",
            " macOS is in control and may be throttling."
        )
    }
}

/// Holds a block-based `NotificationCenter` observer and unregisters it on deallocation.
final class NotificationObserverToken {
    private let center: NotificationCenter
    private let token: NSObjectProtocol

    init(
        center: NotificationCenter = .default,
        name: Notification.Name,
        object: Any? = nil,
        queue: OperationQueue? = .main,
        using block: @escaping @Sendable (Notification) -> Void
    ) {
        self.center = center
        token = center.addObserver(forName: name, object: object, queue: queue, using: block)
    }

    deinit {
        center.removeObserver(token)
    }
}
