import FanBarShared
import Foundation

/// Temperature sensor used as the X-axis input for smart cooling.
enum FanCurveSensor: String, Codable, CaseIterable, Identifiable, Sendable {
    case maxChip
    case cpu
    case gpu
    case ssd
    case battery

    var id: String { rawValue }

    /// Sources the curve editor offers. Battery is left out on a Mac without one, where it
    /// could never be read and control would fall back to macOS; a profile already using it
    /// keeps the option so the selection never silently changes.
    static func selectable(reading: ThermalReading?, current: FanCurveSensor) -> [FanCurveSensor] {
        let hasBattery = reading?.hasBuiltInBattery == true || reading?.batteryCelsius != nil
        return allCases.filter { $0 != .battery || hasBattery || $0 == current }
    }

    var title: String {
        switch self {
        case .maxChip: fanBarText("CPU/GPU 较高者", "Higher of CPU/GPU")
        case .cpu: fanBarText("仅 CPU", "CPU only")
        case .gpu: fanBarText("仅 GPU", "GPU only")
        case .ssd: fanBarText("硬盘（SSD）", "SSD")
        case .battery: fanBarText("电池", "Battery")
        }
    }

    /// Shared by control and its panel description, including the idle-GPU fallback.
    func temperature(in reading: ThermalReading) -> Double? {
        switch self {
        case .maxChip: [reading.cpuCelsius, reading.gpuCelsius].compactMap { $0 }.max()
        case .cpu: reading.cpuCelsius
        case .gpu: reading.gpuCelsius ?? reading.cpuCelsius
        case .ssd: reading.ssdCelsius
        case .battery: reading.batteryCelsius
        }
    }

    func controlDescription(
        for reading: ThermalReading?,
        unit: FanBarTemperatureUnit = .current
    ) -> String {
        let source: String
        switch self {
        case .cpu: source = fanBarText("CPU 平均", "CPU average")
        case .gpu:
            source = reading?.gpuCelsius == nil && reading?.cpuCelsius != nil
                ? fanBarText("CPU（GPU 不可用）", "CPU (GPU unavailable)") : "GPU"
        case .ssd: source = "SSD"
        case .battery: source = fanBarText("电池", "Battery")
        case .maxChip: source = title
        }
        let value = reading.flatMap { temperature(in: $0) }.map { unit.formatCompact(celsius: $0) } ?? "—"
        return fanBarFormat("按%@ %@ 调节", "Following %@ at %@", source, value)
    }
}

/// A single anchor on the temperature → cooling-fraction curve.
struct FanCurvePoint: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    /// Chip temperature in Celsius.
    var celsius: Double
    /// Fraction of each fan's hardware-reported maximum RPM (0…1.00).
    /// Zero means idle (target 0 RPM); non-zero targets stay within hardware Mn/Mx.
    var fraction: Float

    init(id: UUID = UUID(), celsius: Double, fraction: Float) {
        self.id = id
        self.celsius = celsius
        self.fraction = fraction
    }
}

/// User-editable curve profile. Interpolation uses a monotone cubic spline.
struct FanCurveProfile: Codable, Equatable, Sendable {
    static let minimumFraction: Float = 0
    static let maximumFraction: Float = 1.00
    static let minimumPointCount = 2
    static let maximumPointCount = 8
    static let minimumCelsius = 30.0
    static let maximumCelsius = 100.0
    static let minimumHysteresisCelsius = 0.0
    static let maximumHysteresisCelsius = 5.0
    static let defaultHysteresisCelsius = 2.0
    static let minimumFractionStep: Float = 0.02
    static let maximumFractionStep: Float = 0.20
    static let defaultFractionStep: Float = 0.05

    var sensor: FanCurveSensor
    var points: [FanCurvePoint]
    /// Extra °C applied on the falling edge so fans do not chatter near a knee.
    var hysteresisCelsius: Double
    /// Max absolute fraction change applied per control tick (rate limit).
    var maxFractionStepPerUpdate: Float

