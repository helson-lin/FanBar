import AppKit
import FanBarShared
import SwiftUI

struct MenuPanelShortcutSettings: View {
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @ObservedObject private var manager: MenuPanelShortcutManager
    @StateObject private var recorder: MenuPanelShortcutRecorder

    init(manager: MenuPanelShortcutManager = .shared) {
        self.manager = manager
        _recorder = StateObject(wrappedValue: MenuPanelShortcutRecorder(manager: manager))
    }

    var body: some View {
        SettingsSection(title: fanBarText("快捷键", "Keyboard shortcut")) {
            HStack {
                SettingsRowText(
                    title: fanBarText("打开菜单栏面板", "Open menu bar panel"),
                    detail: manager.registrationFailed
                        ? fanBarText("快捷键不可用，请选择其他组合。", "Shortcut unavailable. Choose another combination.")
                        : fanBarText("在任意应用中打开或关闭面板。", "Open or close the panel from any app.")
                )
                Button(
                    recorder.isRecording ? fanBarText("取消", "Cancel")
                        : (manager.shortcut?.display ?? fanBarText("录制快捷键", "Record shortcut"))
                ) {
                    if recorder.isRecording {
                        recorder.cancel()
                    } else {
                        recorder.start()
                    }
                }
                if manager.shortcut != nil {
                    Button(fanBarText("清除", "Clear")) { manager.set(nil) }
                }
            }
            .settingsRow()
            if recorder.isRecording {
                Text(fanBarText(
                    "按下包含 Command、Option 或 Control 的组合键；按 Esc 取消。",
                    "Press a combination with Command, Option or Control; press Esc to cancel."
                ))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
        }
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
        .onDisappear { recorder.cancel() }
    }
}
