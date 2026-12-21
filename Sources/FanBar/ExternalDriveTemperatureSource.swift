import AppleSMC
import CryptoKit
import DiskArbitration
import Foundation
import IOKit

struct ExternalTemperatureDrive: Equatable, Identifiable, Sendable {
    let id: UInt64
    let bsdName: String
    let name: String
    let capacity: UInt64
    let transport: String
    let stableID: String?
    let supportsSMART: Bool
}

enum ExternalDriveTemperature: Equatable, Sendable {
    case notRead
    case disconnected
    case failed
    case invalid
    case celsius(Double)

    var value: Double? {
        if case .celsius(let value) = self, value.isFinite { return value }
        return nil
    }

    static func reading(kelvin: UInt16) -> Self {
        guard (173...473).contains(kelvin) else { return .invalid }
        return .celsius(Double(kelvin) - 273.15)
    }
}

struct ExternalDriveTemperatureSource: Sendable {
    var discover: @Sendable () async -> [ExternalTemperatureDrive]
    var read: @Sendable (ExternalTemperatureDrive) async -> ExternalDriveTemperature

    static let system = Self(
        discover: { await Task.detached(priority: .utility, operation: discoverPhysicalDisks).value },
        read: { drive in
            await Task.detached(priority: .utility) {
                var kelvin: UInt16 = 0
                let status = fanbar_nvme_temperature_for_service(drive.id, &kelvin)
                if status == KERN_SUCCESS { return ExternalDriveTemperature.reading(kelvin: kelvin) }
                return status == kIOReturnNoDevice ? .disconnected : .failed
            }.value
        }
    )

    private static func discoverPhysicalDisks() -> [ExternalTemperatureDrive] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(0, IOServiceMatching("IOBlockStorageDevice"), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }

        var devices: [(drive: ExternalTemperatureDrive, controllerID: UInt64?)] = []
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if let drive = physicalDisk(service) {
                devices.append((drive, drive.supportsSMART ? nvmeControllerID(service) : nil))
            }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        var seenControllers: Set<UInt64> = []
        return devices.sorted { ($0.drive.name, $0.drive.bsdName) < ($1.drive.name, $1.drive.bsdName) }.compactMap {
            if let controllerID = $0.controllerID, !seenControllers.insert(controllerID).inserted { return nil }
            return $0.drive
        }
    }

    private static func physicalDisk(_ service: io_service_t) -> ExternalTemperatureDrive? {
        let link = property(service, "Protocol Characteristics") as? [String: Any]
        guard let transport = externalTransport(in: link), let media = wholeMedia(service)
        else { return nil }

        let device = property(service, "Device Characteristics") as? [String: Any]
        let supportsSMART = property(service, "NVMe SMART Capable") as? Bool == true
        let model = (device?["Product Name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        var id: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(service, &id) == KERN_SUCCESS else { return nil }
        return ExternalTemperatureDrive(
            id: id, bsdName: media.name, name: model.flatMap { $0.isEmpty ? nil : $0 } ?? media.name,
            capacity: media.capacity, transport: transport,
            stableID: supportsSMART ? stableID(model: model, serial: device?["Serial Number"] as? String) : nil,
            supportsSMART: supportsSMART
        )
    }

    static func externalTransport(in properties: [String: Any]?) -> String? {
        guard properties?["Physical Interconnect Location"] as? String == "External",
              let transport = properties?["Physical Interconnect"] as? String, transport != "Virtual Interface"
        else { return nil }
        return transport
    }

    private static func wholeMedia(_ service: io_service_t) -> (name: String, capacity: UInt64)? {
        let driver = child(of: service, conformingTo: "IOBlockStorageDriver")
        guard driver != 0 else { return nil }
        defer { IOObjectRelease(driver) }
        let media = child(of: driver, conformingTo: "IOMedia")
        guard media != 0 else { return nil }
        defer { IOObjectRelease(media) }

        // The immediate whole media represents the physical device, before any partition or APFS volume services.
        guard property(media, "Whole") as? Bool == true,
              let name = property(media, "BSD Name") as? String,
              let size = (property(media, "Size") as? NSNumber)?.uint64Value, size > 0
        else { return nil }
        return (name, size)
    }

    private static func child(of parent: io_registry_entry_t, conformingTo type: String) -> io_registry_entry_t {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(parent, kIOServicePlane, &iterator) == KERN_SUCCESS else { return 0 }
        defer { IOObjectRelease(iterator) }
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if IOObjectConformsTo(service, type) != 0 { return service }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        return 0
    }

    private static func nvmeControllerID(_ service: io_service_t) -> UInt64? {
        var parent: io_registry_entry_t = 0
        guard IORegistryEntryGetParentEntry(service, kIOServicePlane, &parent) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(parent) }
        var id: UInt64 = 0
        // Native namespaces beneath one controller are media of one physical drive.
        guard IOObjectConformsTo(parent, "IONVMeController") != 0,
              IORegistryEntryGetRegistryEntryID(parent, &id) == KERN_SUCCESS
        else { return nil }
        return id
    }

    private static func property(_ service: io_service_t, _ key: String) -> CFTypeRef? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private static func stableID(model: String?, serial: String?) -> String? {
        guard let model, !model.isEmpty,
              let serial = serial?.trimmingCharacters(in: .whitespacesAndNewlines), !serial.isEmpty,
              serial.contains(where: { $0 != "0" })
        else { return nil }
        let bytes = Data("\(model)\u{0}\(serial)".utf8)
        return Data(SHA256.hash(data: bytes)).base64EncodedString()
    }
}

@MainActor
final class ExternalDriveTopologyObserver {
    private final class CallbackContext: Sendable {
        let handler: @MainActor @Sendable (String, Bool) -> Void

        init(handler: @escaping @MainActor @Sendable (String, Bool) -> Void) {
            self.handler = handler
        }
    }

    // Disk Arbitration delivers callbacks on the scheduled queue. Deinit may
    // unschedule from another thread, so keep the context alive for queued callbacks.
    private nonisolated(unsafe) let session: DASession
    private let callback: CallbackContext

    init?(handler: @escaping @MainActor @Sendable (String, Bool) -> Void) {
        guard let session = DASessionCreate(kCFAllocatorDefault) else { return nil }
        self.session = session
        callback = CallbackContext(handler: handler)

        let match = [
            kDADiskDescriptionMediaWholeKey as String: true,
            kDADiskDescriptionDeviceInternalKey as String: false,
        ] as CFDictionary
        let context = Unmanaged.passUnretained(callback).toOpaque()
        DARegisterDiskAppearedCallback(session, match, { disk, context in
            MainActor.assumeIsolated { ExternalDriveTopologyObserver.deliver(disk, context, connected: true) }
        }, context)
        DARegisterDiskDisappearedCallback(session, match, { disk, context in
            MainActor.assumeIsolated { ExternalDriveTopologyObserver.deliver(disk, context, connected: false) }
        }, context)
        DASessionSetDispatchQueue(session, .main)
    }

    nonisolated deinit {
        DASessionSetDispatchQueue(session, nil)
        DispatchQueue.main.async { [callback] in withExtendedLifetime(callback) {} }
    }

    private static func deliver(_ disk: DADisk, _ context: UnsafeMutableRawPointer?, connected: Bool) {
        guard let context, let name = DADiskGetBSDName(disk) else { return }
        Unmanaged<CallbackContext>.fromOpaque(context).takeUnretainedValue()
            .handler(String(cString: name), connected)
    }
}
