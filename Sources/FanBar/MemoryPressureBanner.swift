import FanBarShared
import SwiftUI

/// Critical memory pressure banner shown at the top of the panel when kernel
/// memory pressure is critical or swap is close to exhausting boot-disk space.
struct MemoryPressureBannerView: View {
    @AppStorage(FanBarLanguage.preferenceKey)
    private var languageRawValue = FanBarLanguage.defaultValue
    @Environment(\.colorScheme) private var colorScheme
    @State private var isRevealHovered = false

    let assessment: MemoryPressureAssessment
    let topApp: TopMemoryApp?
    let onOpenActivityMonitor: () -> Void
    let onRevealInFinder: (String) -> Void

    private var palette: PanelPalette { PanelPalette(colorScheme: colorScheme) }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(palette.hot)
                .frame(width: 16, height: 16)
                .padding(.top, 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(fanBarText("内存压力严重", "Critical memory pressure"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(palette.hot)
                    Text(MemoryPressureAlertCopy.panelDetail(for: assessment))
                        .font(.system(size: 11))
                        .foregroundColor(.primary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let topApp {
                        topAppRow(topApp)
                            .padding(.top, 2)
                    }
                }

                Button(action: onOpenActivityMonitor) {
                    Text(fanBarText("打开活动监视器", "Open Activity Monitor"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(palette.surface)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary))
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(PanelDimButtonStyle())
                .fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(palette.hot.opacity(0.08))
        )
        .accessibilityElement(children: .contain)
        .environment(\.locale, (FanBarLanguage(rawValue: languageRawValue) ?? .system).locale)
    }

    private func topAppRow(_ app: TopMemoryApp) -> some View {
        HStack(spacing: 6) {
            Text(MemoryPressureAlertCopy.topAppLine(for: app))
                .font(.system(size: 11).monospacedDigit())
                .foregroundColor(palette.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            if let revealPath = app.revealPath {
                Button {
                    onRevealInFinder(revealPath)
                } label: {
                    Text(fanBarText("在访达中显示", "Show in Finder"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(PanelWellButtonStyle(cornerRadius: 5, isHovered: isRevealHovered))
                .onHover { isRevealHovered = $0 }
                .padding(.trailing, -6)
                .fixedSize()
            }
        }
    }
}
