import AppKit
import FanBarShared
import SwiftUI

enum MenuBarDisplayMode: String, CaseIterable {
    case iconOnly
    case cpuTemperature
    case fanSpeed
    case temperatureAndFanSpeed
    case temperatureOverFanSpeed

    static let preferenceKey = "fanbar.menuBarDisplayMode"
    static let defaultMode = MenuBarDisplayMode.iconOnly

    /// Two lines must fit the 22pt menu bar, so the stacked mode uses the
    /// compact size system extras use for two-row readouts.
    static let stackedFontSize: CGFloat = 9

    var thermalResources: [MenuBarResource] {
        switch self {
        case .iconOnly: []
        case .cpuTemperature: [.cpuTemperature]
        case .fanSpeed: [.fanSpeed]
        case .temperatureAndFanSpeed, .temperatureOverFanSpeed: [.cpuTemperature, .fanSpeed]
        }
    }
}

/// The single source of truth for both the real menu bar label and its settings preview.
struct MenuBarStatusLabel: View {
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @AppStorage(FanBarTemperatureUnit.preferenceKey)
    private var temperatureUnitRawValue = FanBarTemperatureUnit.defaultValue

    @ObservedObject var controller: FanController
    let displayMode: MenuBarDisplayMode
    @AppStorage(MenuBarIconStyle.preferenceKey)
    private var iconStyleRawValue = MenuBarIconStyle.defaultStyle.rawValue

    private var temperatureUnit: FanBarTemperatureUnit {
        FanBarTemperatureUnit.resolved(rawValue: temperatureUnitRawValue)
    }

    private var iconStyle: MenuBarIconStyle {
        MenuBarIconStyle(rawValue: iconStyleRawValue) ?? .defaultStyle
    }

    var body: some View {
        HStack(spacing: 4) {
            if composition.showsGlyph {
                Image(nsImage: iconStyle.image(isManual: controller.isManualStatus))
                    .renderingMode(.template)
                    .foregroundColor(.primary)
            }

            if displayMode == .temperatureOverFanSpeed {
                VStack(alignment: .leading, spacing: -1) {
                    Text(temperatureText)
                    Text(fanSpeedText)
                }
                .font(.system(size: MenuBarDisplayMode.stackedFontSize, weight: .medium).monospacedDigit())
            } else if let text = composition.text {
                Text(text)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
            }
        }
        .accessibilityLabel(accessibilityText)
        .help(controller.temperatureHistory.last?.cpuTemperatureSummary(in: temperatureUnit) ?? "FanBar")
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }

    private var composition: MenuBarStatusComposition {
        MenuBarStatusComposition.make(style: iconStyle, displayMode: displayMode, reading: statusText)
    }

    private var statusText: String? {
        switch displayMode {
        case .iconOnly:
            nil
        case .cpuTemperature:
            temperatureText
        case .fanSpeed:
            fanSpeedText
        case .temperatureAndFanSpeed, .temperatureOverFanSpeed:
            "\(temperatureText) · \(fanSpeedText)"
        }
    }

    private var temperatureText: String {
        guard let temperature = controller.temperatureHistory.last?.cpuDisplayCelsius else { return "—°" }
        return temperatureUnit.formatCompact(celsius: temperature)
    }

    private var fanSpeedText: String {
        guard !controller.fans.isEmpty else { return "— RPM" }
        let total = controller.fans.map(\.currentRPM).reduce(0, +)
        let average = Int((Double(total) / Double(controller.fans.count)).rounded())
        return FanBarNumberFormatter.grouped(average)
    }

    var accessibilityText: String {
        if let issue = controller.fanControlIssue {
            return fanBarFormat("FanBar，%@", "FanBar, %@", issue.title.text)
        }
        guard let statusText else {
            return fanBarFormat(
                "FanBar，%@模式",
                "FanBar, %@ mode",
                controller.mode == .automatic
                    ? fanBarText("自动", "automatic")
                    : fanBarText("手动", "manual")
            )
        }
        return fanBarFormat("FanBar，%@", "FanBar, %@", statusText)
    }
}

/// Optional menu bar resource items. Missing preferences deliberately default to off.
enum MenuBarResource: String, CaseIterable {
    case cpu, memory, gpu, power, cpuTemperature, externalDriveTemperature, fanSpeed

