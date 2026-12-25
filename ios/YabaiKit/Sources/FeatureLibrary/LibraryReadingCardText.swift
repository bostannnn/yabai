import SwiftUI
import YabaiUI

struct ReadingOverlineCenter: PreferenceKey {
  static var defaultValue: Anchor<CGPoint>? { nil }
  static func reduce(value: inout Anchor<CGPoint>?, nextValue: () -> Anchor<CGPoint>?) {
    value = nextValue() ?? value
  }
}

struct LibraryReadingCardText: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  @Environment(\.dynamicTypeSize) private var typeSize
  private var wraps: Bool { typeSize > .large }
  let title: String
  let overline: String
  let lines: [String]
  let progress: ItemProgressSummary?
  let timeLeftMillis: Int64?
  let comic: Bool
  var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(overline).appTextStyle(
        DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16, weight: AppWeight.strong)
      )
      .foregroundStyle(colors.action).lineLimit(wraps ? nil : 1)
      .anchorPreference(key: ReadingOverlineCenter.self, value: .center) { $0 }
      .padding(
        .trailing, LibraryReadingCardDefaults.menuClearance)
      Group {
        if wraps {
          Text(title).appTextStyle(AppBookType.title(title, style: DesignTokens.Typography.panelTitle))
        } else {
          LibraryReadingCardTitle(title: title, comic: comic)
        }
      }.padding(.top, AppLayout.smallGap).padding(
        .trailing, LibraryReadingCardDefaults.menuClearance)
      ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
        Text(line).appTextStyle(
          DesignTokens.Typography.bodyMedium.adjusted(size: 13, lineHeight: 18, weight: AppWeight.caption)
        )
        .foregroundStyle(theme.colors[.onSurface].color.opacity(0.74)).lineLimit(wraps ? nil : 1).padding(
          .top, AppLayout.tinyGap)
      }
      Spacer(minLength: wraps ? AppLayout.smallGap : .zero)
      let layout = wraps
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.headingGap))
        : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
      layout {
        AppSegmentedProgress(
          fraction: progress?.fraction ?? 0, segments: libraryReadingCardSegments(progress),
          accent: colors.action,
          track: theme.colors[.onSurface].color.opacity(LibraryReadingCardDefaults.trackAlpha))
        Text(
          (try? libraryReadingCardBarLabel(progress: progress, timeLeftMillis: timeLeftMillis))
            ?? ""
        )
        .appTextStyle(
          DesignTokens.Typography.labelMedium.adjusted(size: 12, lineHeight: 18, weight: AppWeight.caption)
        )
        .foregroundStyle(theme.colors[.onSurface].color.opacity(0.82)).lineLimit(wraps ? nil : 1)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct LibraryReadingCardTitle: View {
  let title: String
  let comic: Bool
  var tall = false
  var body: some View {
    AppAutoSizedText(
      title,
      styles: (tall ? [28, 26, 24, 22] : [26, 24, 22, 20]).map { size in
        AppBookType.title(title, style:
          DesignTokens.Typography.panelTitle.adjusted(
            size: CGFloat(size), lineHeight: CGFloat(size) * 1.15))
      }, maxLines: tall ? 4 : 2)
  }
}
