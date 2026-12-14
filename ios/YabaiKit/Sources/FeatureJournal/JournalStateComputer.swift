import CoreModel
import Foundation

public struct JournalStateComputer: Sendable {
  private let nowEpochMillis: @Sendable () -> Int64
  public init(nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis) {
    self.nowEpochMillis = nowEpochMillis
  }
  public func snapshot(
    events: [JournalReadingEvent], sessions: [JournalReadingSession] = [],
    entries: [ItemJournalEntry], catalogItemsById: ModelStringMap<ReadableItem> = [:],
    sourceOrder: [SourceType] = SourceType.allCases, timeZone: TimeZone = .current
  ) -> JournalSnapshot {
    let once = events.withFinishesOncePerRead()
    let month = periodBounds(period: .MONTH, nowEpochMillis: nowEpochMillis(), timeZone: timeZone)
    let year = periodBounds(period: .YEAR, nowEpochMillis: nowEpochMillis(), timeZone: timeZone)
    func stats(_ bounds: (Int64, Int64)) -> JournalStats {
      let events = once.inPeriod(bounds.0, bounds.1)
      let sessions = sessions.overlappingPeriod(bounds.0, bounds.1)
      return computeStats(
        events: events, sessions: sessions, entries: entries.ofItemsReadIn(events, sessions),
        catalogItemsById: catalogItemsById, periodStart: bounds.0, periodEnd: bounds.1,
        timeZone: timeZone)
    }
    return JournalSnapshot(
      events: once.sorted { $0.occurredAtEpochMillis > $1.occurredAtEpochMillis },
      sessions: sessions.sorted { $0.endedAtEpochMillis > $1.endedAtEpochMillis },
      entries: entries.sorted { $0.updatedAtEpochMillis > $1.updatedAtEpochMillis },
      itemSummaries: computeItemSummaries(
        events: once, sessions: sessions, entries: entries, catalogItemsById: catalogItemsById),
      monthStats: stats(month).withSourceOrder(sourceOrder),
      yearStats: stats(year).withSourceOrder(sourceOrder))
  }
}
public func computeItemSummaries(
  events: [JournalReadingEvent], sessions: [JournalReadingSession] = [],
  entries: [ItemJournalEntry], catalogItemsById: ModelStringMap<ReadableItem> = [:]
) -> [JournalItemSummary] {
  let entryMap = ModelStringMap(entries.map { ($0.itemId, $0) })
  let eventMap = ModelStringMap(events.map { ($0.itemId, [$0]) }, uniquingKeysWith: +)
  let sessionMap = ModelStringMap(sessions.map { ($0.itemId, [$0]) }, uniquingKeysWith: +)
  let ids = ModelStringSet(eventMap.keys + sessionMap.keys + entryMap.keys)
  let lookup = JournalCatalogItemLookup(catalogItemsById.values)
  return ids.compactMap { id -> JournalItemSummary? in
    let events = (eventMap[id] ?? []).sorted { $0.occurredAtEpochMillis < $1.occurredAtEpochMillis }
    let sessions = (sessionMap[id] ?? []).sorted {
      $0.startedAtEpochMillis < $1.startedAtEpochMillis
    }
    let entry = entryMap[id]
    let catalog = lookup.find(id, events, sessions, entryMap[id])
    let latestEventTime = events.map(\.occurredAtEpochMillis).max()
    let newestEvent = events.first { $0.occurredAtEpochMillis == latestEventTime }
    let latestSessionTime = sessions.map(\.endedAtEpochMillis).max()
    let newestSession = sessions.first { $0.endedAtEpochMillis == latestSessionTime }
    guard var item = entry?.toItemRef() ?? newestEvent?.toItemRef() ?? newestSession?.toItemRef()
    else { return nil }
    item.itemPrimaryText = catalog.flatMap { nonblank($0.libraryPrimaryText()) }
    item.itemSecondaryText = catalog.flatMap { nonblank($0.librarySecondaryText()) }
    item.coverUrl =
      nonblank(catalog?.coverUrl) ?? nonblank(entry?.coverUrl) ?? events.reversed().compactMap {
        nonblank($0.coverUrl)
      }.first ?? sessions.reversed().compactMap { nonblank($0.coverUrl) }.first
    return JournalItemSummary(
      item: item, events: events, sessions: sessions, catalogItem: catalog, entry: entry)
  }.sorted { $0.lastActivityAtEpochMillis > $1.lastActivityAtEpochMillis }
}
public func computeStats(
  events: [JournalReadingEvent], sessions: [JournalReadingSession] = [],
  entries: [ItemJournalEntry] = [], catalogItemsById: ModelStringMap<ReadableItem> = [:],
  periodStart: Int64? = nil, periodEnd: Int64? = nil, timeZone: TimeZone = .current
) -> JournalStats {
  let finished = distinctBy(events.filter { $0.eventType == .FINISHED }) { textKey($0.itemId) }
  let eventMap = ModelStringMap(events.map { ($0.itemId, [$0]) }, uniquingKeysWith: +)
  let sessionMap = ModelStringMap(sessions.map { ($0.itemId, [$0]) }, uniquingKeysWith: +)
  var mediaMap = ModelStringMap(events.map { ($0.itemId, $0.mediaType()) })
  for session in sessions { mediaMap[session.itemId] = session.mediaType }
  var pages: [JournalMediaType: Int] = [:]
  var times: [JournalMediaType: Int64] = [:]
  var days: [JournalMediaType: Set<Int>] = [:]
  for id in ModelStringSet(eventMap.keys + sessionMap.keys) {
    let ss = sessionMap[id] ?? []
    pages[mediaMap[id] ?? .BOOK, default: 0] += journalItemPages(
      eventMap[id] ?? [], ss, ss.reduce(0) { $0 + $1.activeDurationWithin(periodStart, periodEnd) })
  }
  for event in events {
    days[event.mediaType(), default: []].insert(event.localDayKey(timeZone: timeZone))
  }
  for session in sessions {
    times[session.mediaType, default: 0] += session.activeDurationWithin(periodStart, periodEnd)
    days[session.mediaType, default: []].formUnion(
      session.activeDayKeys(periodStart, periodEnd, timeZone: timeZone))
  }
  var sourceCounts = ModelOrderedMap<SourceType, Int>()
  var formatCounts = ModelOrderedMap<FormatType, Int>()
  for source in SourceType.allCases {
    let n = events.filter { $0.sourceType == source }.count
    if n > 0 { sourceCounts[source] = n }
  }
  for format in FormatType.allCases {
    let n = events.filter { $0.format == format }.count
    if n > 0 { formatCounts[format] = n }
  }
  var ratings = ModelOrderedMap<JournalMediaType, ModelOrderedMap<Int, Int>>()
  for entry in entries {
    guard let rating = entry.rating else { continue }
    let item = catalogItemsById[entry.itemId]
    let media = classifyJournalMedia(
      sourceType: item?.sourceType ?? entry.sourceType, itemKind: item?.kind ?? entry.itemKind,
      format: item?.format ?? entry.format)
    var counts = ratings[media] ?? [:]
    counts[rating, default: 0] += 1
    ratings[media] = counts
  }
  for (media, counts) in ratings {
    ratings[media] = ModelOrderedMap(counts.sorted { $0.key > $1.key }.map { ($0.key, $0.value) })
  }
  return JournalStats(
    booksFinished: finished.filter { $0.mediaType() == .BOOK }.count,
    comicsFinished: finished.filter { $0.mediaType() == .COMIC }.count,
    pagesRead: pages.values.reduce(0, +), bookPagesRead: pages[.BOOK] ?? 0,
    comicPagesRead: pages[.COMIC] ?? 0,
    readingTimeMillis: sessions.reduce(0) { $0 + $1.activeDurationWithin(periodStart, periodEnd) },
    bookReadingTimeMillis: times[.BOOK] ?? 0, comicReadingTimeMillis: times[.COMIC] ?? 0,
    activeDays: Set(days.values.flatMap { $0 }).count, bookActiveDays: days[.BOOK]?.count ?? 0,
    comicActiveDays: days[.COMIC]?.count ?? 0, sourceCounts: sourceCounts,
    formatCounts: formatCounts, ratingCountsByMediaType: ratings)
}
public func computePeriodOverview(
  snapshot: JournalSnapshot, period: JournalPeriod, referenceEpochMillis: Int64,
  sourceOrder: [SourceType] = SourceType.allCases, timeZone: TimeZone = .current
) -> JournalPeriodOverview {
  let (start, end) = periodBounds(
    period: period, nowEpochMillis: referenceEpochMillis, timeZone: timeZone)
  let events = snapshot.events.inPeriod(start, end)
  let sessions = snapshot.sessions.overlappingPeriod(start, end)
  let ids = ModelStringSet(events.map(\.itemId) + sessions.map(\.itemId))
  let finished = snapshot.itemSummaries.compactMap { summary in
    summary.finishedAtWithin(startEpochMillis: start, endEpochMillis: end).map { (summary, $0) }
  }.sorted { $0.1 > $1.1 }.map { $0.0 }
  let active = snapshot.itemSummaries.filter { ids.contains($0.item.itemId) }.sorted {
    $0.lastActivityAtEpochMillis > $1.lastActivityAtEpochMillis
  }
  let entries = distinctBy(active + finished) { textKey($0.item.itemId) }.compactMap(\.entry)
  let catalog = ModelStringMap(snapshot.itemSummaries.compactMap(\.catalogItem).map { ($0.id, $0) })
  return JournalPeriodOverview(
    period: period, periodStartEpochMillis: start, periodEndEpochMillis: end,
    stats: computeStats(
      events: events, sessions: sessions, entries: entries, catalogItemsById: catalog,
      periodStart: start, periodEnd: end, timeZone: timeZone
    ).withSourceOrder(sourceOrder),
    activityDays: computeActivityDays(
      events: events, sessions: sessions, periodStart: start, periodEnd: end, timeZone: timeZone),
    finishedItems: finished, activeItems: active,
    averageReadingTimeBuckets: computeAverageReadingTimeBuckets(
      sessions, period, start, end, timeZone), topFacets: computeTopFacetSections(finished))
}
extension JournalSnapshot {
  public func firstJournalAtEpochMillis() -> Int64? {
    [
      events.map(\.occurredAtEpochMillis).min(), sessions.map(\.startedAtEpochMillis).min(),
      entries.map(\.updatedAtEpochMillis).min(),
    ].compactMap { $0 }.min()
  }
}
private struct DayItem: Hashable, Sendable {
  var events: [JournalReadingEvent] = [], sessions: [JournalReadingSession] = []
  var sessionPages = 0
  var sessionMillis: Int64 = 0
  var pages: Int {
    let eventPages = events.reduce(0) { $0 + $1.positivePageDelta() }
    return max(
      sessions.first.map { min(eventPages, journalPlausiblePages($0.mediaType, sessionMillis)) }
        ?? eventPages, sessionPages)
  }
}
private struct DayAccumulator {
  var eventCount = 0, books = 0, comics = 0
  var millis: Int64 = 0
  var items = ModelStringMap<DayItem>()
}
public func computeActivityDays(
  events: [JournalReadingEvent], sessions: [JournalReadingSession] = [], periodStart: Int64? = nil,
  periodEnd: Int64? = nil, timeZone: TimeZone = .current
) -> [JournalActivityDay] {
  var days: [Int: DayAccumulator] = [:]
  for event in events {
    let key = event.localDayKey(timeZone: timeZone)
    var day = days[key] ?? DayAccumulator()
    var item = days[key]?.items[event.itemId] ?? DayItem()
    day.eventCount += 1
    item.events.append(event)
    if event.eventType == .FINISHED {
      if event.mediaType() == .BOOK { day.books += 1 } else { day.comics += 1 }
    }
    day.items[event.itemId] = item
    days[key] = day
  }
  let c = calendarIn(timeZone)
  for session in sessions {
    let keys = session.activeDayKeys(periodStart, periodEnd, timeZone: timeZone)
    let pages = session.positivePageDelta()
    for (index, key) in keys.enumerated() {
      guard let startDate = dayDate(key, c),
        let endDate = c.date(byAdding: .day, value: 1, to: startDate)
      else { continue }
      let start = journalMillis(startDate)
      let end = journalMillis(endDate)
      let millis = session.activeDurationWithin(
        max(start, periodStart ?? start), min(end, periodEnd ?? end))
      var day = days[key] ?? DayAccumulator()
      var item = days[key]?.items[session.itemId] ?? DayItem()
      day.eventCount += 1
      day.millis += millis
      item.sessions.append(session)
      item.sessionMillis += millis
      item.sessionPages +=
        pages <= 0 ? 0 : pages / keys.count + (index < pages % keys.count ? 1 : 0)
      day.items[session.itemId] = item
      days[key] = day
    }
  }
  return days.keys.sorted().compactMap { key in
    guard let day = days[key], let date = dayDate(key, c) else { return nil }
    return JournalActivityDay(
      localDayKey: key, year: c.component(.year, from: date),
      month: c.component(.month, from: date) - 1, dayOfMonth: c.component(.day, from: date),
      pagesRead: day.items.values.reduce(0) { $0 + $1.pages }, eventCount: day.eventCount,
      finishedBooks: day.books, finishedComics: day.comics, readingMillis: day.millis)
  }
}
private func dayDate(_ key: Int, _ c: Calendar) -> Date? {
  guard let first = c.date(from: DateComponents(year: key / 1000, month: 1, day: 1)) else {
    return nil
  }
  return c.date(byAdding: .day, value: key % 1000 - 1, to: first)
}
extension Array where Element == JournalReadingEvent {
  func inPeriod(_ start: Int64, _ end: Int64) -> Self {
    filter { $0.occurredAtEpochMillis >= start && $0.occurredAtEpochMillis < end }
  }
}
extension Array where Element == JournalReadingSession {
  func overlappingPeriod(_ start: Int64, _ end: Int64) -> Self {
    filter { $0.startedAtEpochMillis < end && $0.endedAtEpochMillis > start }
  }
}
extension Array where Element == ItemJournalEntry {
  func ofItemsReadIn(_ events: [JournalReadingEvent], _ sessions: [JournalReadingSession]) -> Self {
    let ids = ModelStringSet(events.map(\.itemId) + sessions.map(\.itemId))
    return filter { ids.contains($0.itemId) }
  }
}
extension JournalReadingEvent {
  func localDayKey(timeZone: TimeZone = .current) -> Int {
    localDateKey(occurredAtEpochMillis, timeZone: timeZone)
  }
}
extension JournalReadingSession {
  func activeDayKeys(_ periodStart: Int64?, _ periodEnd: Int64?, timeZone: TimeZone = .current)
    -> [Int]
  {
    let start = max(startedAtEpochMillis, periodStart ?? startedAtEpochMillis)
    let end = min(endedAtEpochMillis, periodEnd ?? endedAtEpochMillis)
    guard end > start else { return [] }
    let c = calendarIn(timeZone)
    var cursor = c.startOfDay(for: journalDate(start))
    var keys: [Int] = []
    while journalMillis(cursor) < end {
      keys.append(localDateKey(journalMillis(cursor), timeZone: timeZone))
      guard let next = c.date(byAdding: .day, value: 1, to: cursor), next > cursor else { break }
      cursor = next
    }
    return keys
  }
  func activeDurationWithin(_ start: Int64?, _ end: Int64?) -> Int64 {
    let active = max(0, durationMillis)
    if active <= 0 { return 0 }
    guard let start, let end else { return active }
    let wall = max(0, endedAtEpochMillis - startedAtEpochMillis)
    if wall <= 0 { return 0 }
    let clipped = max(0, min(endedAtEpochMillis, end) - max(startedAtEpochMillis, start))
    return Int64(floor(Double(active) * Double(clipped) / Double(wall) + 0.5))
  }
}
extension JournalPeriodOverview {
  func hourlyReading(_ sessions: [JournalReadingSession], timeZone: TimeZone) -> [JournalTimeBucket] {
    guard period == .YEAR else { return averageReadingTimeBuckets }
    return computeAverageReadingTimeBuckets(
      sessions.overlappingPeriod(periodStartEpochMillis, periodEndEpochMillis), .MONTH,
      periodStartEpochMillis, periodEndEpochMillis, timeZone)
  }
}

