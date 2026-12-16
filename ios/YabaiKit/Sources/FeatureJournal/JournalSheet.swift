import CoreModel
import SwiftUI
import YabaiUI

struct JournalSheet: View {
  @Bindable var state: JournalScreenState
  let onSave: (JournalItemRef, Int?, String) -> Void
  let onOpenInLibrary: ((ReadableItem) -> Void)?
  var body: some View {
    AppSheetNavigation(pages: $state.pages) { page in
      JournalSheetPageContent(page: page, state: state, onSave: onSave, onOpenInLibrary: onOpenInLibrary)
    }.onAppear { state.dismissMissingItem() }
  }
}
struct JournalSheetPageContent: View {
  let page: JournalSheetPage; let state: JournalScreenState
  let onSave: (JournalItemRef, Int?, String) -> Void
  let onOpenInLibrary: ((ReadableItem) -> Void)?
  var body: some View {
    switch page {
    case .day(let day): JournalDaySheetContent(day: day, overview: state.overview, timeZone: state.time.timeZone, onOpenItem: state.openItem)
    case .item(let id):
      if let summary = state.snapshot.itemSummaries.first(where: { textKey($0.item.itemId) == textKey(id) }) {
        JournalItemPage(summary: summary, onSave: onSave, onOpen: onOpenInLibrary.map { open in { item in open(item); state.closeSheet() } },
          onRemove: { state.closeSheet(); state.deleteItemId = id }).id(textKey(id))
      }
    case .name(let group, let row):
      let count = group.rows.first { textKey($0.row.label) == textKey(row.label) }?.countLabel
      bookList(title: row.label, subtitle: [group.title, count].compactMap { $0 }.joined(separator: " · "), items: state.overview.facetSummaries(row))
    case .finished(let waiting): titles(waiting)
    case .ratings: titles(nil)
    case .readingTime: JournalReadingTimePage(state: state)
    case .stacks: JournalRatingStacks(state: state)
    case .allNames(let group):
      let groups = journalMostReadGroups(state.overview.topFacets, state.overview.mediaByItemId())
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        JournalPageTitle("Most read", summary: nil)
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: AppLayout.gridGap) {
            ForEach(groups, id: \.title) { option in
              LoopViewTab(option.title, selected: option.title == group.title) { state.pages = [.allNames(option)] }
            }
          }
        }
        ForEach(group.rows.map { (key: textKey($0.row.label), value: $0) }, id: \.key) { _, row in
          JournalMostReadRowItem(row: row, maxCount: group.rows.map(\.row.count).max() ?? 1) { state.pages.append(.name(group, row.row)) }
        }
      }.padding(.horizontal, AppLayout.inset).padding(.bottom, JournalSheetDefaults.bottom)
    }
  }
  private func titles(_ waitingOnly: Bool?) -> some View {
    JournalTitleBrowser(waitingOnly: waitingOnly,
      titles: state.overview.browserTitles(reading: state.reading, waitingOnly: waitingOnly),
      timeZone: state.time.timeZone, select: { state.pages = [.finished(waitingOnly: $0)] }, open: state.openItem)
  }
  private func bookList(title: String, subtitle: String, items: [JournalItemSummary]) -> some View {
    VStack(alignment: .leading, spacing: .zero) {
      JournalPageTitle(title, summary: subtitle)
      ForEach(items.map { (key: textKey($0.item.itemId), value: $0) }, id: \.key) { _, summary in
        JournalSheetBookRow(summary: summary, line: summary.finishedAtEpochMillis.map { "Finished \(formatShortDate($0))" } ?? "", showRate: true,
          onClick: { state.openItem(summary.item.itemId) })
      }
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, JournalSheetDefaults.bottom)
  }
}
enum JournalSheetDefaults { static let bottom: CGFloat = 28; static let star: CGFloat = 14; static let cover: CGFloat = 96 }
struct JournalPageTitle: View {
  let title: String; let summary: String?
  init(_ title: String, summary: String?) { self.title = title; self.summary = summary }
  var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(title).appTextStyle(AppJournalTypography.pageTitle).accessibilityAddTraits(.isHeader)
      if let summary, nonblank(summary) != nil { AppBookRowLine(summary, maxLines: 2) }
    }.padding(.bottom, AppLayout.controlInset)
  }
}
public struct JournalDaySheetContent: View {
  @Environment(\.loopColors) private var colors
  public let day: JournalActivityDay
  public let entries: [JournalDayEntry]
  let onOpenItem: (String) -> Void
  let timeZone: TimeZone
  public init(day: JournalActivityDay, overview: JournalPeriodOverview, timeZone: TimeZone = .current, onOpenItem: @escaping (String) -> Void) {
    self.day = day; self.timeZone = timeZone; entries = overview.dayEntries(day, timeZone: timeZone); self.onOpenItem = onOpenItem
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      let single = entries.count == 1 && entries.first?.window != nil
      JournalPageTitle(day.longLabel(timeZone: timeZone), summary: single ? nil : journalDaySummary(day, entries))
      ForEach(entries.map { (key: textKey($0.summary.item.itemId), value: $0) }, id: \.key) { _, entry in
        let status = entry.finishedAtEpochMillis != nil ? "Finished" : "Read"
        JournalSheetBookRow(summary: entry.summary, line: single ? status : entry.line(timeZone: timeZone),
          showRate: entry.finishedAtEpochMillis != nil, onClick: { onOpenItem(entry.summary.item.itemId) })
        if single, let window = entry.window {
          VStack(spacing: AppLayout.inset) {
            AppDivider()
            HStack(alignment: .top, spacing: AppLayout.gridGap) {
              VStack(alignment: .leading) {
                Text("Reading time").loopText(LoopType.caption)
                Text(formatJournalMinutes(entry.readingMillis)).loopText(LoopType.section).foregroundStyle(colors.positive)
              }.frame(maxWidth: .infinity, alignment: .leading)
              if entry.pages > 0 {
                VStack(alignment: .leading) {
                  Text("Pages").loopText(LoopType.caption)
                  Text(String(entry.pages)).loopText(LoopType.section).foregroundStyle(colors.action)
                }.frame(maxWidth: .infinity, alignment: .leading)
              }
            }
            HStack(spacing: AppLayout.headingGap) {
              Text(window.start)
              AppDivider(color: .primary)
              Text(window.end)
            }.loopText(LoopType.caption).monospacedDigit().accessibilityElement(children: .combine)
          }.padding(.vertical, AppLayout.inset)
        }
      }
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, JournalSheetDefaults.bottom)
  }
}
struct JournalSheetBookRow: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  let summary: JournalItemSummary; let line: String; let showRate: Bool
  var duration: String? = nil
  let onClick: () -> Void
  var body: some View {
    AppBookRow(summary.item.displayTitle, titleStyle: LoopType.openingTitle, onClick: onClick, cover: {
      JournalCoverArt(item: summary.item, catalogItem: summary.catalogItem)
    }, supporting: { if nonblank(line) != nil { AppBookRowLine(line) } }, trailing: {
      if let duration {
        Text(duration).loopText(LoopType.action).monospacedDigit().layoutPriority(1)
      } else if let rating = summary.entry?.rating {
        HStack(spacing: AppLayout.tinyGap) {
          Text(journalRatingValueLabel(rating)).loopText(LoopType.action)
          AppIcon(.Star, size: AppLayout.smallIcon)
        }.foregroundStyle(colors.highlight).accessibilityElement(children: .ignore)
          .accessibilityLabel(journalRatingLabel(rating))
      }
      else if showRate { Text("Rate").appTextStyle(DesignTokens.Typography.button).fontWeight(.semibold).foregroundStyle(theme.colors.primary.color) }
    })
  }
}
public struct JournalStars: View {
  @Environment(\.appTheme) private var theme
  let rating: Int
  public init(rating: Int) { self.rating = rating }
  public var body: some View {
    HStack(spacing: AppLayout.hairline) {
      ForEach(0..<5, id: \.self) { index in
        let value = min(2, max(0, rating - index * 2))
        AppIcon(value == 2 ? .Star : value == 1 ? .StarHalf : .StarBorder, size: JournalSheetDefaults.star)
          .foregroundStyle(theme.colors[value > 0 ? .primary : .onSurfaceVariant].color.opacity(value > 0 ? 1 : 0.5))
      }
    }.accessibilityElement(children: .ignore).accessibilityLabel(journalRatingLabel(rating))
  }
}
