import SwiftUI
import CoreModel

public struct AppTimelineEntry: Equatable, Hashable, Sendable {
    public let key: String; public let label: String; public let count: Int32?; public let selected: Bool; public let period: Bool
    public init(key: String, label: String, count: Int32?, selected: Bool, period: Bool = false) { self.key = key; self.label = label; self.count = count; self.selected = selected; self.period = period }
    public static func == (a: Self, b: Self) -> Bool { textEquals(a.key, b.key) && textEquals(a.label, b.label) && a.count == b.count && a.selected == b.selected && a.period == b.period }
    public func hash(into hasher: inout Hasher) { hasher.combine(textKey(key)); hasher.combine(textKey(label)); hasher.combine(count); hasher.combine(selected); hasher.combine(period) }
}
public enum AppTimelineDefaults {
    public static let rowHeight: CGFloat = 48
    public static let railWidth: CGFloat = 20
    public static let line: CGFloat = 2
    public static let dot: CGFloat = 10
    public static let periodDot: CGFloat = 8
    public static let selectedDot: CGFloat = 14
    public static let ring: CGFloat = 2
    public static let gap: CGFloat = 14
}
public struct AppTimeline: View {
    @Environment(\.loopColors) private var colors
    let isLongClickEnabled: (AppTimelineEntry) -> Bool
    let entries: [AppTimelineEntry]; let onLongClick: ((AppTimelineEntry) -> Void)?; let onToggle: (AppTimelineEntry) -> Void
    public init(entries: [AppTimelineEntry], onLongClick: ((AppTimelineEntry) -> Void)? = nil, isLongClickEnabled: @escaping (AppTimelineEntry) -> Bool = { _ in true }, onToggle: @escaping (AppTimelineEntry) -> Void) { self.isLongClickEnabled = isLongClickEnabled; self.entries = entries; self.onLongClick = onLongClick; self.onToggle = onToggle }
    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                AppValueAction(onClick: { onToggle(entry) }, onLongClick: isLongClickEnabled(entry) ? onLongClick.map { action in { action(entry) } } : nil) {
                    HStack(spacing: AppTimelineDefaults.gap) {
                        let style = entry.period
                            ? LoopControlType.style(14, AppWeight.supporting, -0.3)
                            : LoopJacketDefaults.name
                        Text(entry.label).loopText(style).italic(entry.period)
                            .foregroundStyle(entry.selected ? colors.action : entry.period ? colors.muted : colors.onBackground)
                            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        if let count = entry.count {
                            Text(appCount(count)).loopText(LoopControlType.caption)
                                .monospacedDigit().foregroundStyle(colors.muted)
                        }
                    }
                    .padding(.leading, AppTimelineDefaults.railWidth + AppTimelineDefaults.gap)
                    .frame(minHeight: AppTimelineDefaults.rowHeight)
                    .overlay(alignment: .leading) {
                        rail(entry, first: index == 0, last: index == entries.count - 1)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(entry.selected ? .isSelected : [])
                .disabled(!entry.selected && entry.count == 0)
                .opacity(entry.selected || entry.count != 0 ? 1 : AppLayout.disabledAlpha)
                .accessibilityLabel(entry.label)
                .accessibilityValue(entry.count.map(appCount) ?? "")
            }
        }
    }

    private func rail(_ entry: AppTimelineEntry, first: Bool, last: Bool) -> some View {
        let dot = entry.selected ? AppTimelineDefaults.selectedDot : entry.period ? AppTimelineDefaults.periodDot : AppTimelineDefaults.dot
        let clear = dot / 2 + AppTimelineDefaults.ring
        return Canvas { context, size in
            let x = size.width / 2, y = size.height / 2
            var line = Path()
            if !first {
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: y - clear))
            }
            if !last {
                line.move(to: CGPoint(x: x, y: y + clear))
                line.addLine(to: CGPoint(x: x, y: size.height))
            }
            context.stroke(line, with: .color(colors.edge), lineWidth: AppTimelineDefaults.line)
            let circle = CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot)
            context.fill(Path(ellipseIn: circle), with: .color(entry.selected ? colors.action : colors.muted))
        }
        .frame(width: AppTimelineDefaults.railWidth).allowsHitTesting(false).accessibilityHidden(true)
    }
}
