import FanBarShared
import SwiftUI

/// A single, non-overlapping partition for the bar, its legend and VoiceOver.
struct PanelMemory {
    struct Segment: Identifiable {
        let title: String
        let bytes: UInt64
        let fraction: Double
        let color: Color
        var id: String { title }
    }

    let segments: [Segment]
    let headline: String

    init(memory: MemoryBreakdown, usedColor: Color, palette: PanelPalette) {
        let totalBytes = memory.totalBytes
        let used = memory.usedBytes
        headline = String(
            format: "%.1f / %.0f GB",
            Double(used) / PanelByteFormat.gibibyte,
            Double(totalBytes) / PanelByteFormat.gibibyte
        )

        // Other includes purgeable pages and RAM outside the named VM counters.
        // Only the file-backed portion of cache goes beyond the Used boundary.
        let named = memory.classifiedBytes
        let other = used > named ? used - named : 0
        let visibleCache = min(memory.fileBackedBytes, totalBytes - used)

        // If counters disagree, fit the named segments inside Used without changing their readings.
        let usedFraction = memory.fraction ?? 0
        let scale = usedFraction / Double(max(1, named, used))
        func allocation(_ title: String, _ bytes: UInt64, opacity: Double) -> Segment {
            Segment(title: title, bytes: bytes, fraction: Double(bytes) * scale, color: usedColor.opacity(opacity))
        }
        segments = [
            allocation(fanBarText("应用", "App"), memory.appBytes, opacity: 1),
            allocation(fanBarText("联动", "Wired"), memory.wiredBytes, opacity: 0.77),
            allocation(fanBarText("压缩", "Comp."), memory.compressedBytes, opacity: 0.55),
            allocation(fanBarText("其他", "Other"), other, opacity: 0.33),
            Segment(
                title: fanBarText("缓存", "Cache"), bytes: memory.fileBackedBytes,
                fraction: Double(visibleCache) / Double(max(1, totalBytes)), color: palette.memoryCache
            ),
        ]
    }

    var detail: String {
        segments.map { "\($0.title) \(PanelByteFormat.compact($0.bytes))" }.joined(separator: ", ")
    }
}

struct MemoryBar: View {
    let data: PanelMemory?
    let palette: PanelPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    ForEach(data?.segments ?? []) { segment in
                        let width = segment.fraction * proxy.size.width
                        segment.color
                            .frame(width: max(0, width - 1))
                            .frame(width: width, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(palette.well)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            }
            .frame(height: 6)
            if let data {
                VStack(alignment: .leading, spacing: 1) {
                    legend(data.segments.prefix(2))
                    legend(data.segments.dropFirst(2))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func legend(_ segments: ArraySlice<PanelMemory.Segment>) -> some View {
        HStack(spacing: 8) {
            ForEach(segments) { segment in
                HStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(segment.color)
                        .frame(width: 6, height: 6)
                    Text(segment.title)
                        .font(.system(size: 11))
                        .lineLimit(1)
                }
            }
        }
        .foregroundColor(palette.secondaryText)
        .frame(height: 14)
    }
}
