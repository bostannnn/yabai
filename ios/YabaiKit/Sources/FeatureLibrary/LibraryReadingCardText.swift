import SwiftUI
import YabaiUI

struct LibraryReadingCardText: View {
  @Environment(\.appTheme) private var theme
  let title: String
  let overline: String
  let lines: [String]
  let progress: ItemProgressSummary?
  let timeLeftMillis: Int64?
  let comic: Bool
  var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(overline).appTextStyle(
        DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16, weight: 600)
      )
      .foregroundStyle(theme.colors[.primary].color).lineLimit(1).padding(
        .trailing, LibraryReadingCardDefaults.menuClearance)
      LibraryReadingCardTitle(title: title, comic: comic)
        .padding(.top, AppLayout.smallGap).padding(
          .trailing, LibraryReadingCardDefaults.menuClearance)
      ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
        Text(line).appTextStyle(
          DesignTokens.Typography.bodyMedium.adjusted(size: 13, lineHeight: 18, weight: 500)
        )
        .foregroundStyle(theme.colors[.onSurface].color.opacity(0.74)).lineLimit(1).padding(
          .top, AppLayout.tinyGap)
      }
      Spacer(minLength: .zero)
      HStack(spacing: AppLayout.headingGap) {
        AppSegmentedProgress(
          fraction: progress?.fraction ?? 0, segments: libraryReadingCardSegments(progress),
          accent: theme.colors[.primary].color,
          track: theme.colors[.onSurface].color.opacity(LibraryReadingCardDefaults.trackAlpha))
        Text(
          (try? libraryReadingCardBarLabel(progress: progress, timeLeftMillis: timeLeftMillis))
            ?? ""
        )
        .appTextStyle(
          DesignTokens.Typography.labelMedium.adjusted(size: 12, lineHeight: 18, weight: 500)
        )
        .foregroundStyle(theme.colors[.onSurface].color.opacity(0.82)).lineLimit(1)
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
        AppBookType.title(
          DesignTokens.Typography.panelTitle.adjusted(
            size: CGFloat(size), lineHeight: CGFloat(size) * 1.15, weight: 500), comic: comic)
      }, maxLines: tall ? 4 : 2)
  }
}