    var preferenceKey: String { "fanbar.menuBarResource.\(rawValue)" }
    var stylePreferenceKey: String { "\(preferenceKey).style" }

    /// A shared template glyph keeps the settings preview and status item identical.
    var icon: NSImage {
        let resource = self
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            resource.drawIcon()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func drawIcon() {
        switch self {
        case .cpu:
            Self.drawCPUIcon()
        case .memory:
            Self.drawMemoryIcon()
        case .gpu:
            Self.drawGPUIcon()
        case .power:
            Self.drawPowerIcon()
        case .cpuTemperature:
            Self.drawSymbol("thermometer")
        case .externalDriveTemperature:
            Self.drawSymbol("internaldrive")
        case .fanSpeed:
            Self.drawSymbol(FanBarSymbols.fan)
        }
    }

    static func fittedSymbolRect(for symbolSize: NSSize) -> NSRect? {
        guard symbolSize.width.isFinite, symbolSize.height.isFinite,
              symbolSize.width > 0, symbolSize.height > 0 else {
            return nil
        }
        let scale = 13 / max(symbolSize.width, symbolSize.height)
        let size = NSSize(width: symbolSize.width * scale, height: symbolSize.height * scale)
        return NSRect(x: (14 - size.width) / 2, y: (14 - size.height) / 2, width: size.width, height: size.height)
    }

    private static func drawSymbol(_ name: String) {
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil),
              let rect = fittedSymbolRect(for: symbol.size) else { return }
        symbol.draw(in: rect)
    }

    private static func strokeLine(_ start: NSPoint, _ end: NSPoint) {
        let path = NSBezierPath()
        path.lineWidth = 1.1
        path.lineCapStyle = .round
        path.move(to: start)
        path.line(to: end)
        path.stroke()
    }

    private static func drawCPUIcon() {
        let outline = NSBezierPath(roundedRect: NSRect(x: 3, y: 3, width: 8, height: 8), xRadius: 1.6, yRadius: 1.6)
        outline.lineWidth = 1.1
        outline.stroke()
        for position in [5.0, 9.0] {
            strokeLine(NSPoint(x: position, y: 1.5), NSPoint(x: position, y: 3))
            strokeLine(NSPoint(x: position, y: 11), NSPoint(x: position, y: 12.5))
            strokeLine(NSPoint(x: 1.5, y: position), NSPoint(x: 3, y: position))
            strokeLine(NSPoint(x: 11, y: position), NSPoint(x: 12.5, y: position))
        }
        NSBezierPath(roundedRect: NSRect(x: 5.25, y: 5.25, width: 3.5, height: 3.5), xRadius: 0.8, yRadius: 0.8).fill()
    }

