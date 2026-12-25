import SwiftUI

/// Compact charts share a baseline. The hourly plot reserves more room for small values.
public struct AppJournalBarChart: View {
  @Environment(\.journalColors) private var colors
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.loopAmbientActive) private var active
  @Environment(\.scenePhase) private var scene
  @State private var entered: Date?
  let values: [Double]
  let highlighted: [Bool]
  let gap: CGFloat
  let description: String
  let hourly: Bool
  let top: Double?

  public init(values: [Double], highlighted: [Bool], gap: CGFloat, description: String,
              hourly: Bool = false, top: Double? = nil) {
    self.top = top
    self.hourly = hourly
    self.values = values
    self.highlighted = highlighted
    self.gap = gap
    self.description = description
  }

  public var body: some View {
    let maximum = max(1, top ?? values.max() ?? 1)
    Group {
      if hourly { hourlyChart(maximum) }
      else { plot(maximum, elapsed: nil).frame(height: 72) }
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
    }.frame(height: AppJournalMetrics.hours)
      .onScrollVisibilityChange(threshold: 0.05) { entered = $0 ? Date() : nil }
      .onDisappear { entered = nil }
      .onChange(of: values) { _, _ in if entered != nil { entered = Date() } }
  }

  private func plot(_ maximum: Double, elapsed: TimeInterval?) -> some View {
    Canvas { context, size in
      let step = size.width / CGFloat(max(1, values.count))
      let width = max(1, step - gap)
      for (index, value) in values.enumerated() {
        let selected = highlighted.indices.contains(index) && highlighted[index]
        let rise = elapsed.map { JournalBarMotion.rise($0, index) } ?? 1
        let height = value > 0 ? max(3, size.height * min(1, value / maximum) * rise) : 2
        let rect = CGRect(x: (CGFloat(index) + 0.5) * step - width / 2, y: size.height - height,
                          width: width, height: height)
        let bar = UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3).path(in: rect)
        if value <= 0 {
          context.fill(bar, with: .color(colors.onBackground.opacity(0.2)))
        } else if selected {
          context.fill(bar, with: .color(colors.highlight))
        } else if !hourly || colors.highContrast {
          context.fill(bar, with: .color(colors.action))
        } else {
          let light = elapsed.map { JournalBarMotion.shimmer($0, index) } ?? 0
          let top = LoopLight.Panel.hourTop.mix(with: colors.onBackground, by: light)
          let base = LoopLight.Panel.hourBase.mix(with: colors.onBackground, by: light)
          context.fill(bar, with: .linearGradient(Gradient(colors: [top, base]),
            startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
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