    init(
        sensor: FanCurveSensor,
        points: [FanCurvePoint],
        hysteresisCelsius: Double = defaultHysteresisCelsius,
        maxFractionStepPerUpdate: Float = defaultFractionStep
    ) {
        self.sensor = sensor
        self.points = points
        self.hysteresisCelsius = hysteresisCelsius
        self.maxFractionStepPerUpdate = maxFractionStepPerUpdate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sensor = try container.decode(FanCurveSensor.self, forKey: .sensor)
        points = try container.decode([FanCurvePoint].self, forKey: .points)
        hysteresisCelsius = try container.decodeIfPresent(
            Double.self,
            forKey: .hysteresisCelsius
        ) ?? Self.defaultHysteresisCelsius
        maxFractionStepPerUpdate = try container.decodeIfPresent(
            Float.self,
            forKey: .maxFractionStepPerUpdate
        ) ?? Self.defaultFractionStep
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sensor, forKey: .sensor)
        try container.encode(points, forKey: .points)
        try container.encode(hysteresisCelsius, forKey: .hysteresisCelsius)
        try container.encode(maxFractionStepPerUpdate, forKey: .maxFractionStepPerUpdate)
    }

    private enum CodingKeys: String, CodingKey {
        case sensor
        case points
        case hysteresisCelsius
        case maxFractionStepPerUpdate
    }

    /// Highest fraction on the curve (for menu captions).
    var peakFraction: Float {
        points.map(\.fraction).max() ?? 0
    }

    /// Lowest and highest fraction across the curve's anchor points.
    var fractionBounds: ClosedRange<Float> {
        let lower = points.map(\.fraction).min() ?? Self.minimumFraction
        let upper = points.map(\.fraction).max() ?? Self.maximumFraction
        return lower...max(lower, upper)
    }

    /// Returns a copy with a control point inserted after `id`, keeping the
    /// temperature ordering: the midpoint of the gap when a later point
    /// exists, otherwise 5°C above the last point. Returns nil when the point
    /// is unknown, the curve is full, or there is no room left.
    func insertingPoint(after id: UUID) -> FanCurveProfile? {
        guard points.count < Self.maximumPointCount,
              let index = points.firstIndex(where: { $0.id == id }) else {
            return nil
        }

        let current = points[index]
        let celsius: Double
        let fraction: Float
        if let following = points.dropFirst(index + 1).first {
            guard following.celsius - current.celsius > 1 else { return nil }
            celsius = ((current.celsius + following.celsius) / 2).rounded()
            fraction = (current.fraction + following.fraction) / 2
        } else {
            guard current.celsius < Self.maximumCelsius else { return nil }
            celsius = min(current.celsius + 5, Self.maximumCelsius)
            fraction = current.fraction
        }

        var next = self
        next.points.insert(
            FanCurvePoint(celsius: celsius, fraction: fraction),
            at: index + 1
        )
        return next
    }

    /// Smooth monotone cubic interpolation through the anchors.
    func fraction(at celsius: Double) -> Float {
        TemperatureFanCurve(points: points.map {
            TemperatureFanCurve.Point(celsius: $0.celsius, fraction: $0.fraction)
        }).fraction(at: celsius)
    }

    func sanitized() -> FanCurveProfile {
        var cleaned = points
            .map { point in
                FanCurvePoint(
                    id: point.id,
                    celsius: min(
                        max(point.celsius.rounded(), Self.minimumCelsius),
                        Self.maximumCelsius
                    ),
                    fraction: min(
                        max(point.fraction, Self.minimumFraction),
                        Self.maximumFraction
                    )
                )
            }
            .sorted { $0.celsius < $1.celsius }

        if cleaned.isEmpty {
            cleaned = FanCoolingPreset.balanced.factoryCurve.points.map {
                FanCurvePoint(celsius: $0.celsius, fraction: $0.fraction)
            }
        }

        while cleaned.count < Self.minimumPointCount {
            let last = cleaned[cleaned.count - 1]
            cleaned.append(
                FanCurvePoint(
                    celsius: min(last.celsius + 5, Self.maximumCelsius),
                    fraction: min(last.fraction + 0.1, Self.maximumFraction)
                )
            )
        }
        if cleaned.count > Self.maximumPointCount {
            cleaned = Array(cleaned.prefix(Self.maximumPointCount))
        }

        for index in cleaned.indices.dropFirst() {
            if cleaned[index].celsius <= cleaned[index - 1].celsius {
                cleaned[index].celsius = min(
                    cleaned[index - 1].celsius + 1,
                    Self.maximumCelsius
                )
            }
        }
        for index in cleaned.indices.dropLast().reversed() {
            if cleaned[index].celsius >= cleaned[index + 1].celsius {
                cleaned[index].celsius = max(
                    cleaned[index + 1].celsius - 1,
                    Self.minimumCelsius
                )
            }
        }

        return FanCurveProfile(
            sensor: sensor,
            points: cleaned,
            hysteresisCelsius: min(
                max(hysteresisCelsius.rounded(), Self.minimumHysteresisCelsius),
                Self.maximumHysteresisCelsius
            ),
            maxFractionStepPerUpdate: min(
                max(maxFractionStepPerUpdate, Self.minimumFractionStep),
                Self.maximumFractionStep
            )
        )
    }

    /// Returns the selected preset's factory sensor and anchors while keeping
    /// the user's advanced hysteresis and step-limit tuning intact.
    func resettingCurveToFactory(for preset: FanCoolingPreset) -> FanCurveProfile {
        let factory = preset.factoryCurve.sanitized()
        return FanCurveProfile(
            sensor: factory.sensor,
            points: factory.points.map {
                FanCurvePoint(celsius: $0.celsius, fraction: $0.fraction)
            },
            hysteresisCelsius: hysteresisCelsius,
            maxFractionStepPerUpdate: maxFractionStepPerUpdate
        ).sanitized()
    }

    /// UUIDs identify editable anchors and intentionally differ each time a
    /// factory curve is created, so compare only the user-visible curve shape.
    func hasFactoryCurve(for preset: FanCoolingPreset) -> Bool {
        let factory = preset.factoryCurve.sanitized()
        guard sensor == factory.sensor, points.count == factory.points.count else {
            return false
        }
        return zip(points, factory.points).allSatisfy { current, expected in
            current.celsius == expected.celsius && current.fraction == expected.fraction
        }
    }
}

