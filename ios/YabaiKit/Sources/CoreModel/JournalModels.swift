// Port of JournalModels.kt. Keep behavior aligned with Android.
import Foundation

public enum JournalReadingEventType: String, CaseIterable, Sendable, Hashable {
  case STARTED, CONTINUED, FINISHED
}

public enum JournalPeriod: String, CaseIterable, Sendable, Hashable {
  case MONTH, YEAR
}

public enum JournalMediaType: String, CaseIterable, Sendable, Hashable {
  case BOOK, COMIC
}

public enum JournalFacetType: String, CaseIterable, Sendable, Hashable {
  case AUTHOR, WRITER, PENCILLER, GENRE, TAG
}

public struct JournalReadingEvent: Hashable, Sendable, ModelCopying {
  public var id: String
  public var itemId: String
  public var sourceType: SourceType
  public var libraryId: String
  public var itemTitle: String
  public var coverUrl: String?
  public var itemKind: ReadableItemKind
  public var format: FormatType
  public var eventType: JournalReadingEventType
  public var fromPercent: Double?
  public var toPercent: Double?
  public var fromPage: Int?
  public var toPage: Int?
  public var pageCount: Int?
  public var occurredAtEpochMillis: Int64
  public var remoteEventId: String?
  public var remoteUpdatedAtEpochMillis: Int64?
  public var syncState: SyncState

  public init(
    id: String,
    itemId: String,
    sourceType: SourceType,
    libraryId: String,
    itemTitle: String,
    coverUrl: String?,
    itemKind: ReadableItemKind,
    format: FormatType,
    eventType: JournalReadingEventType,
    fromPercent: Double?,
    toPercent: Double?,
    fromPage: Int?,
    toPage: Int?,
    pageCount: Int?,
    occurredAtEpochMillis: Int64,
    remoteEventId: String? = nil,
    remoteUpdatedAtEpochMillis: Int64? = nil,
    syncState: SyncState = SyncState.CLEAN
  ) {
    self.id = id
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
    self.eventType = eventType
    self.fromPercent = fromPercent
    self.toPercent = toPercent
    self.fromPage = fromPage
    self.toPage = toPage
    self.pageCount = pageCount
    self.occurredAtEpochMillis = occurredAtEpochMillis
    self.remoteEventId = remoteEventId
    self.remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis
    self.syncState = syncState
  }
}

public struct JournalReadingSession: Hashable, Sendable, ModelCopying {
  public var id: String
  public var itemId: String
  public var sourceType: SourceType
  public var libraryId: String
  public var itemTitle: String
  public var coverUrl: String?
  public var itemKind: ReadableItemKind
  public var format: FormatType
  public var mediaType: JournalMediaType
  public var startedAtEpochMillis: Int64
  public var endedAtEpochMillis: Int64
  public var durationMillis: Int64
  public var fromPercent: Double?
  public var toPercent: Double?
  public var fromPage: Int?
  public var toPage: Int?
  public var pageCount: Int?
  public var remoteSessionId: String?
  public var remoteUpdatedAtEpochMillis: Int64?
  public var syncState: SyncState

  public init(
    id: String,
    itemId: String,
    sourceType: SourceType,
    libraryId: String,
    itemTitle: String,
    coverUrl: String?,
    itemKind: ReadableItemKind,
    format: FormatType,
    mediaType: JournalMediaType,
    startedAtEpochMillis: Int64,
    endedAtEpochMillis: Int64,
    durationMillis: Int64,
    fromPercent: Double?,
    toPercent: Double?,
    fromPage: Int?,
    toPage: Int?,
    pageCount: Int?,
    remoteSessionId: String? = nil,
    remoteUpdatedAtEpochMillis: Int64? = nil,
    syncState: SyncState = SyncState.CLEAN
  ) {
    self.id = id
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
    self.mediaType = mediaType
    self.startedAtEpochMillis = startedAtEpochMillis
    self.endedAtEpochMillis = endedAtEpochMillis
    self.durationMillis = durationMillis
    self.fromPercent = fromPercent
    self.toPercent = toPercent
    self.fromPage = fromPage
    self.toPage = toPage
    self.pageCount = pageCount
    self.remoteSessionId = remoteSessionId
    self.remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis
    self.syncState = syncState
  }
}

