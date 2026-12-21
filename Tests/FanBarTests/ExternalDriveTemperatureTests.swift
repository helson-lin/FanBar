import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

final class ExternalDriveTemperatureTests: XCTestCase {
    private typealias Drive = ExternalTemperatureDrive

    @MainActor
    func testDisabledOrCorruptSettingsDoNotDiscoverOrRead() async throws {
        let defaults = try makeDefaults()
        let backend = DriveBackend()
        defaults.set(Data([0, 1, 2]), forKey: ExternalDriveTemperaturePreferences.key)
        let monitor = ExternalDriveTemperatureMonitor(defaults: defaults, source: backend.source)
        monitor.refreshChoices()
        monitor.poll()
        XCTAssertFalse(defaults.bool(forKey: MenuBarResource.externalDriveTemperature.preferenceKey))
        XCTAssertNil(monitor.display)
        let discoveries = await backend.discoveries
        let reads = await backend.reads
        XCTAssertEqual(discoveries, 0)
        XCTAssertEqual(reads, [])
    }

    @MainActor
    func testOnlySuccessfulExplicitSelectionReplacesTheDisplayedDrive() async {
        let backend = DriveBackend()
        await backend.configure([Self.first, Self.second, Self.usb], results: [1: .celsius(0), 2: .invalid])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source)
        monitor.setEnabled(true)
        await wait { monitor.drives.count == 3 }

