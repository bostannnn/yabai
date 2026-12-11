import SwiftUI

/// Journal charts share a 72-point baseline, two-point empty stubs and sparse labels.
public struct AppJournalBarChart: View {
  @Environment(\.appTheme) private var theme
  let values: [Double]; let labels: [String?]; let highlighted: [Bool]
  let highlightColor: AppColorToken; let gap: CGFloat; let description: String
  public init(values: [Double], labels: [String?], highlighted: [Bool], highlightColor: AppColorToken = .primary,
              gap: CGFloat, description: String) {
    self.values = values; self.labels = labels; self.highlighted = highlighted
    self.highlightColor = highlightColor; self.gap = gap; self.description = description
  }
  public var body: some View {
    let maximum = max(1, values.max() ?? 1)
    VStack(spacing: 6) {
      HStack(alignment: .bottom, spacing: gap) {
        ForEach(Array(values.enumerated()), id: \.offset) { index, value in
          UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1, bottomTrailingRadius: 1, topTrailingRadius: 3)
            .fill(value <= 0 ? theme.colors.onSurface.color.opacity(0.08) :
              highlighted.indices.contains(index) && highlighted[index] ? theme.colors[highlightColor].color : theme.colors.onSurfaceVariant.color.opacity(0.45))
            .frame(maxWidth: .infinity).frame(height: value > 0 ? max(3, 72 * min(1, value / maximum)) : 2)
        }
      }.frame(height: 72, alignment: .bottom)
      HStack(spacing: gap) {
        ForEach(values.indices, id: \.self) { index in
          Text(labels.indices.contains(index) ? labels[index] ?? "" : "")
            .appTextStyle(DesignTokens.Typography.labelSmall.adjusted(size: 11))
            .monospacedDigit().foregroundStyle(theme.colors.onSurfaceVariant.color)
            .fixedSize().frame(maxWidth: .infinity)
        }
      }
    }.accessibilityElement(children: .ignore).accessibilityLabel(description)
  }
}
