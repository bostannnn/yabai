import SwiftUI

public enum AppJournalCalendarDefaults {
  public static let monthGap: CGFloat = 5
  public static let yearGap: CGFloat = 3
  public static let monthSpacing: CGFloat = 22
  public static let yearRowSpacing: CGFloat = 18
  static let yearCellHeight: CGFloat = 22
  public static func cellHeight(width: CGFloat, numbers: Bool) -> CGFloat { min(max(0, width), numbers ? 64 : yearCellHeight) }
  public static func heatColor(_ level: Int, theme: AppTheme) -> Color {
    let accent = LoopColors.palettes[theme.id]?.positive ?? theme.colors.primary.color
    let fraction: Double = switch level { case ...0: 0; case 1: 0.2; case 2: 0.4; case 3: 0.66; default: 1 }
    return theme.colors.surfaceRaised.color.mix(with: accent, by: fraction)
  }
}

/// Equal-width calendar slots with capped height, including the blank days of a partial week.
public struct AppJournalCalendarGrid<Content: View>: View {
  let count: Int; let numbers: Bool; let content: (Int) -> Content
  public init(count: Int, numbers: Bool, @ViewBuilder content: @escaping (Int) -> Content) {
    self.count = count; self.numbers = numbers; self.content = content
  }
  public var body: some View {
    AppCalendarLayout(count: count, numbers: numbers) { ForEach(0..<max(0, count), id: \.self, content: content) }
  }
}
private struct AppCalendarLayout: Layout {
  let count: Int; let numbers: Bool
  var gap: CGFloat { numbers ? AppJournalCalendarDefaults.monthGap : AppJournalCalendarDefaults.yearGap }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 280
    let height = AppJournalCalendarDefaults.cellHeight(width: (width - gap * 6) / 7, numbers: numbers)
    let rows = CGFloat((max(0, count) + 6) / 7)
    return CGSize(width: width, height: rows * height + max(0, rows - 1) * gap)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let width = max(0, (bounds.width - gap * 6) / 7)
    let height = AppJournalCalendarDefaults.cellHeight(width: width, numbers: numbers)
    for (index, view) in subviews.enumerated() {
      view.place(at: CGPoint(x: bounds.minX + CGFloat(index % 7) * (width + gap), y: bounds.minY + CGFloat(index / 7) * (height + gap)),
                 proposal: ProposedViewSize(width: width, height: height))
    }
  }
}

public struct AppJournalCalendarCell: View {
  @Environment(\.appTheme) private var theme
  let number: Int?; let level: Int; let today: Bool; let future: Bool; let finished: Bool; let label: String?; let action: (() -> Void)?
  public init(number: Int?, level: Int, today: Bool, future: Bool, finished: Bool, label: String?, action: (() -> Void)?) {
    self.number = number; self.level = level; self.today = today; self.future = future; self.finished = finished; self.label = label; self.action = action
  }
  private var corner: CGFloat { number == nil ? AppJournalCalendarDefaults.yearCellHeight : 10 }
  private var cell: some View {
    ZStack {
      if level > 0 { RoundedRectangle(cornerRadius: corner).fill(AppJournalCalendarDefaults.heatColor(level, theme: theme)) }
      else if number == nil { Circle().fill(theme.colors.onSurface.color.opacity(future ? 0.04 : 0.10)) }
      else { RoundedRectangle(cornerRadius: corner).strokeBorder(theme.colors.onSurface.color.opacity(future ? 0.04 : 0.10), lineWidth: 1) }
      if let number {
        Text(String(number)).appTextStyle(DesignTokens.Typography.labelMedium.adjusted(size: 13, lineHeight: 15.5, weight: 600))
          .monospacedDigit().foregroundStyle(theme.colors[level >= 3 ? .onPrimary : level > 0 ? .onSurface : .onSurfaceVariant].color.opacity(level == 0 && future ? 0.5 : 1))
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
      .overlay {
        if today { RoundedRectangle(cornerRadius: corner + 3).stroke(theme.colors.onSurface.color, lineWidth: 2).padding(-3) }
      }.overlay(alignment: .topTrailing) {
        if finished { Circle().fill(theme.colors.tertiary.color).frame(width: 7, height: 7).padding(6) }
      }
  }
  public var body: some View {
    if let action { Button(action: action) { cell }.buttonStyle(.plain).accessibilityLabel(label ?? "") }
    else { cell.accessibilityHidden(number == nil) }
  }
}
public struct AppJournalHeatLegend: View {
  @Environment(\.appTheme) private var theme
  let showFinished: Bool
  public init(showFinished: Bool) { self.showFinished = showFinished }
  public var body: some View {
    HStack(spacing: 5) {
      RoundedRectangle(cornerRadius: 4).strokeBorder(theme.colors.onSurface.color.opacity(0.16), lineWidth: 1).frame(width: 12, height: 12)
      Text("None")
      Spacer().frame(width: 6)
      ForEach(1...4, id: \.self) { level in
        RoundedRectangle(cornerRadius: 4).fill(AppJournalCalendarDefaults.heatColor(level, theme: theme)).frame(width: 12, height: 12)
      }
      Text("More")
      if showFinished {
        Spacer().frame(width: 14)
        Circle().fill(theme.colors.tertiary.color).frame(width: 7, height: 7)
        Text("Finished something")
      }
    }.appTextStyle(DesignTokens.Typography.labelMedium.adjusted(size: 12))
      .foregroundStyle(theme.colors.onSurfaceVariant.color).accessibilityElement(children: .combine)
  }
}
