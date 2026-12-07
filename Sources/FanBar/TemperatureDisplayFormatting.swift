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
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        let reading = fanBarFormat(
            "%@ %d°，已超过 %d° 告警线。",
            "%@ is at %d°, past its %d° limit.",
            focus.part.name,
            unit.roundedDegrees(fromCelsius: focus.celsius),
            unit.roundedDegrees(fromCelsius: focus.part.hotThreshold)
        )
        guard mode == .automatic else { return reading }
        return reading + fanBarText(
            "当前为自动模式，macOS 可能正在降频。",
            " macOS is in control and may be throttling."
        )
    }
}
