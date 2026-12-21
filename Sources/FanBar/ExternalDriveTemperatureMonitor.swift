import Combine
import Darwin
import FanBarShared
import Foundation

struct ExternalDriveTemperatureSelection: Codable, Equatable {
    var name: String
    let stableID: String?
}

struct ExternalDriveTemperaturePreferences: Codable, Equatable {
    static let key = "fanbar.externalDriveTemperature"

    var selection: ExternalDriveTemperatureSelection?

    private struct LegacySwitch: Decodable {
        let enabled: Bool
    }

    static func migrateSwitch(in defaults: UserDefaults) {
        let switchKey = MenuBarResource.externalDriveTemperature.preferenceKey
        guard defaults.object(forKey: switchKey) == nil, let data = defaults.data(forKey: key),
              let legacy = try? JSONDecoder().decode(LegacySwitch.self, from: data)
        else { return }
        defaults.set(legacy.enabled, forKey: switchKey)
    }

    static func load(from defaults: UserDefaults) -> Self {
        guard let data = defaults.data(forKey: key),
              let saved = try? JSONDecoder().decode(Self.self, from: data),
              saved.selection?.name.isEmpty != true
        else { return Self() }
        return saved
    }
}

struct ExternalDriveTemperatureDisplay: Equatable, Sendable {
    let name: String
    let reading: ExternalDriveTemperature
    var history: [Double] = []
}

@MainActor
final class ExternalDriveTemperatureMonitor: ObservableObject {
    static let sampleInterval: TimeInterval = 30
    private static let trendWindow: TimeInterval = 60

    @Published private(set) var preferences: ExternalDriveTemperaturePreferences
    @Published private(set) var display: ExternalDriveTemperatureDisplay?
    @Published private(set) var drives: [ExternalTemperatureDrive] = []
    @Published private(set) var validatingID: UInt64?
    @Published private(set) var failedID: UInt64?
    @Published private(set) var discovering = false

    private let defaults: UserDefaults?
    private let source: ExternalDriveTemperatureSource
    private let now: () -> TimeInterval
    private let observeTopology: Bool
    private var observer: ExternalDriveTopologyObserver?
    private var defaultsObserver: NotificationObserverToken?
    private var enabled = false
    private var sleeping = false
    private var needsDiscovery = false
    private var workInProgress = false
    private var generation: UInt64 = 0
    private var validationGeneration: UInt64 = 0
    private var selectedID: UInt64?
    private var validatedDrive: ExternalTemperatureDrive?
    private var pendingValidation: ExternalTemperatureDrive?
    private var uninspectedArrivals: Set<String> = []
    private var arrivalsOverlappingSelection: Set<String> = []
    private var lastDiscovery: TimeInterval?
    private var lastSample: TimeInterval?
    private var reading: ExternalDriveTemperature = .notRead
    private var samples: [(time: TimeInterval, value: Double)] = []

    init(
        defaults: UserDefaults? = nil,
        source: ExternalDriveTemperatureSource = .system,
        now: @escaping () -> TimeInterval = { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1_000_000_000 },
        observeTopology: Bool = false
    ) {
        self.defaults = defaults
        self.source = source
        self.now = now
        self.observeTopology = observeTopology
        preferences = defaults.map(ExternalDriveTemperaturePreferences.load) ?? ExternalDriveTemperaturePreferences()
        if let defaults {
            ExternalDriveTemperaturePreferences.migrateSwitch(in: defaults)
            defaultsObserver = NotificationObserverToken(name: UserDefaults.didChangeNotification) { [weak self] _ in
                Task { @MainActor in self?.syncEnabledPreference() }
            }
            syncEnabledPreference()
        }
    }

    private var active: Bool { enabled && !sleeping }

    var selectionID: UInt64? { selectedID }

    private func syncEnabledPreference() {
        guard let defaults else { return }
        setEnabled(defaults.bool(forKey: MenuBarResource.externalDriveTemperature.preferenceKey))
    }