public struct ItemJournalEntry: Hashable, Sendable, ModelCopying {
  public var itemId: String
  public var sourceType: SourceType
  public var libraryId: String
  public var itemTitle: String
  public var coverUrl: String?
  public var itemKind: ReadableItemKind
  public var format: FormatType
  public var rating: Int?
  public var reviewText: String
  public var reviewedAtEpochMillis: Int64?
  public var updatedAtEpochMillis: Int64
  public var remoteEntryId: String?
  public var remoteReviewNoteId: String?
  public var remoteUpdatedAtEpochMillis: Int64?
  public var syncState: SyncState

  public init(
    itemId: String,
    sourceType: SourceType,
    libraryId: String,
    itemTitle: String,
    coverUrl: String?,
    itemKind: ReadableItemKind,
    format: FormatType,
    rating: Int?,
    reviewText: String,
    reviewedAtEpochMillis: Int64?,
    updatedAtEpochMillis: Int64,
    remoteEntryId: String? = nil,
    remoteReviewNoteId: String? = nil,
    remoteUpdatedAtEpochMillis: Int64? = nil,
    syncState: SyncState = SyncState.CLEAN
  ) {
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
    self.rating = rating
    self.reviewText = reviewText
    self.reviewedAtEpochMillis = reviewedAtEpochMillis
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.remoteEntryId = remoteEntryId
    self.remoteReviewNoteId = remoteReviewNoteId
    self.remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis
    self.syncState = syncState
  }
}

public struct JournalItemRef: Hashable, Sendable, ModelCopying {
  public var itemId: String
  public var sourceType: SourceType
  public var libraryId: String
  public var itemTitle: String
  public var itemPrimaryText: String?
  public var itemSecondaryText: String?
  public var coverUrl: String?
  public var itemKind: ReadableItemKind
  public var format: FormatType

  public init(
    itemId: String,
    sourceType: SourceType,
    libraryId: String,
    itemTitle: String,
    itemPrimaryText: String? = nil,
    itemSecondaryText: String? = nil,
    coverUrl: String?,
    itemKind: ReadableItemKind,
    format: FormatType
  ) {
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.itemPrimaryText = itemPrimaryText
    self.itemSecondaryText = itemSecondaryText
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
  }
}

public struct JournalStats: Hashable, Sendable, ModelCopying {
  public var booksFinished: Int
  public var comicsFinished: Int
  public var pagesRead: Int
  public var bookPagesRead: Int
  public var comicPagesRead: Int
  public var readingTimeMillis: Int64
  public var bookReadingTimeMillis: Int64
  public var comicReadingTimeMillis: Int64
  public var activeDays: Int
  public var bookActiveDays: Int
  public var comicActiveDays: Int
  public var sourceCounts: ModelOrderedMap<SourceType, Int>
  public var formatCounts: ModelOrderedMap<FormatType, Int>
  public var ratingCountsByMediaType: ModelOrderedMap<JournalMediaType, ModelOrderedMap<Int, Int>>

  public init(
    booksFinished: Int = 0,
    comicsFinished: Int = 0,
    pagesRead: Int = 0,
    bookPagesRead: Int = 0,
    comicPagesRead: Int = 0,
    readingTimeMillis: Int64 = 0,
    bookReadingTimeMillis: Int64 = 0,
    comicReadingTimeMillis: Int64 = 0,
    activeDays: Int = 0,
    bookActiveDays: Int = 0,
    comicActiveDays: Int = 0,
    sourceCounts: ModelOrderedMap<SourceType, Int> = [:],
    formatCounts: ModelOrderedMap<FormatType, Int> = [:],
    ratingCountsByMediaType: ModelOrderedMap<JournalMediaType, ModelOrderedMap<Int, Int>> = [:]
  ) {
    self.booksFinished = booksFinished
    self.comicsFinished = comicsFinished
    self.pagesRead = pagesRead
    self.bookPagesRead = bookPagesRead
    self.comicPagesRead = comicPagesRead
    self.readingTimeMillis = readingTimeMillis
    self.bookReadingTimeMillis = bookReadingTimeMillis
    self.comicReadingTimeMillis = comicReadingTimeMillis
    self.activeDays = activeDays
    self.bookActiveDays = bookActiveDays
    self.comicActiveDays = comicActiveDays
    self.sourceCounts = sourceCounts
    self.formatCounts = formatCounts
    self.ratingCountsByMediaType = ratingCountsByMediaType
  }
}

public struct JournalActivityDay: Hashable, Sendable, ModelCopying {
  public var localDayKey: Int
  public var year: Int
  public var month: Int
  public var dayOfMonth: Int
  public var pagesRead: Int
  public var eventCount: Int
  public var finishedBooks: Int
  public var finishedComics: Int
  public var readingMillis: Int64

