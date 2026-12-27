import XCTest
@testable import FanBar

extension MemoryBreakdown {
    /// Simple fixtures for tests that only need a known utilization or pressure level.
    init(
        appBytes: UInt64, cachedBytes: UInt64, compressedBytes: UInt64, totalBytes: UInt64,
        swapUsedBytes: UInt64?, pressureLevel: MemoryPressureLevel? = nil
    ) {
        self.init(
            appBytes: appBytes, wiredBytes: 0, compressedBytes: compressedBytes,
            cachedBytes: cachedBytes, fileBackedBytes: cachedBytes,
            freeBytes: totalBytes - appBytes - compressedBytes - cachedBytes, totalBytes: totalBytes,
            swapUsedBytes: swapUsedBytes, pressureLevel: pressureLevel
        )
    }
}

extension SystemUsage {
    /// Reconstructed from the rounded 24 GB report. The named categories alone total 14.89 GB.
    static func memoryReportSample(pressure: MemoryPressureLevel = .normal) -> SystemUsage {
        var stats = vm_statistics64()
        stats.internal_page_count = 661_914
        stats.purgeable_count = 30_802
        stats.wire_count = 260_178
        stats.compressor_page_count = 84_541
        stats.external_page_count = 433_848
        stats.free_count = 51_774
        return SystemUsage(memory: SystemUsageReader.memoryBreakdown(
            statistics: stats, pageSize: 16_384, totalBytes: 24 * 1_073_741_824,
            swapUsedBytes: 0, pressureLevel: pressure
        ))
    }
}

final class SystemUsageReaderTests: XCTestCase {
    private let gibibyte: UInt64 = 1_073_741_824

    func testCPUFractionIsBusyShareOfTickDelta() {
        let previous = CPUTicks(user: 100, system: 50, idle: 800, nice: 0)
        let current = CPUTicks(user: 130, system: 60, idle: 900, nice: 10)

        // Busy +50 (user 30, system 10, nice 10) out of +150 total ticks.
        XCTAssertEqual(
            SystemUsageReader.cpuFraction(previous: previous, current: current) ?? -1,
            50.0 / 150.0,
            accuracy: 1e-9
        )
    }

    func testCPUFractionHandlesCounterWraparound() {
        let previous = CPUTicks(user: UInt32.max - 4, system: 0, idle: UInt32.max - 9, nice: 0)
        let current = CPUTicks(user: 5, system: 0, idle: 10, nice: 0)

        // Wrapped deltas are user +10 and idle +20.
        XCTAssertEqual(
            SystemUsageReader.cpuFraction(previous: previous, current: current) ?? -1,
            10.0 / 30.0,
            accuracy: 1e-9
        )
    }

    func testCPUFractionIsNilWithoutElapsedTicks() {
        let ticks = CPUTicks(user: 1, system: 2, idle: 3, nice: 4)
        XCTAssertNil(SystemUsageReader.cpuFraction(previous: ticks, current: ticks))
    }

    func testMenuBarIncludesPurgeableAndUnclassifiedMemoryInUsedRAM() throws {
        let usage = SystemUsage.memoryReportSample()
        let memory = try XCTUnwrap(usage.memory)
        XCTAssertEqual(memory.usedBytes, 1_087_242 * 16_384)
        XCTAssertEqual(MenuBarResource.memory.valueText(for: usage), "69%")
        XCTAssertEqual(PanelByteFormat.compact(memory.usedBytes), "16.6 GB")
        XCTAssertNil(MemoryPressureAssessment.assess(usage: usage))
    }

    func testMemoryBreakdownSeparatesWiredAndCountsPurgeableOnlyOnce() {
        var stats = vm_statistics64()
        stats.internal_page_count = 60
        stats.purgeable_count = 10
        stats.wire_count = 20
        stats.external_page_count = 15
        stats.compressor_page_count = 5
        stats.free_count = 90
        stats.speculative_count = 2 // Already included in free_count.

        let memory = SystemUsageReader.memoryBreakdown(
            statistics: stats, pageSize: 4096, totalBytes: 200 * 4096, swapUsedBytes: 123
        )

        XCTAssertEqual(memory.appBytes, 50 * 4096)
        XCTAssertEqual(memory.wiredBytes, 20 * 4096)
        XCTAssertEqual(memory.compressedBytes, 5 * 4096)
        XCTAssertEqual(memory.cachedBytes, 25 * 4096)
        XCTAssertEqual(memory.fileBackedBytes, 15 * 4096)
        XCTAssertEqual(memory.freeBytes, 90 * 4096)
        XCTAssertEqual(memory.usedBytes, 95 * 4096)
        XCTAssertEqual(memory.swapUsedBytes, 123)
        XCTAssertEqual(SystemUsage(memory: memory).memoryFraction, 0.475)
    }