    func setEnabled(_ enabled: Bool) {
        guard self.enabled != enabled else { return }
        self.enabled = enabled
        let key = MenuBarResource.externalDriveTemperature.preferenceKey
        if let defaults, defaults.bool(forKey: key) != enabled { defaults.set(enabled, forKey: key) }
        syncActivity()
    }

    func refreshChoices() {
        guard active else { return }
        needsDiscovery = true
        poll()
    }

    func select(_ id: UInt64) {
        guard active, let drive = drives.first(where: { $0.id == id && $0.supportsSMART }) else { return }
        validationGeneration &+= 1
        validatingID = id
        failedID = nil
        pendingValidation = drive
        poll()
    }

    func handlePower(_ event: SystemPowerEvent) {
        switch event {
        case .willSleep: sleeping = true
        case .didWake(.full): sleeping = false
        default: return
        }
        syncActivity()
    }

    func topologyChanged(_ bsdName: String, connected: Bool) {
        guard active else { return }
        if connected {
            uninspectedArrivals.insert(bsdName)
        } else {
            if validatedDrive?.bsdName == bsdName {
                arrivalsOverlappingSelection.formUnion(uninspectedArrivals)
                validatedDrive = nil
                selectedID = nil
                invalidate(.disconnected)
            }
            uninspectedArrivals.remove(bsdName)
            if let verifying = drives.first(where: { $0.id == validatingID }), verifying.bsdName == bsdName {
                cancelValidation()
            }
            drives.removeAll { $0.bsdName == bsdName }
        }
        refreshChoices()
    }

    private func syncActivity() {
        cancelValidation()
        invalidate(.notRead)
        needsDiscovery = active
        if active {
            if observeTopology, observer == nil {
                observer = ExternalDriveTopologyObserver { [weak self] name, connected in
                    self?.topologyChanged(name, connected: connected)
                }
            }
        } else {
            observer = nil
            drives = []
        }
        poll()
    }

    private func cancelValidation() {
        pendingValidation = nil
        validatingID = nil
        failedID = nil
        validationGeneration &+= 1
    }

    private func invalidate(_ state: ExternalDriveTemperature) {
        generation &+= 1
        lastSample = nil
        reading = state
        samples.removeAll()
        publishDisplay()
    }

    func poll() {
        guard active else { return }
        let time = now()
        if let first = samples.first, time - first.time > Self.trendWindow {
            discardExpiredSamples(at: time)
            publishDisplay()
        }
        guard !workInProgress else { return }
        if needsDiscovery || shouldSearchForMissingSelection {
            discover()
        } else if let drive = pendingValidation {
            pendingValidation = nil
            if drives.contains(where: { $0.id == drive.id }) {
                read(drive, validating: true)
            } else {
                cancelValidation()
            }
        } else if let drive = validatedDrive,
                  lastSample.map({ now() - $0 >= Self.sampleInterval }) ?? true {
            read(drive, validating: false)
        }
    }

    private var shouldSearchForMissingSelection: Bool {
        preferences.selection?.stableID != nil && validatedDrive == nil
            && (lastDiscovery.map { now() - $0 >= Self.sampleInterval } ?? true)
    }

    private func discover() {
        needsDiscovery = false
        lastDiscovery = now()
        workInProgress = true
        discovering = true
        let token = generation
        Task { [weak self, source] in
            let devices = await source.discover()
            guard let self else { return }
            self.discovering = false
            self.workInProgress = false
            if token == self.generation, self.active, !self.needsDiscovery {
                self.applyInventory(devices)
            } else if self.active, token != self.generation {
                self.needsDiscovery = true
            }
            self.poll()
        }
    }