// MARK: - Panel preset factory curves

extension FanCoolingPreset {
    /// Default temperature curve for this panel preset (editable, then stored per slot).
    var factoryCurve: FanCurveProfile {
        switch self {
        case .silent:
            return FanCurveProfile(
                sensor: .maxChip,
                points: [
                    FanCurvePoint(celsius: 45, fraction: 0.00),
                    FanCurvePoint(celsius: 58, fraction: 0.20),
                    FanCurvePoint(celsius: 72, fraction: 0.35),
                    FanCurvePoint(celsius: 85, fraction: 0.50),
                    FanCurvePoint(celsius: 95, fraction: 0.65)
                ]
            )
        case .balanced:
            return FanCurveProfile(
                sensor: .maxChip,
                points: [
                    FanCurvePoint(celsius: 41, fraction: 0.00),
                    FanCurvePoint(celsius: 50, fraction: 0.30),
                    FanCurvePoint(celsius: 65, fraction: 0.50),
                    FanCurvePoint(celsius: 78, fraction: 0.70),
                    FanCurvePoint(celsius: 88, fraction: 0.85)
                ]
            )
        case .performance:
            return FanCurveProfile(
                sensor: .maxChip,
                points: [
                    FanCurvePoint(celsius: 40, fraction: 0.00),
                    FanCurvePoint(celsius: 50, fraction: 0.40),
                    FanCurvePoint(celsius: 62, fraction: 0.60),
                    FanCurvePoint(celsius: 75, fraction: 0.80),
                    FanCurvePoint(celsius: 88, fraction: 0.95)
                ]
            )
        case .extreme:
            return FanCurveProfile(
                sensor: .maxChip,
                points: [
                    FanCurvePoint(celsius: 38, fraction: 0.00),
                    FanCurvePoint(celsius: 48, fraction: 0.45),
                    FanCurvePoint(celsius: 60, fraction: 0.70),
                    FanCurvePoint(celsius: 72, fraction: 0.90),
                    FanCurvePoint(celsius: 82, fraction: 1.00)
                ]
            )
        }
    }
}

