import Foundation

/// In-memory menu bar trends from the controller's existing two-second sample.
struct MenuBarThermalResources: Equatable, Sendable {
    private(set) var cpuCelsius: Double?
    private(set) var averageFanRPM: Int?
    private(set) var temperatureHistory: [Double] = []
    private(set) var fanHistory: [Double] = []
    private var lastSampleAt: Date?

    /// Explicit so Swift 6.0 still exposes a usable initializer when `lastSampleAt` is private.
    init(
        cpuCelsius: Double? = nil,
        averageFanRPM: Int? = nil,
        temperatureHistory: [Double] = [],
        fanHistory: [Double] = []
    ) {
        self.cpuCelsius = cpuCelsius
        self.averageFanRPM = averageFanRPM
        self.temperatureHistory = temperatureHistory
        self.fanHistory = fanHistory
    }

    mutating func record(thermal: ThermalReading?, fans: [FanReading], now: Date = Date()) {
        let sampledAt = thermal?.sampledAt ?? now
        if let lastSampleAt,
           !(0...MenuBarResourceSnapshot.maximumPowerHistoryGap).contains(sampledAt.timeIntervalSince(lastSampleAt)) {
            temperatureHistory.removeAll()
            fanHistory.removeAll()
        }
        lastSampleAt = sampledAt

        cpuCelsius = thermal?.cpuHottestCelsius.flatMap { (-50...150).contains($0) ? $0 : nil }
        let currentTotal = fans.reduce(0.0) { $0 + Double($1.currentRPM) }
        let maximumTotal = fans.reduce(0.0) { $0 + Double($1.maximumRPM) }
        let hasFanReading = !fans.isEmpty && fans.allSatisfy { $0.currentRPM >= 0 }
        averageFanRPM = hasFanReading ? Int(exactly: (currentTotal / Double(fans.count)).rounded()) : nil
        Self.append(cpuCelsius.map { $0 / 120 }, to: &temperatureHistory)
        let fanFraction = hasFanReading && maximumTotal > 0 ? currentTotal / maximumTotal : nil
        Self.append(fanFraction, to: &fanHistory)
    }

    private static func append(_ reading: Double?, to history: inout [Double]) {
        guard let reading else {
            history.removeAll()
            return
        }
        history.append(min(max(reading, 0), 1))
        if history.count > MenuBarResourceSnapshot.historySampleCount {
            history.removeFirst()
        }
    }
}
