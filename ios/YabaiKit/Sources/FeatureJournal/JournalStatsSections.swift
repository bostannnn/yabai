import CoreModel
import SwiftUI
import YabaiUI

extension JournalPeriodOverview {
  func allRatingsSummary() -> JournalRatingSummary? {
    var combined: ModelOrderedMap<Int, Int> = [:]
    for kind in [JournalMediaType.BOOK, .COMIC] {
      for (rating, count) in stats.ratingCountsByMediaType[kind] ?? [:] { combined[rating, default: 0] += count }
    }
    return journalRatingSummary(combined)
  }
  var ratingsHeading: String? {
    guard let all = allRatingsSummary() else { return nil }
    let read = distinctBy(activeItems + finishedItems) { textKey($0.item.itemId) }.count
    return "\(all.count) rated of \(counted(read, "book")) you read · \(formatJournalAverage(all.average)) average"
  }
  var ratingKinds: [(String, JournalRatingSummary)] {
    [JournalMediaType.BOOK, .COMIC].compactMap { kind -> (String, JournalRatingSummary)? in
      guard let counts = stats.ratingCountsByMediaType[kind], let summary = journalRatingSummary(counts) else { return nil }
      return (kind == .BOOK ? "Books" : "Comics", summary)
    }.sorted { $0.1.count > $1.1.count }
  }
}
struct JournalRatingsPanel: View {
  @Environment(\.appTheme) private var theme
  let overview: JournalPeriodOverview
  let onSeeAll: () -> Void
  var body: some View {
    let kinds = overview.ratingKinds
    if let heading = overview.ratingsHeading {
      JournalPanel("Ratings", summary: heading, onSeeAll: onSeeAll) {
        if kinds.count != 1 || (kinds.first?.1.count ?? 0) >= 3 {
          VStack(alignment: .leading, spacing: AppLayout.sheetLabelTop) {
            ForEach(kinds, id: \.0) { title, summary in
              VStack(alignment: .leading, spacing: AppLayout.countGap) {
                HStack(spacing: AppLayout.smallGap) {
                  Text(title).appTextStyle(AppJournalTypography.figureLabel)
                  Text("· \(summary.count) rated · \(formatJournalAverage(summary.average))").appTextStyle(DesignTokens.Typography.bodyMedium).monospacedDigit().foregroundStyle(theme.colors.onSurfaceVariant.color)
                  AppIcon(.Star, size: JournalRatingPanelDefaults.averageStar).foregroundStyle(theme.colors.primary.color).accessibilityLabel("average")
                }.accessibilityElement(children: .combine)
                if summary.count >= 3 {
                  ForEach(Array(summary.starCounts.enumerated()), id: \.offset) { index, count in
                    HStack(spacing: AppLayout.actionGap) {
                      HStack(spacing: JournalRatingPanelDefaults.starGap) {
                        Text("\(5 - index)")
                        AppIcon(.Star, size: JournalRatingPanelDefaults.star).foregroundStyle(theme.colors.primary.color).accessibilityLabel("stars")
                      }.frame(width: JournalRatingPanelDefaults.labelWidth)
                      AppProgressBar(fraction: Double(count) / Double(max(1, summary.starCounts.max() ?? 1)), height: AppLayout.countGap, trackColor: .surfaceContainerHigh).accessibilityHidden(true)
                      Text(String(count)).foregroundStyle(theme.colors.onSurfaceVariant.color).frame(width: JournalRatingPanelDefaults.countWidth, alignment: .trailing)
                    }.appTextStyle(AppBookRowDefaults.lineStyle).monospacedDigit().accessibilityElement(children: .combine)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
private enum JournalRatingPanelDefaults {
  static let star: CGFloat = 12
  static let averageStar: CGFloat = 13
  static let starGap: CGFloat = 3
  static let labelWidth: CGFloat = 30
  static let countWidth: CGFloat = 28
}
struct JournalMostReadPanel: View {
  let onOpen: (JournalSheetPage) -> Void
  let overview: JournalPeriodOverview
  var body: some View {
    if overview.showsMostRead {
      let groups = journalMostReadGroups(overview.topFacets, overview.mediaByItemId())
      if !groups.isEmpty {
        JournalPanel("Most read", summary: "From the \(overview.finishedItems.count) you finished") {
          VStack(alignment: .leading, spacing: AppLayout.inset) {
            ForEach(groups, id: \.title) { group in
              VStack(spacing: .zero) {
                HStack {
                  Text(group.title).appTextStyle(AppJournalTypography.figureLabel)
                  Spacer()
                  if group.rows.count > 3 { AppTextButton("See all") { onOpen(.allNames(group)) } }
                }.frame(height: AppLayout.buttonHeight)
                AppJournalHairline()
                ForEach(Array(group.rows.prefix(3)).map { (key: textKey($0.row.label), value: $0) }, id: \.key) { _, row in
                  JournalMostReadRowItem(row: row, maxCount: group.rows.map(\.row.count).max() ?? 1,
                    compact: true, showsBar: group.barsCompare) { onOpen(.name(group, row.row)) }
                }
              }
            }
          }
        }
      }
    }
  }
}
struct JournalMostReadRowItem: View {
  let row: JournalMostReadRow; let maxCount: Int
  var compact = false; var showsBar = true
  let onClick: () -> Void
  var body: some View {
    AppCoverButton(row.row.label + " · " + row.countLabel, action: onClick) {
      VStack(alignment: .leading, spacing: AppLayout.countGap) {
        HStack(alignment: .bottom, spacing: AppLayout.headingGap) {
          Text(row.row.label).appTextStyle(compact ? AppJournalTypography.figureLabel : AppBookRowDefaults.titleStyle)
            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
          AppBookRowLine(compact ? String(row.row.count) : row.countLabel)
        }
        if showsBar { AppProgressBar(fraction: Double(row.row.count) / Double(max(1, maxCount)),
          height: compact ? JournalMostReadDefaults.compactBar : AppLayout.progressHeight, trackColor: .surfaceContainerHigh, progressOpacity: compact ? 0.7 : 1).accessibilityHidden(true) }
      }.padding(.vertical, compact ? JournalMostReadDefaults.compactPadding : AppLayout.actionGap)
    }
  }
}
private enum JournalMostReadDefaults { static let compactBar: CGFloat = 3; static let compactPadding: CGFloat = 9 }
