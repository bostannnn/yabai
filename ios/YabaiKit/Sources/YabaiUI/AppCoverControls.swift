import SwiftUI

/// A plain, press-scaled surface; keeps native buttons out of drawing targets.
public struct AppCoverButton<Content: View>: View {
  let label: String
  let action: () -> Void
  let content: Content
  public enum Feedback { case standard, jacket, reading }
  let feedback: Feedback
  public init(_ label: String, feedback: Feedback = .standard, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
    self.feedback = feedback
    self.label = label
    self.action = action
    self.content = content()
  }
  public var body: some View {
    let button = Button(action: action) { content.contentShape(Rectangle()) }
      .accessibilityLabel(label)
    if feedback != .standard {
      button.buttonStyle(JacketPress(reading: feedback == .reading))
    } else {
      button.buttonStyle(AppPress())
    }
  }
}
/// Native context menus require native Button labels and separators rather than popover rows.
public struct AppContextAction: Identifiable {
  public let id: String
  public let title: String
  public let supporting: String?
  public let icon: AppIcons?
  public let enabled: Bool
  public let destructive: Bool
  public let dividerBefore: Bool
  public let action: () -> Void
  public init(
    id: String, title: String, supporting: String? = nil, icon: AppIcons? = nil, enabled: Bool = true,
    destructive: Bool = false, dividerBefore: Bool = false, action: @escaping () -> Void
  ) {
    self.id = id
    self.title = title
    self.supporting = supporting
    self.icon = icon
    self.enabled = enabled
    self.destructive = destructive
    self.dividerBefore = dividerBefore
    self.action = action
  }
}
extension View {
  public func appContextMenu(_ actions: [AppContextAction]) -> some View {
    contextMenu {
      ForEach(actions) { item in
        if item.dividerBefore { Divider() }
        Button(role: item.destructive ? .destructive : nil, action: item.action) {
          HStack {
            VStack(alignment: .leading) {
              Text(item.title)
              if let supporting = item.supporting { Text(supporting) }
            }
            if let icon = item.icon { AppIcon(icon) }
          }
        }.disabled(!item.enabled)
      }
    }.accessibilityActions {
      // Keep removal on the native menu, with its destructive role and existing confirmation path.
      ForEach(actions.filter { $0.enabled && !$0.destructive }) { item in
        Button(item.title, action: item.action)
      }
    }
  }
}
public struct AppCoverBadge<Content: View>: View {
  @Environment(\.appTheme) private var theme
  let color: AppColorToken
  let content: Content
  let round: Bool
  public init(
    color: AppColorToken = .surfaceSelected, round: Bool = false,
    @ViewBuilder content: () -> Content
  ) {
    self.color = color
    self.round = round
    self.content = content()
  }
  public var body: some View {
    content.background(
      theme.colors[color].color,
      in: RoundedRectangle(
        cornerRadius: round ? AppLayout.statusHeight : DesignTokens.Radius.radiusControl))
  }
}
public struct AppFinishedCheck: View {
  @Environment(\.loopColors) private var colors
  let size: CGFloat
  let iconSize: CGFloat
  public init(size: CGFloat, iconSize: CGFloat) {
    self.size = size
    self.iconSize = iconSize
  }
  public var body: some View {
    AppIcon(.Check, size: iconSize).foregroundStyle(colors.onAction)
      .frame(width: size, height: size)
      .background(colors.action, in: Circle())
  }
}
public struct AppCoverProgress: View {
  @Environment(\.loopColors) private var colors
  let fraction: Float
  public init(fraction: Float) { self.fraction = fraction }
  public var body: some View {
    AppSegmentedProgress(
      fraction: fraction, segments: nil, accent: colors.action,
      track: AppBookType.coverShadow.opacity(0.42)
    )
    .padding([.horizontal, .bottom], 7)
  }
}
public struct AppSegmentedProgress: View {
  let fraction: Float
  let segments: [Float]?
  let accent: Color
  let track: Color
  public init(fraction: Float, segments: [Float]?, accent: Color, track: Color) {
    self.fraction = fraction
    self.segments = segments
    self.accent = accent
    self.track = track
  }
  public var body: some View {
    Canvas { context, size in
      let stops = segments ?? [0, 1]
      let available = max(0, size.width - CGFloat(max(0, stops.count - 2)) * AppLayout.tinyGap)
      for index in 0..<max(0, stops.count - 1) {
        let start = stops[index]
        let end = stops[index + 1]
        guard end > start else { continue }
        let width = available * CGFloat(end - start)
        let x = available * CGFloat(start) + CGFloat(index) * AppLayout.tinyGap
        let rect = CGRect(x: x, y: 0, width: width, height: size.height)
        let path = Path(roundedRect: rect, cornerRadius: size.height / 2)
        context.fill(path, with: .color(track))
        var fill = context
        fill.clip(to: path)
        fill.fill(
          Path(
            CGRect(
              x: x, y: 0,
              width: width * CGFloat(min(1, max(0, (fraction - start) / (end - start)))),
              height: size.height)), with: .color(accent))
      }
    }.frame(height: AppLayout.progressHeight).accessibilityHidden(true)
  }
}