private func computeAverageReadingTimeBuckets(
  _ sessions: [JournalReadingSession], _ period: JournalPeriod, _ start: Int64, _ end: Int64,
  _ zone: TimeZone
) -> [JournalTimeBucket] {
  let c = calendarIn(zone)
  var totals: [Int: Int64] = [:]
  for session in sessions {
    var cursor = max(session.startedAtEpochMillis, start)
    let limit = min(session.endedAtEpochMillis, end)
    while cursor < limit {
      let date = journalDate(cursor)
      let key =
        c.component(period == .MONTH ? .hour : .month, from: journalDate(cursor))
        - (period == .YEAR ? 1 : 0)
      let boundary: Date?
      if period == .MONTH {
        boundary = c.date(byAdding: .hour, value: 1, to: date).flatMap { next in
          // Java Calendar.set rebuilds wall time after add, choosing the later
          // (standard-time) occurrence when the hour repeats in autumn.
          var fields = c.dateComponents([.era, .year, .month, .day, .hour], from: next)
          fields.minute = 0
          fields.second = 0
          // Matching whole seconds also clears subsecond time. An explicit nanosecond
          // match makes Foundation ignore the repeated-time policy.
          return c.nextDate(
            after: c.startOfDay(for: next).addingTimeInterval(-1), matching: fields,
            matchingPolicy: .nextTimePreservingSmallerComponents, repeatedTimePolicy: .last)
        }
      } else {
        var fields = c.dateComponents([.era, .year, .month], from: date)
        fields.day = 1
        boundary = c.date(from: fields).flatMap { c.date(byAdding: .month, value: 1, to: $0) }
      }
      guard let boundary else { break }
      let segmentEnd = min(limit, journalMillis(boundary))
      if segmentEnd <= cursor { break }
      totals[key, default: 0] += session.activeDurationWithin(cursor, segmentEnd)
      cursor = segmentEnd
    }
  }
  return (0..<(period == .MONTH ? 24 : 12)).map { key in
    let date =
      period == .MONTH
      ? journalDate(start)
      : c.date(byAdding: .month, value: key, to: journalDate(start)) ?? journalDate(start)
    let days = max(1, c.range(of: .day, in: .month, for: date)?.count ?? 1)
    let total = totals[key] ?? 0
    return JournalTimeBucket(
      key: key, label: period == .MONTH ? String(format: "%02d", key) : shortMonthName(key),
      totalMillis: total, averageMillis: total / Int64(days))
  }
}
private func computeTopFacetSections(_ finished: [JournalItemSummary]) -> [JournalFacetSection] {
  func section(
    _ title: String, _ media: JournalMediaType, _ facet: JournalFacetType,
    _ values: (ReadableItem) -> [String]
  ) -> JournalFacetSection {
    var groups = ModelStringMap<[String]>()
    for summary in finished {
      let type =
        summary.catalogItem?.journalMediaType()
        ?? classifyJournalMedia(
          sourceType: summary.item.sourceType, itemKind: summary.item.itemKind,
          format: summary.item.format)
      guard type == media, let item = summary.catalogItem else { continue }
      for label in values(item) { groups[label, default: []].append(summary.item.itemId) }
    }
    let rows = groups.map {
      JournalFacetRow(label: $0.key, itemIds: distinctText($0.value).sorted(by: textLess))
    }.sorted { $0.count != $1.count ? $0.count > $1.count : textLess($0.label, $1.label) }
    return JournalFacetSection(title: title, mediaType: media, facetType: facet, rows: rows)
  }
  return [
    section("Book genres", .BOOK, .GENRE) { $0.facetMetadata().genres },
    section("Book authors", .BOOK, .AUTHOR) { $0.facetMetadata().authors },
    section("Comic genres", .COMIC, .GENRE) { $0.facetMetadata().genres },
    section("Comic tags", .COMIC, .TAG) { $0.facetMetadata().tags },
    section("Comic writers", .COMIC, .WRITER) { $0.facetMetadata().writers },
    section("Comic pencillers", .COMIC, .PENCILLER) { $0.facetMetadata().pencillers },
  ]
}
private struct CatalogKey: Hashable, Sendable {
  let source: SourceType
  let library: [UInt16]?
  let title: [UInt16]
  let format: FormatType
}
private final class JournalCatalogItemLookup {
  let items: [ReadableItem]
  let byId: ModelStringMap<ReadableItem>
  lazy var byKey: [CatalogKey: [ReadableItem]] = {
    var result: [CatalogKey: [ReadableItem]] = [:]
    for item in items {
      for title in distinctBy(
        [item.title, item.libraryDisplayLabel(), item.libraryPrimaryText()],
        { textKey(rootLower(trimmed($0))) })
      {
        for key in keys(item.sourceType, item.libraryId, title, item.format) {
          result[key, default: []].append(item)
        }
      }
    }
    return result
  }()
  init(_ items: [ReadableItem]) {
    self.items = items
    byId = ModelStringMap(items.map { ($0.id, $0) })
  }
  func keys(_ source: SourceType, _ library: String, _ title: String, _ format: FormatType)
    -> [CatalogKey]
  {
    [textKey(library), nil].map {
      CatalogKey(
        source: source, library: $0, title: textKey(rootLower(trimmed(title))), format: format)
    }
  }
  func find(
    _ id: String, _ events: [JournalReadingEvent], _ sessions: [JournalReadingSession],
    _ entry: ItemJournalEntry?
  ) -> ReadableItem? {
    if let item = byId[id] { return item }
    var candidates =
      events.reversed().flatMap { keys($0.sourceType, $0.libraryId, $0.itemTitle, $0.format) }
      + sessions.reversed().flatMap { keys($0.sourceType, $0.libraryId, $0.itemTitle, $0.format) }
    if let entry {
      candidates += keys(entry.sourceType, entry.libraryId, entry.itemTitle, entry.format)
    }
    for key in candidates {
      if let matches = byKey[key], matches.count == 1 { return matches.first }
    }
    return nil
  }
}