  public init(
    localDayKey: Int,
    year: Int,
    month: Int,
    dayOfMonth: Int,
    pagesRead: Int,
    eventCount: Int,
    finishedBooks: Int,
    finishedComics: Int,
    readingMillis: Int64 = 0
  ) {
    self.localDayKey = localDayKey
    self.year = year
    self.month = month
    self.dayOfMonth = dayOfMonth
    self.pagesRead = pagesRead
    self.eventCount = eventCount
    self.finishedBooks = finishedBooks
    self.finishedComics = finishedComics
    self.readingMillis = readingMillis
  }
}

public struct JournalPeriodOverview: Hashable, Sendable, ModelCopying {
  public var period: JournalPeriod
  public var periodStartEpochMillis: Int64
  public var periodEndEpochMillis: Int64
  public var stats: JournalStats
  public var activityDays: [JournalActivityDay]
  public var finishedItems: [JournalItemSummary]
  public var activeItems: [JournalItemSummary]
  public var averageReadingTimeBuckets: [JournalTimeBucket]
  public var topFacets: [JournalFacetSection]

  public init(
    period: JournalPeriod,
    periodStartEpochMillis: Int64,
    periodEndEpochMillis: Int64,
    stats: JournalStats,
    activityDays: [JournalActivityDay],
    finishedItems: [JournalItemSummary],
    activeItems: [JournalItemSummary] = [],
    averageReadingTimeBuckets: [JournalTimeBucket] = [],
    topFacets: [JournalFacetSection] = []
  ) {
    self.period = period
    self.periodStartEpochMillis = periodStartEpochMillis
    self.periodEndEpochMillis = periodEndEpochMillis
    self.stats = stats
    self.activityDays = activityDays
    self.finishedItems = finishedItems
    self.activeItems = activeItems
    self.averageReadingTimeBuckets = averageReadingTimeBuckets
    self.topFacets = topFacets
  }
}

public struct JournalItemSummary: Hashable, Sendable, ModelCopying {
  public var item: JournalItemRef
  public var events: [JournalReadingEvent]
  public var sessions: [JournalReadingSession]
  public var catalogItem: ReadableItem?
  public var entry: ItemJournalEntry?

  public init(
    item: JournalItemRef,
    events: [JournalReadingEvent],
    sessions: [JournalReadingSession] = [],
    catalogItem: ReadableItem? = nil,
    entry: ItemJournalEntry?
  ) {
    self.item = item
    self.events = events
    self.sessions = sessions
    self.catalogItem = catalogItem
    self.entry = entry
  }
}

public struct JournalTimeBucket: Hashable, Sendable, ModelCopying {
  public var key: Int
  public var label: String
  public var totalMillis: Int64
  public var averageMillis: Int64

  public init(
    key: Int,
    label: String,
    totalMillis: Int64,
    averageMillis: Int64
  ) {
    self.key = key
    self.label = label
    self.totalMillis = totalMillis
    self.averageMillis = averageMillis
  }
}

public struct JournalFacetSection: Hashable, Sendable, ModelCopying {
  public var title: String
  public var mediaType: JournalMediaType
  public var facetType: JournalFacetType
  public var rows: [JournalFacetRow]

  public init(
    title: String,
    mediaType: JournalMediaType,
    facetType: JournalFacetType,
    rows: [JournalFacetRow]
  ) {
    self.title = title
    self.mediaType = mediaType
    self.facetType = facetType
    self.rows = rows
  }
}

public struct JournalFacetRow: Hashable, Sendable, ModelCopying {
  public var label: String
  public var itemIds: [String]

  public init(
    label: String,
    itemIds: [String]
  ) {
    self.label = label
    self.itemIds = itemIds
  }
}

public struct JournalSnapshot: Hashable, Sendable, ModelCopying {
  public var events: [JournalReadingEvent]
  public var sessions: [JournalReadingSession]
  public var entries: [ItemJournalEntry] {
    didSet { entryIndex = JournalEntryIndex() }
  }
  private var entryIndex = JournalEntryIndex()
  public var itemSummaries: [JournalItemSummary]
  public var monthStats: JournalStats
  public var yearStats: JournalStats

