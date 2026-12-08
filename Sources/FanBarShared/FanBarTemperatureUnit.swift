import Foundation

/// User-selectable temperature scale shared by the app, desktop widget and CLI.
/// Internal sensor readings, curves and alert thresholds remain in Celsius;
/// conversion happens only at presentation and input boundaries.
public enum FanBarTemperatureUnit: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case celsius
    case fahrenheit

    public static let preferenceKey = "fanbar.temperatureUnit"
    public static let defaultValue = FanBarTemperatureUnit.system.rawValue
    private static let appleTemperatureUnitKey = "AppleTemperatureUnit"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: fanBarText("自动", "Automatic")
        case .celsius: fanBarText("摄氏度 (°C)", "Celsius (°C)")
        case .fahrenheit: fanBarText("华氏度 (°F)", "Fahrenheit (°F)")
        }
    }

    /// Resolves `.system` to `.celsius` or `.fahrenheit` using the current system locale.
    public var resolved: FanBarTemperatureUnit {
        resolved(
            locale: .autoupdatingCurrent,
            appleTemperatureUnit: UserDefaults.standard.string(forKey: Self.appleTemperatureUnitKey)
        )
    }

    public func resolved(
        locale: Locale,
        appleTemperatureUnit: String? = nil,
        on operatingSystem: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> FanBarTemperatureUnit {
        switch self {
        case .celsius: .celsius
        case .fahrenheit: .fahrenheit
        case .system:
            Self.systemUnit(
                for: locale,
                appleTemperatureUnit: appleTemperatureUnit,
                on: operatingSystem
            )
        }
    }

    /// The active resolved unit (never `.system`) for the current user preference.
    public static var current: FanBarTemperatureUnit {
        current()
    }

    public static func current(
        defaults: UserDefaults = .standard,
        locale: Locale = .autoupdatingCurrent,
        on operatingSystem: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> FanBarTemperatureUnit {
        resolved(
            rawValue: defaults.string(forKey: preferenceKey),
            defaults: defaults,
            locale: locale,
            on: operatingSystem
        )
    }

    /// Resolves a raw preference string (for example from `@AppStorage`) into `.celsius` or `.fahrenheit`.
    public static func resolved(
        rawValue: String?,
        defaults: UserDefaults = .standard,
        locale: Locale = .autoupdatingCurrent,
        on operatingSystem: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> FanBarTemperatureUnit {
        let preference = rawValue.flatMap(FanBarTemperatureUnit.init(rawValue:)) ?? .system
        return preference.resolved(
            locale: locale,
            appleTemperatureUnit: defaults.string(forKey: appleTemperatureUnitKey),
            on: operatingSystem
        )
    }

    /// Follows macOS System Settings → General → Language & Region → Temperature.
    /// macOS 13+ exposes `UnitTemperature(forLocale:)`; macOS 11–12 fall back to
    /// `AppleTemperatureUnit` and `MeasurementFormatter`.
    public static func systemUnit(
        for locale: Locale = .autoupdatingCurrent,
        appleTemperatureUnit: String? = nil,
        on operatingSystem: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> FanBarTemperatureUnit {
        if operatingSystem.majorVersion >= 13, #available(macOS 13.0, *) {
            return UnitTemperature(forLocale: locale) == .fahrenheit ? .fahrenheit : .celsius
        }
        if let override = parsedAppleTemperatureUnit(appleTemperatureUnit) {
            return override
        }
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .naturalScale
        let natural = formatter.string(from: Measurement(value: 0, unit: UnitTemperature.celsius))
        formatter.unitOptions = .providedUnit
        let fahrenheit = formatter.string(from: Measurement(value: 32, unit: UnitTemperature.fahrenheit))
        return natural == fahrenheit ? .fahrenheit : .celsius
    }

    private static func parsedAppleTemperatureUnit(_ value: String?) -> FanBarTemperatureUnit? {
        switch value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "fahrenheit": .fahrenheit
        case "celsius": .celsius
        default: nil
        }
    }

    // MARK: - Conversion

    public var symbol: String {
        resolved == .fahrenheit ? "°F" : "°C"
    }

    /// Converts an absolute temperature in Celsius to this unit.
    public func value(fromCelsius celsius: Double) -> Double {
        resolved == .fahrenheit ? celsius * 9.0 / 5.0 + 32.0 : celsius
    }

    /// Converts a temperature difference (such as cooling hysteresis) from Celsius to this unit.
    public func delta(fromCelsius celsiusDelta: Double) -> Double {
        resolved == .fahrenheit ? celsiusDelta * 9.0 / 5.0 : celsiusDelta
    }

    /// Converts an absolute temperature in this unit back to Celsius.
    public func celsius(fromValue value: Double) -> Double {
        resolved == .fahrenheit ? (value - 32.0) * 5.0 / 9.0 : value
    }

    public func roundedDegrees(fromCelsius celsius: Double) -> Int {
        Int(value(fromCelsius: celsius).rounded())
    }

    public func roundedDelta(fromCelsius celsiusDelta: Double) -> Int {
        Int(delta(fromCelsius: celsiusDelta).rounded())
    }

    // MARK: - Formatting

    /// Compact reading with degree sign only (e.g. "65°" or "149°"), for tight chrome
    /// such as the menu bar, chart axis and panel header.
    public func formatCompact(celsius: Double) -> String {
        "\(roundedDegrees(fromCelsius: celsius))°"
    }

    /// Whole-degree reading with unit symbol (e.g. "65°C", "149°F", or Russian "149 °F").
    public func formatWhole(
        celsius: Double,
        language: FanBarLanguage = .current
    ) -> String {
        format(degrees: roundedDegrees(fromCelsius: celsius), language: language)
    }

    /// Whole-degree temperature interval with unit symbol (e.g. "2°C", "4°F", or Russian "4 °F").
    public func formatDelta(
        celsius celsiusDelta: Double,
        language: FanBarLanguage = .current
    ) -> String {
        format(degrees: roundedDelta(fromCelsius: celsiusDelta), language: language)
    }

    /// One-decimal reading with space and unit symbol (e.g. "58.8 °C" or "137.8 °F"),
    /// used by human-readable CLI output with POSIX decimal formatting.
    public func formatOneDecimal(celsius: Double) -> String {
        let converted = value(fromCelsius: celsius)
        return String(
            format: "%.1f %@",
            locale: Locale(identifier: "en_US_POSIX"),
            converted,
            symbol
        )
    }

    private func format(degrees: Int, language: FanBarLanguage) -> String {
        let resolvedLanguage = language == .system ? FanBarLanguage.current : language
        let separator = resolvedLanguage == .russian ? " " : ""
        return "\(degrees)\(separator)\(symbol)"
    }
}