        monitor.select(Self.usb.id)
        XCTAssertNil(monitor.validatingID)
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(0) }
        XCTAssertEqual(monitor.display?.name, Self.first.name)
        XCTAssertEqual(monitor.display?.history, [0])

        monitor.select(Self.second.id)
        await wait { monitor.failedID == Self.second.id }
        XCTAssertEqual(monitor.display?.name, Self.first.name)
        XCTAssertEqual(monitor.display?.reading, .celsius(0))

        await backend.configure([Self.first, Self.second, Self.usb], results: [2: .celsius(40)])
        monitor.select(Self.second.id)
        await wait { monitor.display?.name == Self.second.name }
        XCTAssertEqual(monitor.display?.reading, .celsius(40))
        XCTAssertEqual(monitor.display?.history, [40.0 / 120])

        await backend.configure([Self.first, Self.second, Self.usb], results: [2: .failed])
        monitor.select(Self.second.id)
        await wait { monitor.display?.reading == .failed }
        XCTAssertEqual(monitor.display?.history, [])
        XCTAssertEqual(monitor.selectionID, Self.second.id)
        let reads = await backend.reads
        XCTAssertEqual(reads, [1, 2, 2, 2])
    }

    @MainActor
    func testReplugOnlyRestoresTheSamePhysicalDiskEvenIfBSDNameIsReused() async throws {
        let defaults = try makeDefaults()
        let backend = DriveBackend()
        await backend.configure([Self.first], results: [1: .celsius(41)])
        let monitor = ExternalDriveTemperatureMonitor(defaults: defaults, source: backend.source)
        monitor.setEnabled(true)
        await wait { monitor.drives == [Self.first] }
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }

        let different = Self.drive(id: 2, bsd: "disk4", name: Self.first.name, stable: "another")
        await backend.configure([different], results: [2: .celsius(76)])
        monitor.topologyChanged("disk4", connected: false)
        XCTAssertEqual(monitor.display?.reading, .disconnected)
        await wait { monitor.drives == [different] && !monitor.discovering }
        XCTAssertNil(monitor.selectionID)
        let readsAfterUnplug = await backend.reads
        XCTAssertEqual(readsAfterUnplug, [1])

        let original = Self.drive(id: 3, bsd: "disk9", name: Self.first.name, stable: "first")
        await backend.configure([different, original], results: [3: .celsius(49)])
        monitor.topologyChanged("disk9", connected: true)
        await wait { monitor.display?.reading == .celsius(49) }
        XCTAssertEqual(monitor.selectionID, 3)

        let relaunched = ExternalDriveTemperatureMonitor(defaults: defaults, source: backend.source)
        await wait { relaunched.display?.reading == .celsius(49) }
        XCTAssertEqual(relaunched.selectionID, 3)
    }

    @MainActor
    func testObservedDuplicateIdentityCannotTakeOverAfterTheSelectedDriveDisconnects() async {
        let backend = DriveBackend()
        await backend.configure([Self.first], results: [1: .celsius(41)])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source)
        monitor.setEnabled(true)
        await wait { monitor.drives == [Self.first] }
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }

        let duplicate = Self.drive(id: 3, bsd: "disk9", name: Self.first.name, stable: "first")
        await backend.configure([Self.first, duplicate], results: [3: .celsius(76)])
        monitor.topologyChanged("disk9", connected: true)
        await wait { monitor.drives.count == 2 && monitor.preferences.selection?.stableID == nil }
        XCTAssertEqual(monitor.selectionID, Self.first.id)

        await backend.configure([duplicate], results: [3: .celsius(76)])
        monitor.topologyChanged("disk4", connected: false)
        await wait { monitor.display?.reading == .disconnected && !monitor.discovering }
        XCTAssertNil(monitor.selectionID)
        let reads = await backend.reads
        XCTAssertEqual(reads, [1])
    }

    @MainActor
    func testArrivalBeforeUnplugCannotTakeOverWhenDiscoveryWasWaitingForSMART() async {
        await assertOverlappingArrivalCannotTakeOver(deliverDisappearance: true, reuseBSDName: false)
    }

    @MainActor
    func testArrivalCannotTakeOverWhenSMARTReportsUnplugBeforeDiskArbitration() async {
        await assertOverlappingArrivalCannotTakeOver(deliverDisappearance: false, reuseBSDName: false)
    }

    @MainActor
    func testEarlyArrivalReusingThePreviousBSDNameStillRequiresReselection() async {
        await assertOverlappingArrivalCannotTakeOver(deliverDisappearance: true, reuseBSDName: true)
    }

    @MainActor
    private func assertOverlappingArrivalCannotTakeOver(deliverDisappearance: Bool, reuseBSDName: Bool) async {
        let backend = DriveBackend()
        let clock = Clock()
        await backend.configure([Self.first], results: [1: .celsius(41)])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source, now: { clock.now })
        monitor.setEnabled(true)
        await wait { monitor.drives == [Self.first] }
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }

        await backend.suspendNextRead()
        clock.now = 30
        monitor.poll()
        await wait { await backend.reads == [1, 1] }
        let newBSDName = reuseBSDName ? Self.first.bsdName : "disk9"
        let duplicate = Self.drive(id: 3, bsd: newBSDName, name: Self.first.name, stable: "first")
        await backend.configure([duplicate], results: [3: .celsius(76)])
        monitor.topologyChanged(newBSDName, connected: true)
        if deliverDisappearance { monitor.topologyChanged("disk4", connected: false) }
        await backend.finishRead(deliverDisappearance ? .celsius(99) : .disconnected)

        await wait { monitor.drives == [duplicate] && monitor.preferences.selection?.stableID == nil }
        XCTAssertNil(monitor.selectionID)
        XCTAssertEqual(monitor.display?.reading, .disconnected)
        let reads = await backend.reads
        XCTAssertEqual(reads, [1, 1])
    }

    @MainActor
    func testPollingIsRateLimitedAndSleepingDropsLateResultsBeforeWake() async {
        let backend = DriveBackend()
        let clock = Clock()
        await backend.configure([Self.first], results: [1: .celsius(41)])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source, now: { clock.now })
        monitor.setEnabled(true)
        await wait { monitor.drives == [Self.first] }
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }

        await backend.suspendNextRead()
        clock.now = 29
        monitor.poll()
        let readsBeforeDue = await backend.reads
        XCTAssertEqual(readsBeforeDue, [1])
        clock.now = 30
        monitor.poll()
        await wait { await backend.reads == [1, 1] }

        monitor.handlePower(.willSleep)
        clock.now = 90
        monitor.poll()
        XCTAssertEqual(monitor.display?.reading, .notRead)
        monitor.handlePower(.didWake(.dark))
        monitor.handlePower(.didWake(.full))
        monitor.poll()
        let inFlight = await backend.reads
        XCTAssertEqual(inFlight, [1, 1])

        await backend.configure([Self.first], results: [1: .failed])
        await backend.finishRead(.celsius(99))
        await wait { monitor.display?.reading == .failed }
        let readsAfterWake = await backend.reads
        XCTAssertEqual(readsAfterWake, [1, 1, 1])
        monitor.setEnabled(false)
        clock.now = 200
        monitor.poll()
        XCTAssertNil(monitor.display)
        let readsWhileDisabled = await backend.reads
        XCTAssertEqual(readsWhileDisabled, [1, 1, 1])
    }

    @MainActor
    func testMenuBarTrendUsesOnlyActualSamplesFromTheLastMinute() async {
        let clock = Clock()
        let backend = DriveBackend()
        await backend.configure([Self.first], results: [1: .celsius(40)])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source, now: { clock.now })
        monitor.setEnabled(true)
        await wait { monitor.drives == [Self.first] }
        monitor.select(Self.first.id)
        await wait { monitor.display?.history == [40.0 / 120] }

        for (time, celsius) in [(33.0, 41.0), (66.0, 42.0)] {
            await backend.configure([Self.first], results: [1: .celsius(celsius)])
            clock.now = time
            monitor.poll()
            await wait { monitor.display?.reading == .celsius(celsius) }
        }
        XCTAssertEqual(monitor.display?.history, [41.0 / 120, 42.0 / 120])

        await backend.suspendNextRead()
        clock.now = 100
        monitor.poll()
        await wait { await backend.reads.count == 4 }
        XCTAssertEqual(monitor.display?.history, [42.0 / 120])
        clock.now = 127
        monitor.poll()
        XCTAssertEqual(monitor.display?.history, [])

        await backend.finishRead(.celsius(43))
        await wait { monitor.display?.history == [43.0 / 120] }
    }

    @MainActor
    func testLateReadingCannotReplaceValidatedSelectionAndDisableClearsDisplays() async {
        let backend = DriveBackend()
        let clock = Clock()
        await backend.configure([Self.first, Self.second], results: [1: .celsius(41), 2: .celsius(52)])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source, now: { clock.now })
        monitor.setEnabled(true)
        await wait { monitor.drives.count == 2 }
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }

        await backend.suspendNextRead()
        clock.now = 30
        monitor.poll()
        await wait { await backend.reads == [1, 1] }
        monitor.select(Self.second.id)
        await backend.finishRead(.celsius(99))
        await wait { monitor.display?.reading == .celsius(52) }
        XCTAssertEqual(monitor.display?.name, Self.second.name)

        monitor.setEnabled(false)
        XCTAssertNil(monitor.display)
        monitor.setEnabled(true)
        await wait { monitor.display?.reading == .celsius(52) }
        XCTAssertEqual(monitor.display?.name, Self.second.name)
    }

    @MainActor
    func testDisconnectingOldSelectionDoesNotDiscardAnotherDrivesValidation() async {
        let backend = DriveBackend()
        await backend.configure([Self.first, Self.second], results: [1: .celsius(41)])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source)
        monitor.setEnabled(true)
        await wait { monitor.drives.count == 2 }
        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }

        await backend.suspendNextRead()
        monitor.select(Self.second.id)
        await wait { await backend.reads == [1, 2] }
        await backend.configure([Self.second], results: [2: .celsius(52)])
        monitor.topologyChanged("disk4", connected: false)
        XCTAssertEqual(monitor.display?.reading, .disconnected)

        await backend.finishRead(.celsius(52))
        await wait { monitor.display?.reading == .celsius(52) }
        XCTAssertNil(monitor.validatingID)
        XCTAssertEqual(monitor.selectionID, Self.second.id)
    }

    @MainActor
    func testMergedMenuBarDisplaysCPUAndExternalDriveAsIndependentResources() throws {
        let defaults = try makeDefaults()
        defaults.set(true, forKey: MenuBarResource.cpuTemperature.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.externalDriveTemperature.preferenceKey)
        defaults.set(MenuBarResourceStyle.icon.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        let preferences = MenuBarResourcePreferences(defaults: defaults)
        var thermal = MenuBarThermalResources()
        thermal.record(
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 50, gpuCelsius: nil, cpuHottestCelsius: 65), fans: []
        )
        var snapshot = MenuBarResourceSnapshot(thermal: thermal, temperatureUnit: .fahrenheit)
        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(0), history: [0])
        let disk = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .sparkline)
        XCTAssertEqual(disk.valueText, "32°")
        XCTAssertEqual(disk.sparklineSamples, [0])
        let zeroFahrenheit = FanBarTemperatureUnit.fahrenheit.formatWhole(celsius: 0)
        XCTAssertTrue(disk.accessibilityTitle.hasSuffix("GM7, \(zeroFahrenheit)"))
        XCTAssertEqual(disk.accessibilityTitle, disk.toolTip)
        let diskWidth = MenuBarResourceRenderer.slotWidth(for: disk)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: .iconOnly, reading: nil)
        let merged = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly, composition: composition, isManual: false, snapshot: snapshot, preferences: preferences
        ))
        XCTAssertEqual(merged.items.map(\.resource), [.cpuTemperature, .externalDriveTemperature])
        XCTAssertEqual(merged.items.map(\.valueText), [FanBarTemperatureUnit.fahrenheit.formatWhole(celsius: 65), zeroFahrenheit])

        defaults.set(false, forKey: MenuBarResource.cpuTemperature.preferenceKey)
        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .failed)
        let onlyDisk = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly, composition: composition, isManual: false, snapshot: snapshot, preferences: preferences
        ))
        XCTAssertEqual(onlyDisk.items.map(\.resource), [.externalDriveTemperature])
        XCTAssertEqual(onlyDisk.items.first?.valueText, "—")
        let missing = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .sparkline)
        XCTAssertEqual(MenuBarResourceRenderer.slotWidth(for: missing), diskWidth)
    }

    func testNVMeMissingAndInvalidValuesDoNotBecomeZeroDegrees() throws {
        XCTAssertEqual(ExternalDriveTemperature.reading(kelvin: 0), .invalid)
        XCTAssertEqual(ExternalDriveTemperature.reading(kelvin: UInt16.max), .invalid)
        XCTAssertEqual(try XCTUnwrap(ExternalDriveTemperature.reading(kelvin: 273).value), -0.15, accuracy: 0.001)
        XCTAssertEqual(ExternalDriveTemperature.celsius(0).value, 0)
        XCTAssertNil(ExternalDriveTemperature.celsius(.nan).value)
    }

    func testExternalPhysicalProtocolAllowsNumericUSBPropertiesAndExcludesInternalAndVirtualDisks() {
        var properties: [String: Any] = [
            "Physical Interconnect Location": "External",
            "Physical Interconnect": "USB",
            "SCSI Logical Unit Number": 0,
        ]
        XCTAssertEqual(ExternalDriveTemperatureSource.externalTransport(in: properties), "USB")
        properties["Physical Interconnect"] = "Virtual Interface"
        XCTAssertNil(ExternalDriveTemperatureSource.externalTransport(in: properties))
        properties["Physical Interconnect"] = "PCI-Express"
        properties["Physical Interconnect Location"] = "Internal"
        XCTAssertNil(ExternalDriveTemperatureSource.externalTransport(in: properties))
    }

    @MainActor
    func testDiskDetailAddsOnePhysicalReadingAndKeepsItsPlaceOnFailure() {
        let usage = SystemUsage(disks: [
            DiskVolumeUsage(id: "/Volumes/One", name: "Partition One", isInternal: false, usedBytes: 100, totalBytes: 200),
            DiskVolumeUsage(id: "/Volumes/Two", name: "Partition Two", isInternal: false, usedBytes: 100, totalBytes: 200),
        ])
        func height(_ reading: ExternalDriveTemperature?) -> CGFloat {
            let view = PanelResourceList(
                usage: usage, thermal: nil, cpuHistory: [], gpuHistory: [], animates: false, modules: [.disk],
                expanded: .constant(.disk), temperatureUnit: .celsius,
                externalDrive: reading.map { ExternalDriveTemperatureDisplay(name: "GM7", reading: $0) }
            )
            return NSHostingView(rootView: view).fittingSize.height
        }
        let extraHeight = height(.celsius(41)) - height(nil)
        XCTAssertGreaterThan(extraHeight, 12)
        XCTAssertLessThan(extraHeight, 42)
        XCTAssertEqual(height(.celsius(41)), height(.failed), accuracy: 0.5)
    }

    @MainActor
    func testExternalDiskDetailDoesNotAttributeLegacySMARTFallbackToStartupVolume() {
        let startup = DiskVolumeUsage(id: "/", name: "Startup", isInternal: true, usedBytes: 100, totalBytes: 200)
        var panel = PanelResourceList(
            usage: SystemUsage(disks: [startup]),
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: nil, gpuCelsius: nil, ssdCelsius: 42),
            cpuHistory: [], gpuHistory: [], animates: false, modules: [.disk], expanded: .constant(.disk)
        )
        XCTAssertEqual(panel.startupVolumeTemperature(for: startup), 42)
        panel.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(42))
        XCTAssertNil(panel.startupVolumeTemperature(for: startup))
        XCTAssertEqual(panel.thermal?.ssdCelsius, 42)
    }

    @MainActor
    func testDiskPickerKeepsRoomForReadErrors() async {
        let backend = DriveBackend()
        await backend.configure([Self.first, Self.second, Self.usb], results: [1: .celsius(41), 2: .failed])
        let monitor = ExternalDriveTemperatureMonitor(source: backend.source)
        func height() -> CGFloat {
            NSHostingView(rootView: ExternalDriveTemperatureSettings(monitor: monitor).frame(width: 480)).fittingSize.height
        }
        monitor.setEnabled(true)
        await wait { monitor.drives.count == 3 }
        let chooserHeight = height()

        monitor.select(Self.first.id)
        await wait { monitor.display?.reading == .celsius(41) }
        XCTAssertEqual(height(), chooserHeight, accuracy: 1)
        monitor.select(Self.second.id)
        await wait { monitor.failedID == Self.second.id }
        XCTAssertGreaterThan(height(), chooserHeight + 12)
    }

    @MainActor
    func testPreviousTestBuildPreferenceMigratesWithoutEnablingCPUOrOverridingTheNewSwitch() async throws {
        let defaults = try makeDefaults()
        let legacy = #"{"enabled":true,"order":"driveFirst","selection":{"name":"First","stableID":"first"}}"#
        defaults.set(Data(legacy.utf8), forKey: ExternalDriveTemperaturePreferences.key)
        let backend = DriveBackend()
        await backend.configure([Self.first], results: [1: .celsius(41)])
        let monitor = ExternalDriveTemperatureMonitor(defaults: defaults, source: backend.source)
        await wait { monitor.display?.reading == .celsius(41) }
        XCTAssertFalse(defaults.bool(forKey: MenuBarResource.cpuTemperature.preferenceKey))
        XCTAssertTrue(defaults.bool(forKey: MenuBarResource.externalDriveTemperature.preferenceKey))

        monitor.setEnabled(false)
        let relaunched = ExternalDriveTemperatureMonitor(defaults: defaults, source: backend.source)
        XCTAssertFalse(defaults.bool(forKey: MenuBarResource.externalDriveTemperature.preferenceKey))
        XCTAssertEqual(relaunched.preferences.selection?.name, "First")
        XCTAssertNil(relaunched.display)
    }

    private func makeDefaults() throws -> UserDefaults {
        let suite = "ExternalDriveTemperatureTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }

    @MainActor
    private func wait(file: StaticString = #filePath, line: UInt = #line, _ condition: () async -> Bool) async {
        for _ in 0..<1_000 {
            if await condition() { return }
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
        XCTFail("Timed out waiting for drive monitor", file: file, line: line)
    }

    private static let first = drive(id: 1, bsd: "disk4", name: "First", stable: "first")
    private static let second = drive(id: 2, bsd: "disk5", name: "Second", stable: "second")
    private static let usb = Drive(
        id: 7, bsdName: "disk7", name: "USB bridge", capacity: 500, transport: "USB", stableID: nil, supportsSMART: false
    )

    private static func drive(id: UInt64, bsd: String, name: String, stable: String?) -> Drive {
        Drive(id: id, bsdName: bsd, name: name, capacity: 1_000, transport: "PCIe", stableID: stable, supportsSMART: true)
    }

    private final class Clock {
        var now: TimeInterval = 0
    }
}

private actor DriveBackend {
    private var devices: [ExternalTemperatureDrive] = []
    private var results: [UInt64: ExternalDriveTemperature] = [:]
    private var suspendNext = false
    private var suspended: CheckedContinuation<ExternalDriveTemperature, Never>?
    private(set) var reads: [UInt64] = []
    private(set) var discoveries = 0

    nonisolated var source: ExternalDriveTemperatureSource {
        ExternalDriveTemperatureSource(discover: { await self.discover() }, read: { await self.read($0) })
    }

    func configure(_ devices: [ExternalTemperatureDrive], results: [UInt64: ExternalDriveTemperature]) {
        self.devices = devices
        self.results = results
    }

    func suspendNextRead() {
        suspendNext = true
    }

    func finishRead(_ result: ExternalDriveTemperature) {
        suspended?.resume(returning: result)
        suspended = nil
    }

    private func discover() -> [ExternalTemperatureDrive] {
        discoveries += 1
        return devices
    }

    private func read(_ device: ExternalTemperatureDrive) async -> ExternalDriveTemperature {
        reads.append(device.id)
        if suspendNext {
            suspendNext = false
            return await withCheckedContinuation { suspended = $0 }
        }
        return results[device.id] ?? .failed
    }
}
