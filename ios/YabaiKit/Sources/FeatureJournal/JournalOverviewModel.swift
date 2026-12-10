import CoreModel
import Foundation

public func journalHeatLevel(_ value: Int, _ maxValue: Int) -> Int {
  if value <= 0 { return 0 }
  if maxValue <= 0 { return 1 }
  let share = Float(value) / Float(maxValue)
  return share <= 0.25 ? 1 : share <= 0.5 ? 2 : share <= 0.75 ? 3 : 4
}
extension JournalActivityDay {
  public var heatValue: Int { max(Int((readingMillis + 59_999) / 60_000), eventCount > 0 ? 1 : 0) }
  public var finishedCount: Int { finishedBooks + finishedComics }
  var epochDay: Int64 {
    startEpochMillis(timeZone: TimeZone(secondsFromGMT: 0) ?? .gmt) / 86_400_000
  }
  public func startEpochMillis(timeZone: TimeZone = .current) -> Int64 {
    let c = calendarIn(timeZone)
    return c.date(from: DateComponents(year: year, month: month + 1, day: dayOfMonth)).map(
      journalMillis) ?? 0
  }
  public func longLabel(timeZone: TimeZone = .current) -> String {
    journalDateText(startEpochMillis(timeZone: timeZone), "EEEE d MMMM", timeZone)
  }
}
public struct JournalReadingRun: Hashable, Sendable {
  public let length: Int
  public let first: JournalActivityDay
  public let last: JournalActivityDay
  public func rangeLabel() -> String {
    first.month == last.month
      ? "\(first.dayOfMonth)–\(last.dayOfMonth) \(shortMonthName(last.month))"
      : "\(first.dayOfMonth) \(shortMonthName(first.month)) – \(last.dayOfMonth) \(shortMonthName(last.month))"
  }
}
public func longestReadingRun(_ days: [JournalActivityDay]) -> JournalReadingRun? {
  let sorted = days.filter { $0.heatValue > 0 }.sorted { $0.epochDay < $1.epochDay }
  var best: JournalReadingRun?
  var start = 0
  for i in sorted.indices {
    if i > 0 && sorted[i].epochDay != sorted[i - 1].epochDay + 1 { start = i }
    if i - start + 1 > (best?.length ?? 0) {
      best = JournalReadingRun(length: i - start + 1, first: sorted[start], last: sorted[i])
    }
  }
  return best
}
public func shortMonthName(_ month: Int) -> String {
  let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  return names.indices.contains(month) ? names[month] : ""
}
public func longMonthName(_ month: Int) -> String {
  let names = [
    "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December",
  ]
  return names.indices.contains(month) ? names[month] : ""
}
public struct JournalDayEntry: Hashable, Sendable {
  public let summary: JournalItemSummary
  public let finishedAtEpochMillis: Int64?
  public let lastReadAtEpochMillis: Int64
  public let pages: Int
  public let readingMillis: Int64
  public func line(timeZone: TimeZone = .current) -> String {
    [
      finishedAtEpochMillis.map { "Finished \(formatJournalTime($0, timeZone: timeZone))" }
        ?? "Read \(formatJournalTime(lastReadAtEpochMillis, timeZone: timeZone))",
      pages > 0 ? counted(pages, "page") : nil,
      readingMillis > 0 ? formatJournalMinutes(readingMillis) : nil,
    ].compactMap { $0 }.joined(separator: " · ")
  }
}
extension JournalPeriodOverview {
  public func dayEntries(_ day: JournalActivityDay, timeZone: TimeZone = .current)
    -> [JournalDayEntry]
  {
    let summaries = distinctBy(finishedItems + activeItems) { textKey($0.item.itemId) }
    return summaries.compactMap { summary -> JournalDayEntry? in
      let events = summary.events.filter {
        localDateKey($0.occurredAtEpochMillis, timeZone: timeZone) == day.localDayKey
      }
      let sessions = summary.sessions.filter {
        localDateKey($0.startedAtEpochMillis, timeZone: timeZone) == day.localDayKey
          || localDateKey($0.endedAtEpochMillis, timeZone: timeZone) == day.localDayKey
      }
      guard
        let last = (events.map(\.occurredAtEpochMillis) + sessions.map(\.endedAtEpochMillis)).max()
      else { return nil }
      return JournalDayEntry(
        summary: summary,
        finishedAtEpochMillis: events.filter { $0.eventType == .FINISHED }.map(
          \.occurredAtEpochMillis
        ).max(), lastReadAtEpochMillis: last, pages: journalItemPages(events, sessions),
        readingMillis: sessions.reduce(0) { $0 + max(0, $1.durationMillis) })
    }.sorted {
      if ($0.finishedAtEpochMillis == nil) != ($1.finishedAtEpochMillis == nil) {
        return $0.finishedAtEpochMillis != nil
      }
      return $0.lastReadAtEpochMillis > $1.lastReadAtEpochMillis
    }
  }
  public func mediaByItemId() -> ModelStringMap<JournalMediaType> {
    ModelStringMap(
      finishedItems.map { ($0.item.itemId, $0.item.itemKind == .BOOK ? .BOOK : .COMIC) })
  }
  public func facetSummaries(_ row: JournalFacetRow) -> [JournalItemSummary] {
    let ids = ModelStringSet(row.itemIds)
    return finishedItems.filter { ids.contains($0.item.itemId) }
  }
  public var isEmpty: Bool {
    !activityDays.contains { $0.heatValue > 0 } && finishedItems.isEmpty
      && stats.readingTimeMillis <= 0
      && stats.ratingCountsByMediaType.values.allSatisfy { $0.values.reduce(0, +) == 0 }
  }
}
public func journalDaySummary(_ day: JournalActivityDay, _ entries: [JournalDayEntry]) -> String {
  let millis = entries.reduce(0) { $0 + $1.readingMillis }
  return [
    day.pagesRead > 0 ? counted(day.pagesRead, "page") : nil,
    day.finishedCount > 0 ? "\(day.finishedCount) finished" : nil,
    millis > 0 ? formatJournalMinutes(millis) : nil,
  ].compactMap { $0 }.joined(separator: " · ")
}
public func formatJournalTime(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {
  journalDateText(epochMillis, "HH:mm", timeZone)
}
public func formatJournalMinutes(_ millis: Int64) -> String {
  let minutes = max(1, millis / 60_000)
  return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
}
public func journalRatingStarRow(_ rating: Int) -> Int { max(1, clamped(rating, 1, 10) / 2) }
public struct JournalRatingSummary: Hashable, Sendable {
  public let starCounts: [Int]
  public let count: Int
  public let average: Double
}
public func journalRatingSummary(_ countsByRating: ModelOrderedMap<Int, Int>)
  -> JournalRatingSummary?
{
  let count = countsByRating.values.reduce(0, +)
  guard count > 0 else { return nil }
  var stars = Array(repeating: 0, count: 5)
  var total = 0
  for (rating, n) in countsByRating {
    stars[5 - journalRatingStarRow(rating)] += n
    total += clamped(rating, 1, 10) * n
  }
  return JournalRatingSummary(
    starCounts: stars, count: count, average: Double(total) / Double(count) / 2)
}
public func formatJournalAverage(_ value: Double) -> String { javaFixedDecimal(value, digits: 1) }
public struct JournalMostReadGroup: Hashable, Sendable {
  public let title: String
  public let section: JournalFacetSection
  public let rows: [JournalMostReadRow]
}
public struct JournalMostReadRow: Hashable, Sendable {
  public let row: JournalFacetRow
  public let books: Int
  public let comics: Int
  public var countLabel: String {
    [books > 0 ? counted(books, "book") : nil, comics > 0 ? counted(comics, "comic") : nil]
      .compactMap { $0 }.joined(separator: ", ")
  }
}
public func journalMostReadGroups(
  _ sections: [JournalFacetSection], _ mediaByItemId: ModelStringMap<JournalMediaType>
) -> [JournalMostReadGroup] {
  func group(_ title: String, _ facet: JournalFacetType, _ media: JournalMediaType? = nil)
    -> JournalMostReadGroup?
  {
    let parts = sections.filter { $0.facetType == facet && (media == nil || $0.mediaType == media) }
    let grouped = ModelStringMap(
      parts.flatMap(\.rows).map { ($0.label, $0.itemIds) }, uniquingKeysWith: +)
    let rows = grouped.map {
      JournalFacetRow(label: $0.key, itemIds: distinctText($0.value).sorted(by: textLess))
    }.sorted { $0.count != $1.count ? $0.count > $1.count : textLess($0.label, $1.label) }
    guard !rows.isEmpty, let first = parts.first else { return nil }
    return JournalMostReadGroup(
      title: title,
      section: JournalFacetSection(
        title: title, mediaType: media ?? first.mediaType, facetType: facet, rows: rows),
      rows: rows.map { row in
        JournalMostReadRow(
          row: row, books: row.itemIds.filter { mediaByItemId[$0] == .BOOK }.count,
          comics: row.itemIds.filter { mediaByItemId[$0] == .COMIC }.count)
      })
  }
  return [
    group("Authors", .AUTHOR, .BOOK), group("Genres", .GENRE), group("Writers", .WRITER, .COMIC),
    group("Artists", .PENCILLER, .COMIC), group("Tags", .TAG),
  ].compactMap { $0 }
}
extension JournalSnapshot {
  public func lastReadAtEpochMillis() -> Int64? {
    [events.map(\.occurredAtEpochMillis).max(), sessions.map(\.endedAtEpochMillis).max()].compactMap
    { $0 }.max()
  }
}
func counted(_ value: Int, _ noun: String) -> String {
  value == 1 ? "1 \(noun)" : "\(value) \(noun)s"
}

extension JournalMostReadGroup {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title) && lhs.section == rhs.section && lhs.rows == rhs.rows
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(self.section)
    hasher.combine(self.rows)
  }
}