/// Monotone cubic spline for chip temperature → maximum-fan fraction.
struct TemperatureFanCurve {
    struct Point {
        let celsius: Double
        let fraction: Float
    }

    let points: [Point]

    func fraction(at celsius: Double) -> Float {
        guard let first = points.first, let last = points.last else { return 1 }
        if points.count == 1 { return first.fraction }
        if celsius <= first.celsius { return first.fraction }
        if celsius >= last.celsius { return last.fraction }

        let xs = points.map(\.celsius)
        let ys = points.map { Double($0.fraction) }
        let slopes = Self.monotoneSlopes(x: xs, y: ys)

        for index in 0..<(points.count - 1) {
            let x0 = xs[index]
            let x1 = xs[index + 1]
            guard celsius <= x1 || index == points.count - 2 else { continue }
            if celsius > x1 { continue }

            let h = x1 - x0
            guard h > 0 else { return Float(ys[index + 1]) }
            let t = (celsius - x0) / h
            let t2 = t * t
            let t3 = t2 * t
            let h00 = 2 * t3 - 3 * t2 + 1
            let h10 = t3 - 2 * t2 + t
            let h01 = -2 * t3 + 3 * t2
            let h11 = t3 - t2
            let value = h00 * ys[index]
                + h10 * h * slopes[index]
                + h01 * ys[index + 1]
                + h11 * h * slopes[index + 1]
            return Float(
                min(
                    max(value, Double(FanCurveProfile.minimumFraction)),
                    Double(FanCurveProfile.maximumFraction)
                )
            )
        }
        return last.fraction
    }

    private static func monotoneSlopes(x: [Double], y: [Double]) -> [Double] {
        let n = x.count
        guard n >= 2 else { return Array(repeating: 0, count: max(n, 0)) }

        var delta = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            let h = x[i + 1] - x[i]
            delta[i] = h > 0 ? (y[i + 1] - y[i]) / h : 0
        }

        var m = [Double](repeating: 0, count: n)
        m[0] = delta[0]
        m[n - 1] = delta[n - 2]
        if n > 2 {
            for i in 1..<(n - 1) {
                if delta[i - 1] == 0 || delta[i] == 0 || delta[i - 1].sign != delta[i].sign {
                    m[i] = 0
                } else {
                    m[i] = (delta[i - 1] + delta[i]) / 2
                }
            }
        }

        for i in 0..<(n - 1) {
            if abs(delta[i]) < 1e-12 {
                m[i] = 0
                m[i + 1] = 0
                continue
            }
            let a = m[i] / delta[i]
            let b = m[i + 1] / delta[i]
            let s = a * a + b * b
            if s > 9 {
                let t = 3 / sqrt(s)
                m[i] = t * a * delta[i]
                m[i + 1] = t * b * delta[i]
            }
        }
        return m
    }
}

/// Resolves the next hardware target from the curve and the last successfully
/// applied output. Output-based hysteresis persists across flat samples and
/// avoids lowering fan speed while the underlying curve is asking to rise.
enum FanCurveControlTarget {
    /// Minimum automatic fraction change before issuing another SMC write.
    static let updateDeadband: Float = 0.02

    /// Absorbs 32-bit `Float` rounding so a rate-limited step at
    /// `FanCurveProfile.minimumFractionStep` (0.02) is never dropped by the
    /// equal 0.02 deadband (e.g. `(0.66 + 0.02) - 0.66 == 0.019999981`).
    private static let roundingTolerance: Float = 1e-5

    static func fraction(
        profile: FanCurveProfile,
        temperature: Double,
        previousFraction: Float?,
        force: Bool
    ) -> Float {
        let normal = profile.fraction(at: temperature)
        guard !force, let previousFraction else { return normal }

        let hysteresisAdjusted: Float
        if normal < previousFraction, profile.hysteresisCelsius > 0 {
            hysteresisAdjusted = min(
                profile.fraction(at: temperature + profile.hysteresisCelsius),
                previousFraction
            )
        } else {
            hysteresisAdjusted = normal
        }

        let step = profile.maxFractionStepPerUpdate
        let clamped = min(
            max(hysteresisAdjusted, previousFraction - step),
            previousFraction + step
        )
        // Drop accumulated Float32 step drift when already within rounding
        // tolerance of the target so multi-step descents do not leave a tiny
        // positive sliver (still minimum RPM) one tick before reaching 0%.
        if abs(hysteresisAdjusted - clamped) <= roundingTolerance {
            return hysteresisAdjusted
        }
        return clamped
    }