    func testZeroUsedAndInconsistentPageTotalsRemainBounded() {
        var stats = vm_statistics64()
        stats.external_page_count = 20
        stats.free_count = 80
        func sample() -> MemoryBreakdown {
            SystemUsageReader.memoryBreakdown(statistics: stats, pageSize: 4096, totalBytes: 100 * 4096, swapUsedBytes: nil)
        }
        XCTAssertEqual(sample().usedBytes, 0)
        XCTAssertEqual(MenuBarResource.memory.valueText(for: SystemUsage(memory: sample())), "0%")

        stats.internal_page_count = 1
        stats.purgeable_count = 2
        stats.wire_count = 7
        stats.compressor_page_count = 4
        XCTAssertEqual(sample().appBytes, 0)
        XCTAssertEqual(sample().usedBytes, 11 * 4096)
        stats.free_count = 81
        stats.internal_page_count = 22
        XCTAssertEqual(sample().usedBytes, 31 * 4096)
        stats.free_count = .max
        stats.wire_count = .max
        XCTAssertEqual(sample().usedBytes, 100 * 4096)
    }

    func testCapacityThresholdsUseInstalledRAMWithoutTriggeringPressureAlerts() {
        for (available, level) in [(21, ResourceLevel.normal), (20, .elevated), (11, .elevated), (10, .critical)] {
            var stats = vm_statistics64()
            stats.free_count = UInt32(available)
            stats.internal_page_count = 70
            let memory = SystemUsageReader.memoryBreakdown(
                statistics: stats, pageSize: 4096, totalBytes: 100 * 4096, swapUsedBytes: 0, pressureLevel: .normal
            )
            XCTAssertEqual(ResourceLevel(memory: memory, startupDiskFreeBytes: nil), level)
            XCTAssertNil(MemoryPressureAssessment.assess(usage: SystemUsage(memory: memory)))
        }
    }

    func testDiskFractionIsCapacityWeighted() {
        let usage = SystemUsage(disks: [
            DiskVolumeUsage(id: "/", name: "Macintosh HD", isInternal: true, usedBytes: 300, totalBytes: 1_000),
            DiskVolumeUsage(id: "/Volumes/T7", name: "T7", isInternal: false, usedBytes: 90, totalBytes: 100)
        ])

        // 390 of 1,100 bytes, not the 63% average of 30% and 90%.
        XCTAssertEqual(usage.diskFraction ?? -1, 390.0 / 1_100.0, accuracy: 1e-9)
        XCTAssertEqual(usage.diskTotalBytes, 1_100)
    }

    func testFractionsAreNilWithoutData() {
        let usage = SystemUsage()
        XCTAssertNil(usage.memoryFraction)
        XCTAssertNil(usage.diskFraction)
        XCTAssertNil(usage.diskUsedBytes)
    }

    func testSampleReadsMemoryAndBootVolume() {
        // The first sample has no CPU baseline, but memory and disks come from the system on every call.
        let reader = SystemUsageReader()
        let first = reader.sample()
        XCTAssertNil(first.cpuFraction)
        XCTAssertTrue(first.cpuCoreFractions.isEmpty)
        XCTAssertGreaterThan(first.memory?.totalBytes ?? 0, 0)
        XCTAssertEqual(first.disks.first?.id, "/")

        let second = reader.sample()
        XCTAssertEqual(second.cpuCoreFractions.count, second.cpuCoreCount)
    }

    func testDiskRefreshHandlesBackwardClockJumpsAndPressureAcceleration() {
        let base = Date(timeIntervalSince1970: 10_000)
        let calm = MemoryBreakdown(
            appBytes: 4 * gibibyte, cachedBytes: 0, compressedBytes: 0, totalBytes: 16 * gibibyte,
            swapUsedBytes: 0, pressureLevel: .normal
        )
        let warning = MemoryBreakdown(
            appBytes: 4 * gibibyte, cachedBytes: 0, compressedBytes: 0, totalBytes: 16 * gibibyte,
            swapUsedBytes: 0, pressureLevel: .warning
        )

        XCTAssertTrue(SystemUsageReader.shouldRefreshDisks(lastSampledAt: nil, now: base, memory: calm))
        XCTAssertFalse(
            SystemUsageReader.shouldRefreshDisks(lastSampledAt: base, now: base.addingTimeInterval(29), memory: calm)
        )
        XCTAssertTrue(
            SystemUsageReader.shouldRefreshDisks(lastSampledAt: base, now: base.addingTimeInterval(30), memory: calm)
        )
        XCTAssertTrue(
            SystemUsageReader.shouldRefreshDisks(lastSampledAt: base, now: base.addingTimeInterval(4), memory: warning)
        )
        XCTAssertTrue(
            SystemUsageReader.shouldRefreshDisks(lastSampledAt: base, now: base.addingTimeInterval(-5), memory: calm)
        )
    }

