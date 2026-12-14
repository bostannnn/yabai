import SwiftUI

/// Journal typography from the Android components; shared here until exported as system tokens.
public enum AppJournalTypography {
  public static let panelHeading = DesignTokens.Typography.panelTitle.adjusted(size: 17, lineHeight: 24)
  public static let figure = AppTypography.periodTitle
  public static let figureLabel = DesignTokens.Typography.button.adjusted(size: 14, weight: 600)
  public static let pageTitle = DesignTokens.Typography.panelTitle.adjusted(size: 22, lineHeight: 28)
  public static let finishedTitle = DesignTokens.Typography.panelTitle.adjusted(size: 24, lineHeight: 30)
  public static let caption = DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16, weight: 600)
  public static let smallLine = DesignTokens.Typography.bodySmall.adjusted(size: 12, weight: 500)
  public static let author = DesignTokens.Typography.bodyMedium.adjusted(size: 14, weight: 500)
}
public struct AppJournalFigure: View {
  let value: String
  public init(_ value: String) { self.value = value }
  public var body: some View {
    var text = AttributedString(value)
    for index in text.characters.indices {
      let end = text.characters.index(after: index)
      if text.characters[index].isLetter { text[index..<end].font = AppJournalTypography.figure.adjusted(size: AppJournalTypography.figure.size * 0.66).font }
    }
    return Text(text).appTextStyle(AppJournalTypography.figure).monospacedDigit().lineLimit(1)
  }
}
public struct AppJournalSplitBar: View {
  @Environment(\.appTheme) private var theme
  let books: Int64; let comics: Int64
  public init(books: Int64, comics: Int64) { self.books = books; self.comics = comics }
  public var body: some View {
    GeometryReader { proxy in
      let total = Double(max(1, books + comics))
      let available = max(0, proxy.size.width - (books > 0 && comics > 0 ? 3 : 0))
      HStack(spacing: 3) {
        if books > 0 { Capsule().fill(theme.colors.primary.color).frame(width: available * Double(books) / total) }
        if comics > 0 { Capsule().fill(theme.colors.tertiary.color).frame(width: available * Double(comics) / total) }
      }
    }.frame(height: 10).accessibilityHidden(true)
  }
}
/// A hairline can divide a summary row without influencing its intrinsic height.
public struct AppJournalHairline: View {
  @Environment(\.appTheme) private var theme
  let vertical: Bool
  public init(vertical: Bool = false) { self.vertical = vertical }
  public var body: some View {
    Rectangle().fill(theme.colors.onSurface.color.opacity(0.08))
      .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1).accessibilityHidden(true)
  }
}
public struct AppJournalFinishedBadge: View {
  @Environment(\.appTheme) private var theme
  let label: String
  public init(_ label: String) { self.label = label }
  public var body: some View {
    Text(label).appTextStyle(AppJournalTypography.caption).lineLimit(1)
      .padding(.horizontal, 9).padding(.vertical, 2)
      .foregroundStyle(theme.colors.tertiary.color).background(theme.colors.tertiary.color.opacity(0.16), in: Capsule())
  }
}
/// The short-visit variant deliberately has no 64-point minimum or trailing Rate button.
public struct AppJournalOpenedRow<Cover: View>: View {
  @Environment(\.appTheme) private var theme
  let title: String; let amount: String?; let action: () -> Void; let cover: Cover
  public init(_ title: String, amount: String?, action: @escaping () -> Void, @ViewBuilder cover: () -> Cover) {
    self.title = title; self.amount = amount; self.action = action; self.cover = cover()
  }
  public var body: some View {
    Button(action: action) {
      HStack(spacing: 14) {
        cover.frame(width: 28, height: 42).clipShape(RoundedRectangle(cornerRadius: 4))
        Text(title).appTextStyle(DesignTokens.Typography.bodyMedium).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
        if let amount { Text(amount).appTextStyle(AppBookRowDefaults.lineStyle).monospacedDigit().foregroundStyle(theme.colors.onSurfaceVariant.color) }
      }.padding(.vertical, 6).contentShape(Rectangle())
    }.buttonStyle(.plain)
  }
}
public struct AppJournalReadPlaceholders: View {
  @Environment(\.appTheme) private var theme
  public init() {}
  public var body: some View {
    VStack(spacing: 0) {
      ForEach([0.62, 0.48, 0.55, 0.4], id: \.self) { fraction in
        HStack(spacing: 14) {
          RoundedRectangle(cornerRadius: 6).frame(width: 40, height: 60)
          GeometryReader { proxy in
            VStack(alignment: .leading, spacing: 8) {
              RoundedRectangle(cornerRadius: 4).frame(width: proxy.size.width * fraction, height: 14)
              RoundedRectangle(cornerRadius: 4).frame(width: proxy.size.width * fraction * 0.6, height: 11)
            }.frame(maxHeight: .infinity)
          }
          RoundedRectangle(cornerRadius: 4).frame(width: 64, height: 14)
        }.frame(height: 60).padding(.vertical, 11)
      }
    }.foregroundStyle(theme.colors.surfaceContainerHigh.color).appSkeletonPulse().accessibilityLabel("Loading books")
  }
}
