import SwiftUI

/// A module's cell drawn as gray blocks: its real structure, no live numbers, and no
/// status colors, so it can't be read as an actual "high" reading.
struct PanelMonitorSkeletonTile: View {
    let module: PanelMonitorModule
    let showsGrip: Bool
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var faint: Color { Color.primary.opacity(isDark ? 0.18 : 0.12) }
    private var mid: Color { Color.primary.opacity(isDark ? 0.28 : 0.20) }
    private var strong: Color { Color.primary.opacity(isDark ? 0.40 : 0.30) }
    private var track: Color { Color.primary.opacity(isDark ? 0.09 : 0.06) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                if showsGrip {
                    Image(systemName: "circle.grid.2x2.fill")
                        .font(.system(size: 6))
                        .foregroundColor(Color(NSColor.tertiaryLabelColor))
                }
                Text(module.title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                block(width: metaWidth, height: 5, color: faint)
            }
            .frame(height: 12)
            HStack(alignment: .bottom, spacing: 4) {
                block(width: module == .disk ? 48 : 34, height: 12, color: strong)
                if module == .disk {
                    block(width: 16, height: 5, color: faint)
                }
            }
            .frame(height: 14, alignment: .bottom)
            visualization
                .frame(height: 30, alignment: .bottom)
        }
    }

    private var metaWidth: CGFloat {
        switch module {
        case .cpu: 0
        case .memory: 40
        case .gpu: 24
        case .disk: 44
        }
    }

    @ViewBuilder
    private var visualization: some View {
        switch module {
        case .cpu:
            VStack(spacing: 5) {
                // Two core groups sized 8 : 4, like the panel's performance and efficiency cores.
                GeometryReader { proxy in
                    let groupWidth = max(0, proxy.size.width - 6) / 12
                    HStack(spacing: 6) {
                        bars([0.55, 0.45, 0.40, 0.32, 0.26, 0.22, 0.18, 0.15])
                            .frame(width: groupWidth * 8)
                        bars([0.70, 0.78, 0.66, 0.72])
                            .frame(width: groupWidth * 4)
                    }
                }
                .frame(height: 16)
                HStack {
                    block(width: 38, height: 5, color: faint)
                    Spacer(minLength: 0)
                    block(width: 30, height: 5, color: faint)
                }
            }
        case .memory:
            VStack(alignment: .leading, spacing: 7) {
                GeometryReader { proxy in
                    HStack(spacing: 0) {
                        strong.frame(width: proxy.size.width * 0.56)
                        mid.frame(width: proxy.size.width * 0.16)
                        faint.frame(width: proxy.size.width * 0.22)
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: 5)
                .background(track)
                .clipShape(Capsule())
                HStack(spacing: 8) {
                    ForEach([strong, mid, faint].indices, id: \.self) { index in
                        HStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 1).fill([strong, mid, faint][index])
                                .frame(width: 5, height: 5)
                            block(width: 16, height: 5, color: faint)
                        }
                    }
                }
            }
        case .gpu, .disk:
            VStack(alignment: .leading, spacing: 7) {
                GeometryReader { proxy in
                    strong.frame(width: proxy.size.width * (module == .disk ? 0.9 : 0.28))
                }
                .frame(height: 5)
                .background(track)
                .clipShape(Capsule())
                block(width: module == .disk ? 70 : 48, height: 5, color: faint)
            }
        }
    }

    private func bars(_ fractions: [Double]) -> some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(fractions.indices, id: \.self) { index in
                GeometryReader { proxy in
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        strong.frame(height: proxy.size.height * fractions[index])
                    }
                }
                .background(track)
                .clipShape(RoundedRectangle(cornerRadius: 1.5, style: .continuous))
            }
        }
    }

    private func block(width: CGFloat, height: CGFloat, color: Color) -> some View {
        RoundedRectangle(cornerRadius: height / 2, style: .continuous)
            .fill(color)
            .frame(width: width, height: height)
    }
}