    /// Decides whether a resolved curve target should be written to the SMC.
    /// Suppresses sub-deadband interior jitter while ensuring rate-limited
    /// steps at the minimum step size and transitions to the curve's floor
    /// (such as 0% idle) or ceiling (such as 100% max) always apply.
    static func shouldApply(
        targetFraction: Float,
        previousFraction: Float?,
        profile: FanCurveProfile? = nil,
        force: Bool
    ) -> Bool {
        if force { return true }
        guard let previousFraction else { return true }
        if targetFraction == previousFraction { return false }
        if reachesBoundary(
            target: targetFraction,
            previous: previousFraction,
            profile: profile
        ) {
            return true
        }

        let threshold = max(updateDeadband - roundingTolerance, 0)
        return abs(targetFraction - previousFraction) >= threshold
    }

    private static func reachesBoundary(
        target: Float,
        previous: Float,
        profile: FanCurveProfile?
    ) -> Bool {
        let bounds = profile?.fractionBounds
            ?? (FanCurveProfile.minimumFraction...FanCurveProfile.maximumFraction)
        let reachesFloor = target <= bounds.lowerBound && previous > bounds.lowerBound
        let reachesCeiling = target >= bounds.upperBound && previous < bounds.upperBound
        return reachesFloor || reachesCeiling
    }
}

// MARK: - Preferences (one curve slot per panel cooling preset)

/// Stores a temperature curve for each built-in `FanCoolingPreset`, plus which
/// preset (built-in or custom) is selected. Custom curves live with their
/// presets in `CustomCoolingPresetStore`.
enum FanCurvePreferences {
    static let legacyProfileKey = "fanbar.fanCurveProfile"
    static let legacyBuiltInSelectionKey = "fanbar.fanCurveBuiltInSelection"
    static let legacySlotsKey = "fanbar.fanCurvePresetSlots"
    /// Built-in selection as an Int; still written for older builds.
    static let selectionKey = "fanbar.coolingCurveSelection"
    /// Any selection as a `CoolingPresetID` token.
    static let selectionTokenKey = "fanbar.coolingCurveSelection.v2"
    static let slotsKey = "fanbar.coolingCurveSlots"

    struct Snapshot {
        var profile: FanCurveProfile
        var selection: CoolingPresetID
        var slots: [FanCoolingPreset: FanCurveProfile]
        var customPresets: [CustomCoolingPreset]
    }

    static func load() -> Snapshot {
        let defaults = UserDefaults.standard
        var slots = loadSlots(from: defaults)
        if slots.isEmpty {
            slots = migratedSlots(from: defaults)
            persist(slots: slots, selection: nil, defaults: defaults)
        }
        for preset in FanCoolingPreset.allCases where slots[preset] == nil {
            slots[preset] = preset.factoryCurve.sanitized()
        }

        let customPresets = CustomCoolingPresetStore.load(defaults: defaults)
        var selection = resolvedSelection(defaults: defaults)
        let profile: FanCurveProfile
        switch selection {
        case .builtIn(let preset):
            profile = slots[preset] ?? preset.factoryCurve.sanitized()
        case .custom(let id):
            if let custom = customPresets.first(where: { $0.id == id }) {
                profile = custom.curve
            } else {
                // The selected custom preset is gone (damaged data): fall back.
                selection = .fallback
                profile = slots[.balanced] ?? FanCoolingPreset.balanced.factoryCurve.sanitized()
            }
        }
        return Snapshot(profile: profile, selection: selection, slots: slots, customPresets: customPresets)
    }

    static func save(slots: [FanCoolingPreset: FanCurveProfile], selection: CoolingPresetID) {
        var normalized: [FanCoolingPreset: FanCurveProfile] = [:]
        for preset in FanCoolingPreset.allCases {
            normalized[preset] = (slots[preset] ?? preset.factoryCurve).sanitized()
        }
        persist(slots: normalized, selection: selection, defaults: .standard)
    }

