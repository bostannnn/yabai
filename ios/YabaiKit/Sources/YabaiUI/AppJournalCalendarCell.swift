import SwiftUI

public enum AppJournalCalendarDefaults {
  public static let monthGap: CGFloat = 5
  // Include half a gutter outside each edge. The ink stays on the panel inset.
  static func slotSize(rowWidth: CGFloat) -> CGSize {
    let pitch = max(0, rowWidth / 7)
    return CGSize(width: pitch, height: min(pitch, 64 + monthGap))
  }
}

/// Equal-width calendar slots with capped height, including the blank days of a partial week.
public struct AppJournalCalendarGrid<Content: View>: View {
  let count: Int; let content: (Int) -> Content
  public init(count: Int, @ViewBuilder content: @escaping (Int) -> Content) {
    self.count = count; self.content = content
  }
  public var body: some View {
    AppCalendarLayout(count: count) { ForEach(0..<max(0, count), id: \.self, content: content) }
      .padding(.horizontal, -AppJournalCalendarDefaults.monthGap / 2)
  }
}
private struct AppCalendarLayout: Layout {
  let count: Int
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 280
    let slot = AppJournalCalendarDefaults.slotSize(rowWidth: width)
    let rows = CGFloat((max(0, count) + 6) / 7)
    return CGSize(width: width, height: rows * slot.height)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let slot = AppJournalCalendarDefaults.slotSize(rowWidth: bounds.width)
    for (index, view) in subviews.enumerated() {
      view.place(at: CGPoint(x: bounds.minX + CGFloat(index % 7) * slot.width,
                             y: bounds.minY + CGFloat(index / 7) * slot.height),
                 proposal: ProposedViewSize(slot))
    }
  }
}

public struct AppJournalCalendarCell: View {
    @Environment(\.journalColors) private var colors
    let number: Int
    let share: Double?
    let today, future, finished: Bool
    let label: String?
    let action: (() -> Void)?

    public init(number: Int, share: Double?, today: Bool, future: Bool, finished: Bool,
                label: String?, action: (() -> Void)?) {
        self.number = number
        self.share = share
        self.today = today
        self.future = future
        self.finished = finished
        self.label = label
        self.action = action
    }

    private var pair: (Color, Color) {
        guard let share else {
            return (colors.onBackground.opacity(0.045), future ? colors.onBackground.opacity(0.75) : colors.muted)
        }
        if finished {
            return colors.highContrast ? (colors.highlight, colors.background) : (LoopLight.Panel.finishedDay, LoopLight.Panel.onFinishedDay)
        }
        if !colors.highContrast { return LoopLight.Panel.day(share) }
        return share > 0.5 ? (colors.positive, colors.background) : (colors.positive.opacity(0.25), colors.onBackground)
    }

    private var cell: some View {
        let (square, ink) = pair
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
        return shape.fill(square)
            .overlay {
                Text(String(number)).loopText(AppJournalTypography.caption.adjusted(size: 14, lineHeight: 16.5, weight: AppWeight.heading))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.25).foregroundStyle(ink)
            }
            .overlay {
                if today { shape.strokeBorder(colors.onBackground, lineWidth: 2) }
                else if share != nil && !finished { shape.strokeBorder(colors.action.opacity(0.4)) }
            }
            .overlay(alignment: .topTrailing) {
                if finished { AppIcon(.Star, size: 10).foregroundStyle(ink).padding(AppLayout.smallGap) }
            }
            .overlay {
                if let share {
                    Canvas { context, size in
                        var line = Path()
                        let inset = size.width * 0.13
                        let length = (size.width - 2 * inset) * min(1, max(0.06, share))
                        line.move(to: CGPoint(x: inset, y: size.height - 6))
                        line.addLine(to: CGPoint(x: inset + length, y: size.height - 6))
                        context.stroke(line, with: .color(ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    }
                }
            }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(AppJournalCalendarDefaults.monthGap / 2)
            .contentShape(Rectangle())
    }

    public var body: some View {
        if let action { Button(action: action) { cell }.buttonStyle(.plain).accessibilityLabel(label ?? "") }
        else { cell }
    }
}
