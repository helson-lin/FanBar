import AppKit
import FanBarShared
import SwiftUI

/// Shared chrome for the settings window — system-settings style section headers,
/// inset cards, footers, and row dividers. Keeps Menu Bar / Cooling / General in sync.
/// View builders must be main-actor isolated: SwiftUI types such as `Spacer`
/// are `@MainActor` under Swift 6.
@MainActor
enum SettingsChrome {
    static let contentWidth: CGFloat = SettingsWindowSizing.contentWidth
    static let horizontalPadding: CGFloat = 24
    static let topPadding: CGFloat = 20
    static let bottomPadding: CGFloat = 24
    static let sectionSpacing: CGFloat = 28
    static let headerToCardSpacing: CGFloat = 8
    static let cardCornerRadius: CGFloat = 12
    static let rowHorizontalPadding: CGFloat = 14
    static let rowVerticalPadding: CGFloat = 10
    /// Every row reaches at least this height, so one- and two-line rows
    /// and switch/picker rows share one rhythm.
    static let rowMinHeight: CGFloat = 44

    static func sectionHeader(
        _ title: String,
        trailing: String? = nil
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            // Smaller and secondary so headers label groups rather than
            // competing with the 13pt primary row titles beneath them.
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, rowHorizontalPadding)
    }

    static func sectionFooter(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, rowHorizontalPadding)
            .padding(.top, 4)
    }

    static func settingsCard<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
            )
    }

    @ViewBuilder
    static var cardBackground: some View {
        if #available(macOS 12.0, *) {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        } else {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        }
    }

    /// Separates independent settings. Inset on both sides to the row text,
    /// so it divides content without cutting across the card.
    static var rowDivider: some View {
        Divider().padding(.horizontal, rowHorizontalPadding)
    }

    /// Request the settings window to re-fit after disclosure or content height changes.
    @MainActor
    static func requestWindowRefit() {
        SettingsWindowPresenter.shared.resizeToFitContentSoon()
    }
}

extension View {
    /// Standard settings row: shared insets, minimum height, vertically centered.
    func settingsRow() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SettingsChrome.rowHorizontalPadding)
            .padding(.vertical, SettingsChrome.rowVerticalPadding)
            .frame(minHeight: SettingsChrome.rowMinHeight)
    }

    /// Indented dependent row revealed beneath its parent switch or picker.
    func settingsChildRow() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, SettingsChrome.rowHorizontalPadding + 16)
            .padding(.trailing, SettingsChrome.rowHorizontalPadding)
            .padding(.vertical, 8)
            .frame(minHeight: 38)
            .background(Color.primary.opacity(0.025))
            .overlay(
                Rectangle()
                    .fill(Color.primary.opacity(0.14))
                    .frame(width: 2)
                    .padding(.leading, SettingsChrome.rowHorizontalPadding),
                alignment: .leading
            )
    }
}

/// Reusable collapsible card header with chevron, title, trailing summary, and
/// reduce-motion-safe expansion for low-frequency settings groups.
struct SettingsDisclosureCard<Content: View>: View {
    let title: String
    let summary: String
    @Binding var isExpanded: Bool
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SettingsChrome.settingsCard {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 1)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .foregroundColor(.secondary)
                        .frame(width: 10)
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.primary)
                    Spacer(minLength: 8)
                    if !isExpanded, !summary.isEmpty {
                        Text(summary)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .settingsRow()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? fanBarText("已展开", "Expanded") : fanBarText("已收起", "Collapsed"))

            if isExpanded {
                SettingsChrome.rowDivider
                content()
            }
        }
        .onChange(of: isExpanded) { _ in
            SettingsChrome.requestWindowRefit()
        }
    }
}

/// Vertically stacks a section header, card, and optional footer with system spacing.
struct SettingsSection<Card: View>: View {
    let title: String
    var trailing: String?
    var footer: String?
    @ViewBuilder var card: () -> Card

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsChrome.headerToCardSpacing) {
            SettingsChrome.sectionHeader(title, trailing: trailing)
            SettingsChrome.settingsCard(content: card)
            if let footer {
                SettingsChrome.sectionFooter(footer)
            }
        }
    }
}

/// Title with an optional secondary line, the standard label of a settings row.
struct SettingsRowText: View {
    let title: String
    var detail: String?
    var titleWeight: Font.Weight = .regular

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .fontWeight(titleWeight)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
