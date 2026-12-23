import AppKit
import FanBarShared
import SwiftUI

/// The master switch for every FanBar item in the menu bar.
///
/// Per-item settings (`MenuBarResourcePreferences`) and `MenuBarIconStyle`
/// decide what the items look like; this switch decides whether they exist at
/// all. It is stored as an ordinary `Bool` that defaults to `true`, so existing
/// installs keep their items without a migration.
enum MenuBarIconVisibility {
    static let preferenceKey = "fanbar.menuBarShowIcon"

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: preferenceKey) as? Bool ?? true
    }

    /// What the status item controller should do with its AppKit items.
    enum Change: Equatable {
        case install
        case remove
        case none
    }

    /// A refresh runs every two seconds, so only a real state change adds or
    /// removes items.
    static func change(isEnabled: Bool, isInstalled: Bool) -> Change {
        switch (isEnabled, isInstalled) {
        case (true, false): .install
        case (false, true): .remove
        case (true, true), (false, false): .none
        }
    }

    /// Where a "show the panel" request should land. The popover hangs from
    /// the primary status item's button, so without one (master switch off)
    /// the request falls back to Settings instead of silently doing nothing.
    enum PanelTarget: Equatable {
        case popover
        case settings
    }

    static func panelTarget(isEnabled: Bool, isInstalled: Bool) -> PanelTarget {
        isEnabled && isInstalled ? .popover : .settings
    }

    /// What the app should present at launch. With the master switch off a
    /// cold start (login item, Sparkle relaunch) has no menu bar item to
    /// reopen from, so Settings has to surface directly.
    enum LaunchPresentation: Equatable {
        case onboarding
        case settings
        case none
    }

    static func launchPresentation(
        hasCompletedOnboarding: Bool,
        isEnabled: Bool
    ) -> LaunchPresentation {
        if !hasCompletedOnboarding {
            return .onboarding
        }
        return isEnabled ? .none : .settings
    }
}

/// Master switch at the top of the Menu Bar settings card.
struct MenuBarShowIconToggle: View {
    @AppStorage(MenuBarIconVisibility.preferenceKey) private var isEnabled = true

    var body: some View {
        Toggle(isOn: $isEnabled) {
            SettingsRowText(
                title: fanBarText("在菜单栏显示 FanBar", "Show FanBar in the menu bar"),
                detail: fanBarText(
                    "关闭后隐藏 FanBar 的全部菜单栏项；再次打开 FanBar 可重新开启。",
                    "Off hides every FanBar menu bar item. Open FanBar again to bring this setting back."
                )
            )
        }
        .toggleStyle(.switch)
        .settingsRow()
    }
}

/// A quiet caption link under the Menu Bar settings footer, pointing to the
/// per-app "Allow in the Menu Bar" switch that macOS 26 added to System
/// Settings.
///
/// macOS does not tell an app when that switch is off: a hidden status item
/// reports the same `isVisible`, window and occlusion state as a visible one,
/// so a hint that only appeared while hidden could never be shown. The link is
/// therefore always offered while the master switch is on, and it stays one
/// caption line so the Menu Bar tab still fits without scrolling.
struct MenuBarVisibilityHint: View {
    @State private var isHovered = false

    var body: some View {
        let prefix = fanBarText("菜单栏里看不到 FanBar？", "Not seeing FanBar in the menu bar?")
        let link = fanBarText("打开系统设置 › 菜单栏控制…", "Open System Settings › Menu Bar Controls…")
        Button {
            if let url = FanBarLinks.menuBarSettings {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: 4) {
                // One concatenated `Text` lets a long translation shrink as a
                // single run instead of truncating one half; it also stays one
                // line so the Menu Bar tab keeps fitting the window.
                (Text(prefix) + Text(" ") + Text(link).foregroundColor(isHovered ? .accentColor : .secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Image(systemName: "arrow.up.right")
                    .foregroundColor(isHovered ? .accentColor : .secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .font(.system(size: 11))
        .foregroundColor(.secondary)
        .onHover { isHovered = $0 }
        .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(prefix) \(link)"))
        .accessibilityAddTraits(.isLink)
    }
}