    func testKernelPressureFloorAndMemoryOnlySamplingPreserveCPUBaselines() {
        XCTAssertNil(SystemUsageReader.applyingKernelPressureFloor(.critical, to: nil))

        let normal = MemoryBreakdown(
            appBytes: 4 * gibibyte, cachedBytes: 0, compressedBytes: 0, totalBytes: 16 * gibibyte,
            swapUsedBytes: 0, pressureLevel: .normal
        )
        let critical = MemoryBreakdown(
            appBytes: 4 * gibibyte, cachedBytes: 0, compressedBytes: 0, totalBytes: 16 * gibibyte,
            swapUsedBytes: 0, pressureLevel: .critical
        )
        XCTAssertEqual(SystemUsageReader.applyingKernelPressureFloor(.critical, to: normal)?.pressureLevel, .critical)
        XCTAssertEqual(SystemUsageReader.applyingKernelPressureFloor(.warning, to: critical)?.pressureLevel, .critical)
        XCTAssertEqual(SystemUsageReader.applyingKernelPressureFloor(.normal, to: normal)?.pressureLevel, .normal)

        let base = Date(timeIntervalSince1970: 10_000)
        let reader = SystemUsageReader()
        let existing = SystemUsage(cpuFraction: 0.42, cpuCoreFractions: [0.6, 0.2], gpuFraction: 0.15)
        let updated = reader.sampleMemoryAndDisks(mergingInto: existing, kernelPressureFloor: .critical, now: base)
        XCTAssertEqual(updated.cpuFraction, 0.42)
        XCTAssertEqual(updated.cpuCoreFractions, [0.6, 0.2])
        XCTAssertEqual(updated.gpuFraction, 0.15)
        XCTAssertEqual(updated.memory?.pressureLevel, .critical)
        XCTAssertEqual(updated.disks.first?.id, "/")

        let firstFull = reader.sample(now: base.addingTimeInterval(1))
        XCTAssertNil(firstFull.cpuFraction)
        XCTAssertTrue(firstFull.cpuCoreFractions.isEmpty)
    }
}

final class TemperatureChartRangeTests: XCTestCase {
    func testRangesAreTenThirtyAndSixtyMinutes() {
        XCTAssertEqual(TemperatureChartRange.allCases.map(\.duration), [600, 1800, 3600])
    }

    func testRetainedHistoryCoversLongestRange() {
        XCTAssertGreaterThanOrEqual(
            TemperatureChartTimeAxis.retainedDuration,
            TemperatureChartRange.allCases.map(\.duration).max() ?? 0
        )
    }

    func testDisplayRangeFollowsSelectedDuration() {
        let end = Date(timeIntervalSince1970: 1_000_000)
        let range = TemperatureChartTimeAxis.displayRange(
            lastSample: end,
            duration: TemperatureChartRange.oneHour.duration
        )
        XCTAssertEqual(range.lowerBound, end.addingTimeInterval(-3600))
        XCTAssertEqual(range.upperBound, end)
    }
}

final class HyperThreadMergingTests: XCTestCase {
    func testSiblingThreadsAverageIntoOneCore() {
        let merged = SystemUsageReader.mergingHyperThreadPairs([0.2, 0.4, 1.0, 0.0])
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged[0], 0.3, accuracy: 1e-9)
        XCTAssertEqual(merged[1], 0.5, accuracy: 1e-9)
    }

    func testOddCountKeepsTheLastThread() {
        let merged = SystemUsageReader.mergingHyperThreadPairs([0.2, 0.4, 0.9])
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged[1], 0.9, accuracy: 1e-9)
    }

    func testEmptyStaysEmpty() {
        XCTAssertTrue(SystemUsageReader.mergingHyperThreadPairs([]).isEmpty)
    }
}