  public init(
    events: [JournalReadingEvent] = [],
    sessions: [JournalReadingSession] = [],
    entries: [ItemJournalEntry] = [],
    itemSummaries: [JournalItemSummary] = [],
    monthStats: JournalStats = JournalStats(),
    yearStats: JournalStats = JournalStats()
  ) {
    self.events = events
    self.sessions = sessions
    self.entries = entries
    self.itemSummaries = itemSummaries
    self.monthStats = monthStats
    self.yearStats = yearStats
  }
}

public struct JournalProgressInput: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var page: Int?
  public var percent: Double?
  public var pageCount: Int?
  public var isFinished: Bool
  public var occurredAtEpochMillis: Int64
  public var visitStartedAtEpochMillis: Int64?

  public init(
    item: ReadableItem,
    page: Int?,
    percent: Double?,
    pageCount: Int?,
    isFinished: Bool,
    occurredAtEpochMillis: Int64,
    visitStartedAtEpochMillis: Int64? = nil
  ) {
    self.item = item
    self.page = page
    self.percent = percent
    self.pageCount = pageCount
    self.isFinished = isFinished
    self.occurredAtEpochMillis = occurredAtEpochMillis
    self.visitStartedAtEpochMillis = visitStartedAtEpochMillis
  }
}

public struct JournalReadingSessionInput: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var startedAtEpochMillis: Int64
  public var endedAtEpochMillis: Int64
  public var fromPage: Int?
  public var toPage: Int?
  public var pageCount: Int?
  public var fromPercent: Double?
  public var toPercent: Double?
  public var syncState: SyncState?

  public init(
    item: ReadableItem,
    startedAtEpochMillis: Int64,
    endedAtEpochMillis: Int64,
    fromPage: Int? = nil,
    toPage: Int? = nil,
    pageCount: Int? = nil,
    fromPercent: Double? = nil,
    toPercent: Double? = nil,
    syncState: SyncState? = nil
  ) {
    self.item = item
    self.startedAtEpochMillis = startedAtEpochMillis
    self.endedAtEpochMillis = endedAtEpochMillis
    self.fromPage = fromPage
    self.toPage = toPage
    self.pageCount = pageCount
    self.fromPercent = fromPercent
    self.toPercent = toPercent
    self.syncState = syncState
  }
}