    private static func drawMemoryIcon() {
        let outline = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 4.0, width: 11, height: 6), xRadius: 1.6, yRadius: 1.6)
        outline.lineWidth = 1.1
        outline.stroke()
        for x in [4.5, 7.0, 9.5] {
            strokeLine(NSPoint(x: x, y: 6), NSPoint(x: x, y: 8))
        }
    }

    private static func drawGPUIcon() {
        // A horizontal expansion card: bracket, vents, fan and contacts.
        // The off-centre fan avoids a camera-like silhouette.
        let board = NSBezierPath(roundedRect: NSRect(x: 2, y: 4, width: 10, height: 6), xRadius: 0.7, yRadius: 0.7)
        board.lineWidth = 1.1
        board.stroke()
        strokeLine(NSPoint(x: 1, y: 3), NSPoint(x: 1, y: 11))
        strokeLine(NSPoint(x: 1, y: 4), NSPoint(x: 2, y: 4))
        strokeLine(NSPoint(x: 1, y: 10), NSPoint(x: 2, y: 10))
        for x in [4.0, 6.0, 8.0, 10.0] {
            strokeLine(NSPoint(x: x, y: 3), NSPoint(x: x, y: 4))
        }
        strokeLine(NSPoint(x: 3.8, y: 5.7), NSPoint(x: 3.8, y: 8.3))
        strokeLine(NSPoint(x: 5.5, y: 5.7), NSPoint(x: 5.5, y: 8.3))
        let fan = NSBezierPath(ovalIn: NSRect(x: 7, y: 5.25, width: 3.5, height: 3.5))
        fan.lineWidth = 1.1
        fan.stroke()
        NSBezierPath(ovalIn: NSRect(x: 8.3, y: 6.55, width: 0.9, height: 0.9)).fill()
    }

    private static func drawPowerIcon() {
        let bolt = NSBezierPath()
        bolt.move(to: NSPoint(x: 8.0, y: 12.5))
        bolt.line(to: NSPoint(x: 3.4, y: 6.3))
        bolt.line(to: NSPoint(x: 6.7, y: 6.3))
        bolt.line(to: NSPoint(x: 6.0, y: 1.5))
        bolt.line(to: NSPoint(x: 10.6, y: 7.7))
        bolt.line(to: NSPoint(x: 7.3, y: 7.7))
        bolt.close()
        bolt.lineJoinStyle = .round
        bolt.lineWidth = 0.6
        bolt.fill()
        bolt.stroke()
    }

    var label: String {
        switch self {
        case .cpu: "CPU"
        case .memory: fanBarText("内存", "MEM")
        case .gpu: "GPU"
        case .power: fanBarText("功耗", "PWR")
        case .cpuTemperature: fanBarText("温度", "TEMP")
        case .externalDriveTemperature: "SSD"
        case .fanSpeed: fanBarText("风扇", "FAN")
        }
    }

    /// Compact uppercase tag used by the stacked and sparkline styles.
    var stackedLabel: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "RAM"
        case .gpu: "GPU"
        case .power: "PWR"
        case .cpuTemperature: "TEMP"
        case .externalDriveTemperature: "SSD"
        case .fanSpeed: "RPM"
        }
    }

    var title: String {
        switch self {
        case .cpu: fanBarText("CPU 使用率", "CPU usage")
        case .memory: fanBarText("内存使用率", "Memory usage")
        case .gpu: fanBarText("GPU 使用率", "GPU usage")
        case .power: SystemPowerReadout.title
        case .cpuTemperature: fanBarText("CPU 最高温度", "CPU highest temperature")
        case .externalDriveTemperature: fanBarText("外接盘温度", "External drive temperature")
        case .fanSpeed: fanBarText("风扇转速", "Fan speed")
        }
    }

    var panelResource: PanelResourceList.Resource? {
        switch self {
        case .cpu: .cpu
        case .memory: .memory
        case .gpu: .gpu
        case .externalDriveTemperature: .disk
        case .power, .cpuTemperature, .fanSpeed: nil
        }
    }

    func text(for usage: SystemUsage, style: MenuBarResourceStyle = .label) -> String {
        MenuBarResourceItemContent.make(self, usage: usage, style: style).title
    }

    func usesCompactValue(in style: MenuBarResourceStyle) -> Bool {
        if self == .fanSpeed {
            return true
        }
        switch style {
        case .sparkline, .stacked:
            return true
        case .icon, .label, .value:
            return false
        }
    }

    func roundedPercent(for usage: SystemUsage) -> Int? {
        let fraction: Double?
        switch self {
        case .cpu: fraction = usage.cpuFraction
        case .memory: fraction = usage.memoryFraction
        case .gpu: fraction = usage.gpuFraction
        case .power, .cpuTemperature, .externalDriveTemperature, .fanSpeed: fraction = nil
        }
        guard let value = fraction, value.isFinite else { return nil }
        return Int((min(max(value, 0), 1) * 100).rounded())
    }

    func valueText(for usage: SystemUsage) -> String {
        guard let percent = roundedPercent(for: usage) else { return "—" }
        return "\(percent)%"
    }
}

/// Resource presentation style in the menu bar.
enum MenuBarResourceStyle: String, CaseIterable, Identifiable {
    case sparkline
    case stacked
    case icon
    case label
    case value

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sparkline: fanBarText("折线趋势", "Sparkline")
        case .stacked: fanBarText("双行紧凑", "Stacked")
        case .icon: fanBarText("图标数值", "Icon")
        case .label: fanBarText("单行文字", "Label")
        case .value: fanBarText("纯数值", "Value")
        }
    }
}
