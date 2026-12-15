import XCTest
@testable import FanBar

final class MenuBarPowerHistoryTests: XCTestCase {
    @MainActor
    func testFanControllerRefreshAppendsMemoryHistoryAndBuildsPowerSnapshot() {
        let source = FakeFanReadingSource()
        var sampleIndex = 0
        let controller = FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: {
                sampleIndex += 1
                var usage = SystemUsage()
                usage.cpuFraction = 0.25
                usage.gpuFraction = 0.15
                usage.memory = MemoryBreakdown(
                    appBytes: UInt64(sampleIndex),
                    cachedBytes: 0,
                    compressedBytes: 0,
                    totalBytes: 100,
                    swapUsedBytes: nil
                )
                return usage
            },
            refreshInterval: nil
        )

        let initialSamples = sampleIndex
        for step in 1...35 {
            source.cpuCelsius = 55
            source.systemWatts = Double(15 + step)
            controller.refresh()
        }

        XCTAssertEqual(controller.memoryHistory.count, FanController.usageHistorySampleCount)
        let expectedFirst = Double(initialSamples + 35 - FanController.usageHistorySampleCount + 1) / 100.0
        let expectedLast = Double(initialSamples + 35) / 100.0
        XCTAssertEqual(controller.memoryHistory.first ?? -1, expectedFirst, accuracy: 0.0001)
        XCTAssertEqual(controller.memoryHistory.last ?? -1, expectedLast, accuracy: 0.0001)

        let snapshot = controller.menuBarResourceSnapshot
        XCTAssertEqual(snapshot.memoryHistory, controller.memoryHistory)
        XCTAssertEqual(snapshot.power?.watts, 50)
        XCTAssertTrue(snapshot.isAvailable(.power))
        XCTAssertEqual(snapshot.powerHistory.count, MenuBarResourceSnapshot.historySampleCount)
        XCTAssertEqual(snapshot.powerHistory.last ?? -1, 1.0, accuracy: 0.0001)
    }

    func testPowerHistoryUsesMinimum50WScaleAndAdaptsAbove50W() {
        let now = Date()
        let lowSamples = [20.0, 30.0, 40.0].enumerated().map { index, watts in
            ThermalReading(
                sampledAt: now.addingTimeInterval(Double(index - 2) * 2),
                cpuCelsius: 50,
                gpuCelsius: nil,
                systemWatts: watts
            )
        }
        let lowHistory = MenuBarResourceSnapshot.normalizedPowerHistory(from: lowSamples, now: now)
        XCTAssertEqual(lowHistory.count, 3)
        XCTAssertEqual(lowHistory[0], 0.4, accuracy: 0.0001)
        XCTAssertEqual(lowHistory[1], 0.6, accuracy: 0.0001)
        XCTAssertEqual(lowHistory[2], 0.8, accuracy: 0.0001)

        let highSamples = [40.0, 82.0, 60.0].enumerated().map { index, watts in
            ThermalReading(
                sampledAt: now.addingTimeInterval(Double(index - 2) * 2),
                cpuCelsius: 75,
                gpuCelsius: nil,
                systemWatts: watts
            )
        }
        let highHistory = MenuBarResourceSnapshot.normalizedPowerHistory(from: highSamples, now: now)
        XCTAssertEqual(highHistory.count, 3)
        // Peak 82 W rounds up to 90 W ceiling.
        XCTAssertEqual(highHistory[0], 40.0 / 90.0, accuracy: 0.0001)
        XCTAssertEqual(highHistory[1], 82.0 / 90.0, accuracy: 0.0001)
        XCTAssertEqual(highHistory[2], 60.0 / 90.0, accuracy: 0.0001)
    }

    func testPowerHistoryStopsAtMissingReadingsAndTimeGaps() {
        let now = Date()
        let samplesWithNil = [
            ThermalReading(sampledAt: now.addingTimeInterval(-8), cpuCelsius: 50, gpuCelsius: nil, systemWatts: 120),
            ThermalReading(sampledAt: now.addingTimeInterval(-6), cpuCelsius: 50, gpuCelsius: nil, systemWatts: nil),
            ThermalReading(sampledAt: now.addingTimeInterval(-2), cpuCelsius: 50, gpuCelsius: nil, systemWatts: 25),
            ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: 30),
        ]
        let afterNil = MenuBarResourceSnapshot.normalizedPowerHistory(from: samplesWithNil, now: now)
        XCTAssertEqual(afterNil, [0.5, 0.6])

        let samplesWithSleepGap = [
            ThermalReading(sampledAt: now.addingTimeInterval(-600), cpuCelsius: 50, gpuCelsius: nil, systemWatts: 120),
            ThermalReading(sampledAt: now.addingTimeInterval(-2), cpuCelsius: 50, gpuCelsius: nil, systemWatts: 20),
            ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: 25),
        ]
        let afterGap = MenuBarResourceSnapshot.normalizedPowerHistory(from: samplesWithSleepGap, now: now)
        XCTAssertEqual(afterGap, [0.4, 0.5])
    }

    func testStaleMissingAndOutOfRangePowerReadingsAreUnavailable() {
        let now = Date()
        let invalidCases: [(String, [ThermalReading])] = [
            ("empty", []),
            ("nil watts", [ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: nil)]),
            ("stale > 10s", [ThermalReading(sampledAt: now.addingTimeInterval(-15), cpuCelsius: 50, gpuCelsius: nil, systemWatts: 25)]),
            ("zero watts", [ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: 0)]),
            ("below minimum", [ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: 0.4)]),
            ("above maximum", [ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: 501)]),
            ("NaN", [ThermalReading(sampledAt: now, cpuCelsius: 50, gpuCelsius: nil, systemWatts: .nan)]),
        ]

        for (label, readings) in invalidCases {
            let snapshot = MenuBarResourceSnapshot.make(
                usage: SystemUsage(),
                temperatureHistory: readings,
                cpuHistory: [],
                memoryHistory: [],
                gpuHistory: [],
                now: now
            )
            XCTAssertNil(snapshot.power, label)
            XCTAssertFalse(snapshot.isAvailable(.power), label)
            XCTAssertTrue(snapshot.powerHistory.isEmpty, label)
            // CPU, memory, and GPU remain available even when power is missing.
            XCTAssertTrue(snapshot.isAvailable(.cpu), label)
            XCTAssertTrue(snapshot.isAvailable(.memory), label)
            XCTAssertTrue(snapshot.isAvailable(.gpu), label)
        }
    }
}
