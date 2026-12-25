import SwiftUI
import CoreModel

public struct AppTimelineEntry: Equatable, Hashable, Sendable {
    public let key: String; public let label: String; public let count: Int32?; public let selected: Bool; public let period: Bool
    public init(key: String, label: String, count: Int32?, selected: Bool, period: Bool = false) { self.key = key; self.label = label; self.count = count; self.selected = selected; self.period = period }
    public static func == (a: Self, b: Self) -> Bool { textEquals(a.key, b.key) && textEquals(a.label, b.label) && a.count == b.count && a.selected == b.selected && a.period == b.period }
    public func hash(into hasher: inout Hasher) { hasher.combine(textKey(key)); hasher.combine(textKey(label)); hasher.combine(count); hasher.combine(selected); hasher.combine(period) }
}
public enum AppTimelineDefaults {
    public static let rowHeight: CGFloat = 40
    public static let railWidth: CGFloat = 20
    public static let line: CGFloat = 2
    public static let dot: CGFloat = 10
    public static let periodDot: CGFloat = 8
    public static let selectedDot: CGFloat = 14
    public static let ring: CGFloat = 2
    public static let gap: CGFloat = 14
}
public struct AppTimeline: View {
    @Environment(\.appTheme) private var theme
    let isLongClickEnabled: (AppTimelineEntry) -> Bool
    let entries: [AppTimelineEntry]; let onLongClick: ((AppTimelineEntry) -> Void)?; let onToggle: (AppTimelineEntry) -> Void
    public init(entries: [AppTimelineEntry], onLongClick: ((AppTimelineEntry) -> Void)? = nil, isLongClickEnabled: @escaping (AppTimelineEntry) -> Bool = { _ in true }, onToggle: @escaping (AppTimelineEntry) -> Void) { self.isLongClickEnabled = isLongClickEnabled; self.entries = entries; self.onLongClick = onLongClick; self.onToggle = onToggle }
    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                AppValueAction(onClick: { onToggle(entry) }, onLongClick: isLongClickEnabled(entry) ? onLongClick.map { action in { action(entry) } } : nil) {
                    HStack(spacing: AppTimelineDefaults.gap) {
                        rail(entry, first: index == 0, last: index == entries.count - 1)
                        Text(entry.label).appTextStyle(DesignTokens.Typography.bodyMedium.adjusted(size: entry.period ? 13 : 14, weight: entry.selected ? AppWeight.strong : AppWeight.caption))
                            .italic(entry.period).foregroundStyle(theme.colors[entry.period && !entry.selected ? .onSurfaceVariant : .onSurface].color)
                            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        if let count = entry.count { Text(appCount(count)).appTextStyle(DesignTokens.Typography.labelMedium.adjusted(size: 13, weight: AppWeight.supporting)).monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color) }
                    }.frame(height: AppTimelineDefaults.rowHeight).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(entry.selected ? .isSelected : []).accessibilityValue(entry.selected ? "Checked" : "Unchecked")
            }
        }
    }
    private func rail(_ entry: AppTimelineEntry, first: Bool, last: Bool) -> some View {
        let dot = entry.selected ? AppTimelineDefaults.selectedDot : entry.period ? AppTimelineDefaults.periodDot : AppTimelineDefaults.dot
        return ZStack {
            Rectangle().fill(theme.colors[.outlineVariant].color).frame(width: AppTimelineDefaults.line)
                .padding(.top, first ? AppTimelineDefaults.rowHeight / 2 : 0).padding(.bottom, last ? AppTimelineDefaults.rowHeight / 2 : 0)
            Circle().fill(theme.colors[entry.selected ? .primary : entry.period ? .outline : .outlineVariant].color)
                .frame(width: dot, height: dot).padding(AppTimelineDefaults.ring).background(theme.colors[.surface].color, in: Circle())
        }.frame(width: AppTimelineDefaults.railWidth).accessibilityHidden(true)
    }
}
