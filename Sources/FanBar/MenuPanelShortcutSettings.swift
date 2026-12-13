import AppKit
import FanBarShared
import SwiftUI

struct MenuPanelShortcutPresentation: Equatable {
    let detail: String
    let buttonTitle: String
    let buttonAccessibilityLabel: String
    let buttonAccessibilityValue: String
    let showsClearButton: Bool
    let clearAccessibilityLabel: String
    let showsRecordingPrompt: Bool

    init(shortcut: MenuPanelShortcut?, isRecording: Bool, registrationFailed: Bool) {
        detail = registrationFailed
            ? fanBarText("快捷键不可用，请选择其他组合。", "Shortcut unavailable. Choose another combination.")
            : fanBarText("在任意应用中打开或关闭面板。", "Open or close the panel from any app.")
        if isRecording {
            buttonTitle = fanBarText("取消", "Cancel")
            buttonAccessibilityLabel = fanBarText("取消录制快捷键", "Cancel shortcut recording")
            buttonAccessibilityValue = ""
        } else if let shortcut {
            buttonTitle = shortcut.display
            buttonAccessibilityLabel = fanBarText("更改快捷键", "Change shortcut")
            buttonAccessibilityValue = shortcut.accessibilityDisplay
        } else {
            buttonTitle = fanBarText("录制快捷键", "Record shortcut")
            buttonAccessibilityLabel = fanBarText("录制快捷键", "Record shortcut")
            buttonAccessibilityValue = ""
        }
        showsClearButton = shortcut != nil
        clearAccessibilityLabel = fanBarText("清除快捷键", "Clear shortcut")
        showsRecordingPrompt = isRecording
    }
}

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
        let presentation = MenuPanelShortcutPresentation(
            shortcut: manager.shortcut,
            isRecording: recorder.isRecording,
            registrationFailed: manager.registrationFailed
        )
        SettingsSection(title: fanBarText("快捷键", "Keyboard shortcut")) {
            HStack {
                SettingsRowText(
                    title: fanBarText("打开菜单栏面板", "Open menu bar panel"),
                    detail: presentation.detail
                )
                Button(presentation.buttonTitle) {
                    if recorder.isRecording {
                        recorder.cancel()
                    } else {
                        recorder.start()
                    }
                }
                .accessibilityLabel(presentation.buttonAccessibilityLabel)
                .accessibilityValue(presentation.buttonAccessibilityValue)
                if presentation.showsClearButton {
                    Button(fanBarText("清除", "Clear")) { recorder.clear() }
                        .accessibilityLabel(presentation.clearAccessibilityLabel)
                }
            }
            .settingsRow()
            if presentation.showsRecordingPrompt {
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
        .background(HostingWindowReader { recorder.attach(window: $0) })
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
        .onDisappear { recorder.cancel() }
    }
}

private struct HostingWindowReader: NSViewRepresentable {
    let onWindowChange: (NSWindow?) -> Void

    func makeNSView(context _: Context) -> WindowObserverView {
        let view = WindowObserverView()
        view.onWindowChange = onWindowChange
        return view
    }

    func updateNSView(_ view: WindowObserverView, context _: Context) {
        view.onWindowChange = onWindowChange
        view.reportWindowIfNeeded()
    }
}

private final class WindowObserverView: NSView {
    var onWindowChange: ((NSWindow?) -> Void)?
    private weak var lastReportedWindow: NSWindow?
    private var hasReported = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        reportWindowIfNeeded()
    }

    func reportWindowIfNeeded() {
        guard !hasReported || lastReportedWindow !== window else { return }
        hasReported = true
        lastReportedWindow = window
        onWindowChange?(window)
    }
}
