import FanBarShared
import SwiftUI

/// Settings section for memory pressure and swap/disk precursor notifications.
struct MemoryPressureAlertSettingsSection: View {
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @ObservedObject var controller: FanController
    var showsSectionChrome = true

    var body: some View {
        Group {
            if showsSectionChrome {
                SettingsSection(title: fanBarText("内存压力提醒", "Memory pressure alerts")) {
                    alertRows
                }
            } else {
                alertRows
            }
        }
        .onChange(of: controller.memoryPressureNotificationsEnabled) { _ in
            SettingsChrome.requestWindowRefit()
        }
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }

    @ViewBuilder
    private var alertRows: some View {
        Toggle(
            isOn: Binding(
                get: { controller.memoryPressureNotificationsEnabled },
                set: { controller.setMemoryPressureNotificationsEnabled($0) }
            )
        ) {
            SettingsRowText(
                title: fanBarText("内存压力过高时通知我", "Notify me when memory pressure is high"),
                detail: fanBarText(
                    "同一次高压只提醒一次，含 Swap 与磁盘预警",
                    "Once per pressure episode, including swap and disk risk"
                )
            )
        }
        .toggleStyle(.switch)
        .help(fanBarText(
            "压力恢复正常后重置。严重时面板会同时显示提示条。",
            "Resets after pressure returns to normal. The panel also shows a critical banner."
        ))
        .disabled(controller.isRequestingMemoryAlertPermission)
        .settingsRow()

        if SettingsDisclosureRules.showsMemoryAlertChildren(enabled: controller.memoryPressureNotificationsEnabled) {
            SettingsChrome.rowDivider
            sensitivityRow
                .settingsChildRow()
            SettingsChrome.rowDivider
            AlertSoundRow(
                sound: controller.memoryPressureAlertSound,
                isEnabled: controller.memoryPressureNotificationsEnabled,
                onSelect: controller.setMemoryPressureAlertSound,
                onPreview: controller.previewMemoryPressureAlertSound,
                appliesRowChrome: false
            )
            .settingsChildRow()
        }
    }

    private var sensitivityRow: some View {
        HStack(spacing: 12) {
            SettingsRowText(
                title: fanBarText("提醒时机", "Alert level"),
                detail: controller.memoryPressureAlertSensitivity.detail
            )
            Spacer(minLength: 12)
            Picker(
                fanBarText("提醒时机", "Alert level"),
                selection: Binding(
                    get: { controller.memoryPressureAlertSensitivity },
                    set: { controller.setMemoryPressureAlertSensitivity($0) }
                )
            ) {
                ForEach(MemoryPressureAlertSensitivity.allCases) { sensitivity in
                    Text(sensitivity.title).tag(sensitivity)
                }
            }
            .labelsHidden()
            .id(languageRawValue)
            .fixedSize()
        }
    }
}