    // MARK: Private

    private static func resolvedSelection(defaults: UserDefaults) -> CoolingPresetID {
        let builtIn = resolvedBuiltInSelection(defaults: defaults)
        guard let token = defaults.string(forKey: selectionTokenKey),
              let selection = CoolingPresetID(token: token) else {
            return .builtIn(builtIn)
        }
        // An older build changed the built-in selection after this token was
        // written; the newer choice wins.
        if defaults.object(forKey: selectionKey) != nil,
           builtIn != (selection.builtInPreset ?? .balanced) {
            return .builtIn(builtIn)
        }
        return selection
    }

    private static func resolvedBuiltInSelection(defaults: UserDefaults) -> FanCoolingPreset {
        if let raw = defaults.object(forKey: selectionKey) as? Int,
           let preset = FanCoolingPreset(rawValue: raw) {
            return preset
        }
        // Legacy BuiltIn names → panel presets
        if let legacy = defaults.string(forKey: legacyBuiltInSelectionKey) {
            switch legacy {
            case "silent": return .silent
            case "aggressive": return .extreme
            case "standard": return .balanced
            default: break
            }
        }
        return .balanced
    }

    private static func loadSlots(
        from defaults: UserDefaults
    ) -> [FanCoolingPreset: FanCurveProfile] {
        // New key: rawValue Int as string
        if let data = defaults.data(forKey: slotsKey),
           let decoded = try? JSONDecoder().decode([String: FanCurveProfile].self, from: data) {
            var slots: [FanCoolingPreset: FanCurveProfile] = [:]
            for (raw, profile) in decoded {
                if let intKey = Int(raw), let preset = FanCoolingPreset(rawValue: intKey) {
                    slots[preset] = profile.sanitized()
                }
            }
            if !slots.isEmpty { return slots }
        }
        return [:]
    }

    private static func migratedSlots(
        from defaults: UserDefaults
    ) -> [FanCoolingPreset: FanCurveProfile] {
        var slots: [FanCoolingPreset: FanCurveProfile] = [:]
        for preset in FanCoolingPreset.allCases {
            slots[preset] = preset.factoryCurve.sanitized()
        }

        // Migrate old BuiltIn-keyed slots if present.
        if let data = defaults.data(forKey: legacySlotsKey),
           let decoded = try? JSONDecoder().decode([String: FanCurveProfile].self, from: data) {
            if let silent = decoded["silent"] { slots[.silent] = silent.sanitized() }
            if let standard = decoded["standard"] { slots[.balanced] = standard.sanitized() }
            if let aggressive = decoded["aggressive"] { slots[.extreme] = aggressive.sanitized() }
        } else if let data = defaults.data(forKey: legacyProfileKey),
                  let profile = try? JSONDecoder().decode(FanCurveProfile.self, from: data) {
            let sanitized = profile.sanitized()
            let target = resolvedBuiltInSelection(defaults: defaults)
            slots[target] = sanitized
        }
        return slots
    }

    private static func persist(
        slots: [FanCoolingPreset: FanCurveProfile],
        selection: CoolingPresetID?,
        defaults: UserDefaults
    ) {
        var payload: [String: FanCurveProfile] = [:]
        for preset in FanCoolingPreset.allCases {
            payload[String(preset.rawValue)] = (slots[preset] ?? preset.factoryCurve).sanitized()
        }
        do {
            let data = try JSONEncoder().encode(payload)
            defaults.set(data, forKey: slotsKey)
            if let selection {
                defaults.set(selection.token, forKey: selectionTokenKey)
                // Older builds only know built-ins; they see Balanced while a
                // custom preset is selected.
                let builtIn = selection.builtInPreset ?? .balanced
                defaults.set(builtIn.rawValue, forKey: selectionKey)
                if let active = try? JSONEncoder().encode(
                    payload[String(builtIn.rawValue)] ?? builtIn.factoryCurve
                ) {
                    defaults.set(active, forKey: legacyProfileKey)
                }
            }
            defaults.synchronize()
        } catch {
            NSLog("FanBar: failed to save cooling curves: %@", error.localizedDescription)
        }
    }
}
