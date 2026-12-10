import Foundation

@testable import FeatureJournal

let journalTestZone = TimeZone(identifier: "America/New_York")!
func jDate(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, year: Int = 2026) -> Int64
{
  journalMillis(
    calendarIn(journalTestZone).date(
      from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!)
}
let testBook = ReadableItem(
  id: "grimmory:item:book", sourceType: .GRIMMORY, libraryId: "grimmory:library:books",
  title: "Book", format: .EPUB, kind: .BOOK, pageCount: 100)
func jEvent(
  _ id: String = "event", item: ReadableItem = testBook, type: JournalReadingEventType = .STARTED,
  from: Double? = nil, to: Double? = nil, fromPage: Int? = nil, page: Int? = nil,
  at: Int64 = 123_000
) -> JournalReadingEvent {
  JournalReadingEvent(
    id: id, itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
    itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
    eventType: type, fromPercent: from, toPercent: to, fromPage: fromPage, toPage: page,
    pageCount: 100, occurredAtEpochMillis: at)
}
func jSession(
  _ id: String = "session", item: ReadableItem = testBook, start: Int64, end: Int64,
  duration: Int64? = nil, from: Int? = nil, to: Int? = nil
) -> JournalReadingSession {
  JournalReadingSession(
    id: id, itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
    itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
    mediaType: item.journalMediaType(), startedAtEpochMillis: start, endedAtEpochMillis: end,
    durationMillis: duration ?? end - start, fromPercent: nil, toPercent: nil, fromPage: from,
    toPage: to, pageCount: item.pageCount)
}
func jEntry(_ item: ReadableItem = testBook, rating: Int, at: Int64) -> ItemJournalEntry {
  item.toJournalEntry(
    rating: rating, reviewText: "", reviewedAtEpochMillis: nil, updatedAtEpochMillis: at)
}
func jInput(
  page: Int? = nil, percent: Double, at: Int64 = 1_014, visit: Int64? = nil, finished: Bool = false
) -> JournalProgressInput {
  JournalProgressInput(
    item: testBook, page: page, percent: percent, pageCount: 100, isFinished: finished,
    occurredAtEpochMillis: at, visitStartedAtEpochMillis: visit)
}
func jDay(
  _ day: Int, month: Int = 10, pages: Int = 5, events: Int = 1, finished: Int = 0, millis: Int64 = 0
) -> JournalActivityDay {
  JournalActivityDay(
    localDayKey: localDateKey(jDate(month, day, 12), timeZone: journalTestZone), year: 2026,
    month: month - 1, dayOfMonth: day, pagesRead: pages, eventCount: events,
    finishedBooks: finished, finishedComics: 0, readingMillis: millis)
}
func jOverview(
  period: JournalPeriod = .MONTH, days: [JournalActivityDay] = [],
  finished: [JournalItemSummary] = [], active: [JournalItemSummary] = []
) -> JournalPeriodOverview {
  let (start, end) = periodBounds(
    period: period, nowEpochMillis: jDate(10, 10, 12), timeZone: journalTestZone)
  return JournalPeriodOverview(
    period: period, periodStartEpochMillis: start, periodEndEpochMillis: end, stats: JournalStats(),
    activityDays: days, finishedItems: finished, activeItems: active)
}
func jSummary(
  _ id: String, events: [JournalReadingEvent] = [], sessions: [JournalReadingSession] = []
) -> JournalItemSummary {
  JournalItemSummary(
    item: JournalItemRef(
      itemId: id, sourceType: .LOCAL, libraryId: "library", itemTitle: id, coverUrl: nil,
      itemKind: .BOOK, format: .EPUB), events: events, sessions: sessions, entry: nil)
}
func localBook(_ id: String) -> ReadableItem {
  testBook.copy {
    $0.id = id
    $0.title = id
    $0.sourceType = .LOCAL
    $0.libraryId = "library"
  }
}
func minuteSession(_ id: String, _ end: Int64, _ minutes: Int64) -> JournalReadingSession {
  jSession("\(id):session:\(end)", item: localBook(id), start: end - minutes * 60_000, end: end)
}

enum JournalSingleError: Error, Equatable {
  case matchCount(Int)
}

func jSingle<T>(_ elements: [T], matching predicate: (T) -> Bool = { _ in true }) throws -> T {
  let matches = elements.filter(predicate)
  guard matches.count == 1, let element = matches.first else {
    throw JournalSingleError.matchCount(matches.count)
  }
  return element
}