public func classifyJournalMedia(
  sourceType: SourceType, itemKind: ReadableItemKind, format: FormatType
) -> JournalMediaType { itemKind == .COMIC ? .COMIC : .BOOK }
extension ReadableItem {
  public func journalMediaType() -> JournalMediaType {
    classifyJournalMedia(sourceType: sourceType, itemKind: kind, format: format)
  }
  public func toJournalEntry(
    rating: Int?, reviewText: String, reviewedAtEpochMillis: Int64?, updatedAtEpochMillis: Int64
  ) -> ItemJournalEntry {
    ItemJournalEntry(
      itemId: id, sourceType: sourceType, libraryId: libraryId, itemTitle: title,
      coverUrl: coverUrl, itemKind: kind,
      format: format, rating: rating.map { clamped($0, 1, 10) }, reviewText: reviewText,
      reviewedAtEpochMillis: reviewedAtEpochMillis, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension JournalItemRef {
  public var displayTitle: String { nonblank(itemPrimaryText) ?? itemTitle }
  public var displaySubtitle: String? {
    nonblank(itemSecondaryText).flatMap { textEquals($0, displayTitle) ? nil : $0 }
  }
  public func toJournalEntry(
    rating: Int?, reviewText: String, reviewedAtEpochMillis: Int64?, updatedAtEpochMillis: Int64
  ) -> ItemJournalEntry {
    ItemJournalEntry(
      itemId: itemId, sourceType: sourceType, libraryId: libraryId, itemTitle: itemTitle,
      coverUrl: coverUrl, itemKind: itemKind,
      format: format, rating: rating.map { clamped($0, 1, 10) }, reviewText: reviewText,
      reviewedAtEpochMillis: reviewedAtEpochMillis, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension JournalItemSummary {
  public var startedAtEpochMillis: Int64? {
    events.filter { $0.eventType == .STARTED }.map(\.occurredAtEpochMillis).min()
      ?? events.map(\.occurredAtEpochMillis).min()
  }
  public var finishedAtEpochMillis: Int64? {
    events.filter { $0.eventType == .FINISHED }.map(\.occurredAtEpochMillis).max()
  }
  public func finishedAtWithin(startEpochMillis: Int64, endEpochMillis: Int64) -> Int64? {
    events.filter {
      $0.eventType == .FINISHED && $0.occurredAtEpochMillis >= startEpochMillis
        && $0.occurredAtEpochMillis < endEpochMillis
    }.map(\.occurredAtEpochMillis).max()
  }
  public var lastActivityAtEpochMillis: Int64 {
    [
      events.map(\.occurredAtEpochMillis).max(), sessions.map(\.endedAtEpochMillis).max(),
      entry?.updatedAtEpochMillis,
    ].compactMap { $0 }.max() ?? 0
  }
  public var continuedDatesEpochMillis: [Int64] {
    distinctBy(
      events.filter { $0.eventType == .CONTINUED }.map(\.occurredAtEpochMillis), localDateKey
    ).sorted()
  }
  public var isFinished: Bool { finishedAtEpochMillis != nil }
  public var totalReadingTimeMillis: Int64 {
    sessions.reduce(0) { $0 &+ max($1.durationMillis, 0) }
  }
  public var sessionCount: Int { sessions.count }
  public var latestSession: JournalReadingSession? {
    guard let time = sessions.map(\.endedAtEpochMillis).max() else { return nil }
    return sessions.first { $0.endedAtEpochMillis == time }
  }
  public var latestProgressLabel: String {
    guard let time = events.map(\.occurredAtEpochMillis).max(),
      let event = events.first(where: { $0.occurredAtEpochMillis == time })
    else { return "" }
    if let page = event.toPage { return event.pageCount.map { "\(page) / \($0)" } ?? String(page) }
    return event.toPercent.map { "\(kotlinInt($0 * 100))%" } ?? ""
  }
}
extension JournalFacetRow { public var count: Int { itemIds.count } }
extension JournalSnapshot {
  public var entryByItemId: ModelStringMap<ItemJournalEntry> {
    entryIndex.value(for: entries)
  }
}
public func journalCalendar() -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.locale = Locale(identifier: "en_US")
  calendar.timeZone = .current
  return calendar
}
private func localDateKey(_ epochMillis: Int64) -> Int {
  let c = journalCalendar().dateComponents(
    [.year, .month, .day], from: Date(timeIntervalSince1970: Double(epochMillis) / 1000))
  return (c.year ?? 0) * 10000 + (c.month ?? 0) * 100 + (c.day ?? 0)
}
public func periodBounds(period: JournalPeriod, nowEpochMillis: Int64) -> (Int64, Int64) {
  periodBounds(period: period, nowEpochMillis: nowEpochMillis, timeZone: .current)
}

// Explicit zone for deterministic parity tests; the public API uses the device zone like Kotlin.
public func periodBounds(period: JournalPeriod, nowEpochMillis: Int64, timeZone: TimeZone) -> (
  Int64, Int64
) {
  var calendar = journalCalendar()
  calendar.timeZone = timeZone
  let date = Date(timeIntervalSince1970: Double(nowEpochMillis) / 1000)
  var fields = calendar.dateComponents([.era, .year, .month], from: date)
  fields.day = 1
  fields.hour = 0
  fields.minute = 0
  fields.second = 0
  fields.nanosecond = 0
  if period == .YEAR { fields.month = 1 }
  // Calendar.set normalizes a missing midnight to 01:00. Calendar.add then retains that
  // hour at the next boundary; dateInterval would independently reset it to midnight.
  guard let start = calendar.date(from: fields),
    let end = calendar.date(byAdding: period == .MONTH ? .month : .year, value: 1, to: start)
  else {
    // Foundation can refuse dates outside its representable calendar range. Never trap.
    return (nowEpochMillis, nowEpochMillis)
  }
  func millis(_ date: Date) -> Int64 {
    let value = (date.timeIntervalSince1970 * 1000).rounded()
    if value >= Double(Int64.max) { return Int64.max }
    if value <= Double(Int64.min) { return Int64.min }
    return value.isNaN ? nowEpochMillis : Int64(value)
  }
  return (millis(start), millis(end))
}

extension JournalReadingEvent {
  public func toItemRef() -> JournalItemRef {
    JournalItemRef(
      itemId: itemId, sourceType: sourceType, libraryId: libraryId, itemTitle: itemTitle,
      coverUrl: coverUrl, itemKind: itemKind, format: format)
  }
}
extension JournalReadingSession {
  public func toItemRef() -> JournalItemRef {
    JournalItemRef(
      itemId: itemId, sourceType: sourceType, libraryId: libraryId, itemTitle: itemTitle,
      coverUrl: coverUrl, itemKind: itemKind, format: format)
  }
}
extension ItemJournalEntry {
  public func toItemRef() -> JournalItemRef {
    JournalItemRef(
      itemId: itemId, sourceType: sourceType, libraryId: libraryId, itemTitle: itemTitle,
      coverUrl: coverUrl, itemKind: itemKind, format: format)
  }
}

public protocol JournalEventRecorder: Sendable {
  func recordReaderProgress(input: JournalProgressInput) async throws
}
public protocol JournalReadingSessionRecorder: Sendable {
  func recordReadingSession(input: JournalReadingSessionInput) async throws
}
package protocol JournalWriteOrdering: Sendable {
  func trackJournalSession(itemId: String) -> @Sendable () -> Bool
  func orderedJournalWrite(
    itemId: String, operation: @escaping @Sendable () async throws -> Void
  ) -> @Sendable () async throws -> Void
}
public enum JournalReviewNoteUpdate: Sendable {
  case unchanged
  case replace(String?)
}

public protocol JournalRepository: JournalEventRecorder {
  func observeSnapshot() -> ModelFlow<JournalSnapshot>
  func observeSnapshot(extraCatalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<JournalSnapshot>
  func observeSnapshotForCatalog(catalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<
    JournalSnapshot
  >
  func observeWriteState() -> ModelFlow<JournalSnapshot>
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws
  func deleteItemJournal(itemId: String) async throws
  func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws
  func getReadingSessionsForItem(itemId: String) async throws -> [JournalReadingSession]
  func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession], preserveReviewFieldsWhenIncomingBlank: Bool,
    preserveRatingWhenIncomingBlank: Bool, preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?) async throws
  func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry]
  func getCleanJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry]
  func getJournalItemIdsForSource(sourceType: SourceType) async throws -> ModelStringSet
  func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws
    -> [JournalReadingSession]
  func settleJournalEntry(
    uploaded: ItemJournalEntry, syncState: SyncState, note: JournalReviewNoteUpdate
  ) async throws
  func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws
  func updateJournalEntryRemoteReviewNoteId(itemId: String, remoteReviewNoteId: String?)
    async throws
  func markReadingSessionSyncState(sessionId: String, syncState: SyncState) async throws
}
extension JournalRepository {
  public func observeSnapshot(extraCatalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<
    JournalSnapshot
  > { observeSnapshot() }
  public func observeSnapshotForCatalog(catalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<
    JournalSnapshot
  > { observeSnapshot(extraCatalogItems: catalogItems) }
  public func observeWriteState() -> ModelFlow<JournalSnapshot> { observeSnapshot() }
  public func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws {}
  public func getReadingSessionsForItem(itemId: String) async throws -> [JournalReadingSession] {
    []
  }
  public func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession], preserveReviewFieldsWhenIncomingBlank: Bool,
    preserveRatingWhenIncomingBlank: Bool, preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?
  ) async throws {}
  public func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession] = [], preserveReviewFieldsWhenIncomingBlank: Bool = false,
    preserveRatingWhenIncomingBlank: Bool = false,
    preserveReadingEventsWhenIncomingIncomplete: Bool = false,
    preserveReadingSessionsWhenIncomingIncomplete: Bool = false,
    readingEventReplacementItemIds: ModelStringSet? = nil,
    readingSessionReplacementItemIds: ModelStringSet? = nil,
    journalEntryReplacementItemIds: ModelStringSet? = nil,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool = false,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet? = nil, _defaults: Void = ()
  ) async throws {
    try await replaceCleanSourceJournalCache(
      sourceType: sourceType, events: events, entries: entries, sessions: sessions,
      preserveReviewFieldsWhenIncomingBlank: preserveReviewFieldsWhenIncomingBlank,
      preserveRatingWhenIncomingBlank: preserveRatingWhenIncomingBlank,
      preserveReadingEventsWhenIncomingIncomplete: preserveReadingEventsWhenIncomingIncomplete,
      preserveReadingSessionsWhenIncomingIncomplete: preserveReadingSessionsWhenIncomingIncomplete,
      readingEventReplacementItemIds: readingEventReplacementItemIds,
      readingSessionReplacementItemIds: readingSessionReplacementItemIds,
      journalEntryReplacementItemIds: journalEntryReplacementItemIds,
      preserveRatingOnlyEntriesWhenIncomingMissing: preserveRatingOnlyEntriesWhenIncomingMissing,
      ratingOnlyPreservationExcludedItemIds: ratingOnlyPreservationExcludedItemIds)
  }
  public func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws
    -> [ItemJournalEntry]
  { [] }
  public func getCleanJournalEntriesForSource(sourceType: SourceType) async throws
    -> [ItemJournalEntry]
  { [] }
  public func getJournalItemIdsForSource(sourceType: SourceType) async throws -> ModelStringSet { [] }
  public func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws
    -> [JournalReadingSession]
  { [] }
  public func settleJournalEntry(
    uploaded: ItemJournalEntry, syncState: SyncState, note: JournalReviewNoteUpdate
  ) async throws {
    // In-memory repositories. The persistent repository does this in one transaction.
    let dirty = try await getDirtyJournalEntriesForSource(sourceType: uploaded.sourceType)
    guard let current = dirty.first(where: { textEquals($0.itemId, uploaded.itemId) }) else { return }
    if case .replace(let id) = note,
      current.remoteReviewNoteId.map(textKey) == uploaded.remoteReviewNoteId.map(textKey),
      (current == uploaded || id.map(textKey) != uploaded.remoteReviewNoteId.map(textKey))
    {
      try await updateJournalEntryRemoteReviewNoteId(itemId: uploaded.itemId, remoteReviewNoteId: id)
    }
    if current == uploaded {
      try await markJournalEntrySyncState(itemId: uploaded.itemId, syncState: syncState)
    }
  }
  public func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {}
  public func updateJournalEntryRemoteReviewNoteId(itemId: String, remoteReviewNoteId: String?)
    async throws
  {}
  public func markReadingSessionSyncState(sessionId: String, syncState: SyncState) async throws {}
}

extension JournalReadingEvent {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.itemKind == rhs.itemKind
      && lhs.format == rhs.format
      && lhs.eventType == rhs.eventType
      && lhs.fromPercent.map(doubleValueKey) == rhs.fromPercent.map(doubleValueKey)
      && lhs.toPercent.map(doubleValueKey) == rhs.toPercent.map(doubleValueKey)
      && lhs.fromPage == rhs.fromPage
      && lhs.toPage == rhs.toPage
      && lhs.pageCount == rhs.pageCount
      && lhs.occurredAtEpochMillis == rhs.occurredAtEpochMillis
      && lhs.remoteEventId.map(textKey) == rhs.remoteEventId.map(textKey)
      && lhs.remoteUpdatedAtEpochMillis == rhs.remoteUpdatedAtEpochMillis
      && lhs.syncState == rhs.syncState
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.itemTitle))
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.itemKind)
    hasher.combine(self.format)
    hasher.combine(self.eventType)
    hasher.combine(self.fromPercent.map(doubleValueKey))
    hasher.combine(self.toPercent.map(doubleValueKey))
    hasher.combine(self.fromPage)
    hasher.combine(self.toPage)
    hasher.combine(self.pageCount)
    hasher.combine(self.occurredAtEpochMillis)
    hasher.combine(self.remoteEventId.map(textKey))
    hasher.combine(self.remoteUpdatedAtEpochMillis)
    hasher.combine(self.syncState)
  }
}
extension JournalReadingSession {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.itemKind == rhs.itemKind
      && lhs.format == rhs.format
      && lhs.mediaType == rhs.mediaType
      && lhs.startedAtEpochMillis == rhs.startedAtEpochMillis
      && lhs.endedAtEpochMillis == rhs.endedAtEpochMillis
      && lhs.durationMillis == rhs.durationMillis
      && lhs.fromPercent.map(doubleValueKey) == rhs.fromPercent.map(doubleValueKey)
      && lhs.toPercent.map(doubleValueKey) == rhs.toPercent.map(doubleValueKey)
      && lhs.fromPage == rhs.fromPage
      && lhs.toPage == rhs.toPage
      && lhs.pageCount == rhs.pageCount
      && lhs.remoteSessionId.map(textKey) == rhs.remoteSessionId.map(textKey)
      && lhs.remoteUpdatedAtEpochMillis == rhs.remoteUpdatedAtEpochMillis
      && lhs.syncState == rhs.syncState
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.itemTitle))
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.itemKind)
    hasher.combine(self.format)
    hasher.combine(self.mediaType)
    hasher.combine(self.startedAtEpochMillis)
    hasher.combine(self.endedAtEpochMillis)
    hasher.combine(self.durationMillis)
    hasher.combine(self.fromPercent.map(doubleValueKey))
    hasher.combine(self.toPercent.map(doubleValueKey))
    hasher.combine(self.fromPage)
    hasher.combine(self.toPage)
    hasher.combine(self.pageCount)
    hasher.combine(self.remoteSessionId.map(textKey))
    hasher.combine(self.remoteUpdatedAtEpochMillis)
    hasher.combine(self.syncState)
  }
}
extension ItemJournalEntry {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.itemKind == rhs.itemKind
      && lhs.format == rhs.format
      && lhs.rating == rhs.rating
      && textKey(lhs.reviewText) == textKey(rhs.reviewText)
      && lhs.reviewedAtEpochMillis == rhs.reviewedAtEpochMillis
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.remoteEntryId.map(textKey) == rhs.remoteEntryId.map(textKey)
      && lhs.remoteReviewNoteId.map(textKey) == rhs.remoteReviewNoteId.map(textKey)
      && lhs.remoteUpdatedAtEpochMillis == rhs.remoteUpdatedAtEpochMillis
      && lhs.syncState == rhs.syncState
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.itemTitle))
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.itemKind)
    hasher.combine(self.format)
    hasher.combine(self.rating)
    hasher.combine(textKey(self.reviewText))
    hasher.combine(self.reviewedAtEpochMillis)
    hasher.combine(self.updatedAtEpochMillis)
    hasher.combine(self.remoteEntryId.map(textKey))
    hasher.combine(self.remoteReviewNoteId.map(textKey))
    hasher.combine(self.remoteUpdatedAtEpochMillis)
    hasher.combine(self.syncState)
  }
}
extension JournalItemRef {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.itemPrimaryText.map(textKey) == rhs.itemPrimaryText.map(textKey)
      && lhs.itemSecondaryText.map(textKey) == rhs.itemSecondaryText.map(textKey)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.itemKind == rhs.itemKind
      && lhs.format == rhs.format
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.itemTitle))
    hasher.combine(self.itemPrimaryText.map(textKey))
    hasher.combine(self.itemSecondaryText.map(textKey))
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.itemKind)
    hasher.combine(self.format)
  }
}
extension JournalTimeBucket {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.key == rhs.key
      && textKey(lhs.label) == textKey(rhs.label)
      && lhs.totalMillis == rhs.totalMillis
      && lhs.averageMillis == rhs.averageMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.key)
    hasher.combine(textKey(self.label))
    hasher.combine(self.totalMillis)
    hasher.combine(self.averageMillis)
  }
}
extension JournalFacetSection {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && lhs.mediaType == rhs.mediaType
      && lhs.facetType == rhs.facetType
      && lhs.rows == rhs.rows
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(self.mediaType)
    hasher.combine(self.facetType)
    hasher.combine(self.rows)
  }
}
extension JournalFacetRow {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label)
      && lhs.itemIds.map(textKey) == rhs.itemIds.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(self.itemIds.map(textKey))
  }
}
extension JournalProgressInput {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.item == rhs.item
      && lhs.page == rhs.page
      && lhs.percent.map(doubleValueKey) == rhs.percent.map(doubleValueKey)
      && lhs.pageCount == rhs.pageCount
      && lhs.isFinished == rhs.isFinished
      && lhs.occurredAtEpochMillis == rhs.occurredAtEpochMillis
      && lhs.visitStartedAtEpochMillis == rhs.visitStartedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.item)
    hasher.combine(self.page)
    hasher.combine(self.percent.map(doubleValueKey))
    hasher.combine(self.pageCount)
    hasher.combine(self.isFinished)
    hasher.combine(self.occurredAtEpochMillis)
    hasher.combine(self.visitStartedAtEpochMillis)
  }
}
extension JournalReadingSessionInput {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.item == rhs.item
      && lhs.startedAtEpochMillis == rhs.startedAtEpochMillis
      && lhs.endedAtEpochMillis == rhs.endedAtEpochMillis
      && lhs.fromPage == rhs.fromPage
      && lhs.toPage == rhs.toPage
      && lhs.pageCount == rhs.pageCount
      && lhs.fromPercent.map(doubleValueKey) == rhs.fromPercent.map(doubleValueKey)
      && lhs.toPercent.map(doubleValueKey) == rhs.toPercent.map(doubleValueKey)
      && lhs.syncState == rhs.syncState
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.item)
    hasher.combine(self.startedAtEpochMillis)
    hasher.combine(self.endedAtEpochMillis)
    hasher.combine(self.fromPage)
    hasher.combine(self.toPage)
    hasher.combine(self.pageCount)
    hasher.combine(self.fromPercent.map(doubleValueKey))
    hasher.combine(self.toPercent.map(doubleValueKey))
    hasher.combine(self.syncState)
  }
}
