import FanBarShared
import SwiftUI

struct ExternalDriveTemperatureSettings: View {
    @ObservedObject var monitor: ExternalDriveTemperatureMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            drivePicker
            if let failedID = monitor.failedID,
               let drive = monitor.drives.first(where: { $0.id == failedID }) {
                retryRow(drive)
            }
        }
        .settingsRow()
        .onAppear(perform: monitor.refreshChoices)
    }

    private var drivePicker: some View {
        HStack(spacing: 8) {
            Text(fanBarText("外接盘", "External drive"))
            Spacer(minLength: 8)
            Menu {
                ForEach(monitor.drives) { drive in
                    Button {
                        monitor.select(drive.id)
                    } label: {
                        if drive.id == monitor.selectionID {
                            Label(driveLabel(drive), systemImage: "checkmark")
                        } else {
                            Text(driveLabel(drive))
                        }
                    }
                    .disabled(!drive.supportsSMART)
                }
                Button(fanBarText("重新查找外接盘", "Find external drives again"), action: monitor.refreshChoices)
            } label: {
                Text(pickerLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(fanBarText("外接盘", "External drive"))
            .accessibilityValue(pickerLabel)
        }
    }

    private var pickerLabel: String {
        if monitor.validatingID != nil { return fanBarText("正在读取外接盘温度…", "Reading external drive temperature…") }
        if let connected = monitor.drives.first(where: { $0.id == monitor.selectionID }) {
            return driveLabel(connected)
        }
        if let selection = monitor.preferences.selection {
            return "\(selection.name) · \(MenuBarResourceSettingsCopy.unavailableBadge)"
        }
        if monitor.discovering { return fanBarText("正在查找外接盘…", "Finding external drives…") }
        if monitor.drives.isEmpty { return fanBarText("未找到外接盘", "No external drives found") }
        return fanBarText("选择外接盘", "Choose an external drive")
    }

    private func driveLabel(_ drive: ExternalTemperatureDrive) -> String {
        let duplicates = monitor.drives.filter { $0.name == drive.name }
        let capacity = ByteCountFormatter.string(fromByteCount: Int64(clamping: drive.capacity), countStyle: .decimal)
        let name = duplicates.count > 1
            ? "\(drive.name) · \(capacity) · \(drive.transport) · \(drive.bsdName)"
            : drive.name
        return drive.supportsSMART ? name : "\(name) · \(MenuBarResourceSettingsCopy.unavailableBadge)"
    }

    private func retryRow(_ drive: ExternalTemperatureDrive) -> some View {
        HStack(spacing: 8) {
            Text(fanBarFormat("无法读取 %@ 的温度", "Could not read the temperature of %@", drive.name))
                .foregroundColor(.secondary)
            Spacer(minLength: 8)
            Button(fanBarText("重试", "Retry")) { monitor.select(drive.id) }
        }
    }
}
