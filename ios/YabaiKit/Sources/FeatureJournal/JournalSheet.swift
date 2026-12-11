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
    case .finished(let waiting):
      let items = waiting ? finishedItemsNeedingRating(state.overview) : state.overview.finishedItems
      bookList(title: waiting ? "Waiting for a rating" : "Finished in \(state.periodName)", subtitle: "\(items.count), newest first", items: items)
    case .allNames(let group):
      let plural = rootLower(group.title)
      let noun = group.rows.count == 1 && plural.hasSuffix("s") ? String(plural.dropLast()) : plural
      VStack(alignment: .leading, spacing: .zero) {
        JournalPageTitle(group.title, summary: "\(group.rows.count) \(noun)")
        ForEach(group.rows.map { (key: textKey($0.row.label), value: $0) }, id: \.key) { _, row in
          JournalMostReadRowItem(row: row, maxCount: group.rows.map(\.row.count).max() ?? 1) { state.pages.append(.name(group, row.row)) }
        }
      }.padding(.horizontal, AppLayout.inset).padding(.bottom, JournalSheetDefaults.bottom)
    }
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
  public let day: JournalActivityDay
  public let entries: [JournalDayEntry]
  let onOpenItem: (String) -> Void
  let timeZone: TimeZone
  public init(day: JournalActivityDay, overview: JournalPeriodOverview, timeZone: TimeZone = .current, onOpenItem: @escaping (String) -> Void) {
    self.day = day; self.timeZone = timeZone; entries = overview.dayEntries(day, timeZone: timeZone); self.onOpenItem = onOpenItem
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      JournalPageTitle(day.longLabel(), summary: journalDaySummary(day, entries))
      ForEach(entries.map { (key: textKey($0.summary.item.itemId), value: $0) }, id: \.key) { _, entry in
        JournalSheetBookRow(summary: entry.summary, line: entry.line(timeZone: timeZone), showRate: entry.finishedAtEpochMillis != nil, onClick: { onOpenItem(entry.summary.item.itemId) })
      }
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, JournalSheetDefaults.bottom)
  }
}
struct JournalSheetBookRow: View {
  @Environment(\.appTheme) private var theme
  let summary: JournalItemSummary; let line: String; let showRate: Bool; let onClick: () -> Void
  var body: some View {
    AppBookRow(summary.item.displayTitle, onClick: onClick, cover: {
      JournalCoverArt(item: summary.item, catalogItem: summary.catalogItem)
    }, supporting: { if nonblank(line) != nil { AppBookRowLine(line) } }, trailing: {
      if let rating = summary.entry?.rating { JournalStars(rating: rating) }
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
