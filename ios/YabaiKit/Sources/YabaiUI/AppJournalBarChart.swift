import SwiftUI

/// Compact charts share a baseline. The hourly plot reserves more room for small values.
public struct AppJournalBarChart: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.loopAmbientActive) private var active
  @Environment(\.scenePhase) private var scene
  @State private var entered: Date?
  let values: [Double]; let labels: [String?]; let highlighted: [Bool]
  let highlightColor: AppColorToken; let gap: CGFloat; let description: String
  let hourly: Bool
  public init(values: [Double], labels: [String?], highlighted: [Bool], highlightColor: AppColorToken = .primary,
              gap: CGFloat, description: String, hourly: Bool = false) {
    self.hourly = hourly
    self.values = values; self.labels = labels; self.highlighted = highlighted
    self.highlightColor = highlightColor; self.gap = gap; self.description = description
  }
  private func barStyle(_ index: Int, _ value: Double) -> AnyShapeStyle {
    if value <= 0 { return AnyShapeStyle(colors.hair) }
    if highlighted.indices.contains(index), highlighted[index] {
      return AnyShapeStyle(highlightColor == .tertiary ? colors.highlight : colors.action)
    }
    return AnyShapeStyle(colors.positive)
  }

  public var body: some View {
    let maximum = max(1, values.max() ?? 1)
    VStack(spacing: 6) {
      if hourly {
        hourlyChart(maximum)
      } else {
        HStack(alignment: .bottom, spacing: gap) {
          ForEach(Array(values.enumerated()), id: \.offset) { index, value in
            UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1, bottomTrailingRadius: 1, topTrailingRadius: 3)
              .fill(barStyle(index, value))
              .frame(maxWidth: .infinity).frame(height: value > 0 ? max(3, 72 * min(1, value / maximum)) : 2)
          }
        }.frame(height: 72, alignment: .bottom)
      }
      if !labels.isEmpty {
        HStack(spacing: gap) {
          ForEach(values.indices, id: \.self) { index in
            Text(labels.indices.contains(index) ? labels[index] ?? "" : "")
              .appTextStyle(DesignTokens.Typography.labelSmall.adjusted(size: 11))
              .monospacedDigit().foregroundStyle(colors.muted)
              .fixedSize().frame(maxWidth: .infinity)
          }
        }
      }
    }.accessibilityElement(children: .ignore).accessibilityLabel(description)
  }

  @ViewBuilder private func hourlyChart(_ maximum: Double) -> some View {
    Group {
      if let entered, active, scene == .active, !reduced, !colors.highContrast {
        TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
          plot(maximum, elapsed: tick.date.timeIntervalSince(entered))
        }
      } else {
        plot(maximum, elapsed: nil)
      }
    }.frame(height: 99)
      .onScrollVisibilityChange(threshold: 0.05) { entered = $0 ? Date() : nil }
      .onDisappear { entered = nil }
      .onChange(of: values) { _, _ in if entered != nil { entered = Date() } }
  }

  private func plot(_ maximum: Double, elapsed: TimeInterval?) -> some View {
    Canvas { context, size in
      let step = size.width / CGFloat(max(1, values.count))
      let width = min(29, step * 0.75)
      for (index, value) in values.enumerated() {
        let selected = highlighted.indices.contains(index) && highlighted[index]
        let rise = elapsed.map { JournalBarMotion.rise($0, index) } ?? 1
        let height = max(selected ? 4 : 2, size.height * (value / maximum) * rise)
        let rect = CGRect(x: (CGFloat(index) + 0.5) * step - width / 2, y: size.height - height,
                          width: width, height: height)
        let bar = Path(roundedRect: rect, cornerRadius: min(2, height / 2))
        if selected {
          context.fill(bar, with: .color(colors.journalPeak))
        } else if value > 0 {
          let light = elapsed.map { JournalBarMotion.shimmer($0, index) } ?? 0
          let top = colors.journalHourTop.mix(with: colors.onBackground, by: light)
          let base = colors.journalHourBase.mix(with: colors.onBackground, by: light)
          context.fill(bar, with: .linearGradient(Gradient(colors: [top, base]),
            startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
        } else {
          context.fill(bar, with: .color(colors.onBackground.opacity(colors.highContrast ? 0.65 : 0.32)))
        }
      }
    }
  }
}

enum JournalBarMotion {
  static func rise(_ time: TimeInterval, _ index: Int) -> Double {
    let fraction = min(1, max(0, (time - Double(index) * 0.018) / 0.5))
    return 1 - 0.96 * pow(1 - fraction, 4)
  }

  static func shimmer(_ time: TimeInterval, _ index: Int) -> Double {
    let local = (time + 0.5 - Double(index) * 0.095).truncatingRemainder(dividingBy: 8)
    guard local > 0 && local < 1.28 else { return 0 }
    return 0.30 * pow(sin(.pi * local / 1.28), 2)
  }
}
