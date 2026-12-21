import FanBarShared
import SwiftUI

extension ExternalDriveTemperatureDisplay {
    static func label(for value: Double?, unit: FanBarTemperatureUnit) -> String {
        value.map { unit.formatWhole(celsius: $0) } ?? MenuBarResourceSettingsCopy.unavailableBadge
    }
}

extension PanelResourceList {
    func startupVolumeTemperature(for disk: DiskVolumeUsage) -> Double? {
        // The legacy SMART fallback has no physical identity and may represent the selected external drive.
        guard externalDrive == nil, disk.id == "/", disk.isInternal else { return nil }
        return thermal?.ssdCelsius
    }
}

struct ExternalDriveTemperatureDetail: View {
    let drive: ExternalDriveTemperatureDisplay
    let unit: FanBarTemperatureUnit

    var body: some View {
        HStack(spacing: 8) {
            Text(drive.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            Text(ExternalDriveTemperatureDisplay.label(for: drive.reading.value, unit: unit))
                .foregroundColor(.secondary)
                .fixedSize()
        }
        .font(.system(size: 12).monospacedDigit())
        .accessibilityElement(children: .combine)
    }
}