    private func applyInventory(_ devices: [ExternalTemperatureDrive]) {
        drives = devices
        let eligible = devices.filter(\.supportsSMART)
        let connected = eligible.first { $0.id == selectedID }
        if selectedID != nil, connected == nil {
            // IOKit enumeration can observe a removal before Disk Arbitration delivers its callback.
            arrivalsOverlappingSelection.formUnion(uninspectedArrivals)
        }
        let saved = uniqueSavedDrive(in: eligible)
        let resolved = connected ?? saved
        uninspectedArrivals.removeAll()
        arrivalsOverlappingSelection.removeAll()
        guard let resolved else {
            selectedID = nil
            validatedDrive = nil
            if preferences.selection != nil { invalidate(.disconnected) }
            return
        }
        let changedConnection = resolved.id != validatedDrive?.id
        selectedID = resolved.id
        validatedDrive = resolved
        if preferences.selection?.name != resolved.name {
            preferences.selection?.name = resolved.name
            savePreferences()
        }
        if changedConnection { invalidate(.notRead) }
        publishDisplay()
    }

    private func uniqueSavedDrive(in eligible: [ExternalTemperatureDrive]) -> ExternalTemperatureDrive? {
        guard let selection = preferences.selection, let identity = selection.stableID else { return nil }
        let matches = eligible.filter { $0.stableID == identity }
        if matches.count > 1 || matches.contains(where: { arrivalsOverlappingSelection.contains($0.bsdName) }) {
            // Once a duplicate is known, even a future single match could be the other physical disk.
            preferences.selection = ExternalDriveTemperatureSelection(name: selection.name, stableID: nil)
            savePreferences()
            return nil
        }
        return matches.first
    }

    private func read(_ drive: ExternalTemperatureDrive, validating: Bool) {
        workInProgress = true
        let started = now()
        if !validating { lastSample = started }
        let token = validating ? validationGeneration : generation
        Task { [weak self, source] in
            let result = await source.read(drive)
            guard let self else { return }
            self.workInProgress = false
            let current = validating ? self.validationGeneration : self.generation
            if token == current, self.active {
                self.receive(result, from: drive, validating: validating, started: started)
            }
            self.poll()
        }
    }

    private func receive(
        _ result: ExternalDriveTemperature, from drive: ExternalTemperatureDrive, validating: Bool, started: TimeInterval
    ) {
        if validating {
            validatingID = nil
            if result.value != nil {
                guard drives.contains(where: { $0.id == drive.id }) else { return }
                acceptSelection(drive)
            } else {
                failedID = drive.id
                guard drive.id == selectedID else { return }
            }
            lastSample = started
        }
        reading = result
        if let value = result.value {
            let sampledAt = now()
            discardExpiredSamples(at: sampledAt)
            samples.append((sampledAt, min(max(value / 120, 0), 1)))
        } else {
            samples.removeAll()
        }
        publishDisplay()
        if result == .disconnected {
            arrivalsOverlappingSelection.formUnion(uninspectedArrivals)
            needsDiscovery = true
        }
    }

    private func discardExpiredSamples(at time: TimeInterval) {
        samples.removeAll { time - $0.time > Self.trendWindow }
    }

    private func acceptSelection(_ drive: ExternalTemperatureDrive) {
        let unique = drives.filter { $0.stableID != nil && $0.stableID == drive.stableID }.count == 1
        let selection = ExternalDriveTemperatureSelection(name: drive.name, stableID: unique ? drive.stableID : nil)
        preferences.selection = selection
        if selectedID != drive.id { samples.removeAll() }
        selectedID = drive.id
        validatedDrive = drive
        arrivalsOverlappingSelection.removeAll()
        savePreferences()
    }

    private func savePreferences() {
        guard let defaults, let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: ExternalDriveTemperaturePreferences.key)
    }

    private func publishDisplay() {
        let updated = (enabled ? preferences.selection : nil).map {
            ExternalDriveTemperatureDisplay(name: $0.name, reading: reading, history: samples.map(\.value))
        }
        if display != updated { display = updated }
    }
}
