import CoreDatabase
import CoreModel
import Foundation
import Testing

@testable import FeatureJournal

struct UnknownJournalSourceIntegrationTest {
  @Test("journal rows totals per-source counts and write snapshot omit unknown sources", arguments: ["BOOKORBIT", "STUMP"])
  func unknownSourcesOmitted(unknownSource: String) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repository = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db),
      stateComputer: JournalStateComputer(nowEpochMillis: { unknownNow }),
      nowEpochMillis: { unknownNow })
    for source in SourceType.allCases { _ = try await seed(dao, source.rawValue, .DIRTY) }
    let before = try #require(try await first(repository.observeSnapshot()))
    let writesBefore = try #require(try await first(repository.observeWriteState()))
    #expect(before.events.count == SourceType.allCases.count)
    #expect(before.monthStats.sourceCounts == ModelOrderedMap(SourceType.allCases.map { ($0, 1) }))
    #expect(before.monthStats.booksFinished == SourceType.allCases.count)
    #expect(before.monthStats.readingTimeMillis == Int64(SourceType.allCases.count) * duration)
    var hidden: [String] = []
    for state: SyncState in [.DIRTY, .FAILED, .CLEAN, .LOCAL_ONLY] {
      hidden.append(try await seed(dao, unknownSource, state))
    }
    #expect(try await first(repository.observeSnapshot()) == before)
    #expect(try await first(repository.observeWriteState()) == writesBefore)
    for id in hidden { #expect(try await repository.getReadingSessionsForItem(itemId: id).isEmpty) }
    for source in SourceType.allCases {
      #expect(
        try await repository.getDirtyJournalEntriesForSource(sourceType: source).map(\.itemId) == [
          "\(source.rawValue):DIRTY"
        ])
      #expect(
        try await repository.getDirtyReadingSessionsForSource(sourceType: source).map(\.itemId) == [
          "\(source.rawValue):DIRTY"
        ])
    }
    #expect(
      try await first(dao.observeReadingSessions())?.count == SourceType.allCases.count
        + hidden.count)
  }
  // The server push portion of this Kotlin case belongs to the deferred server targets.
  @Test(
    "server pushes and cache refresh leave hidden sessions dates and entries byte for byte unchanged — cache refresh portion",
    arguments: ["BOOKORBIT", "STUMP"]
  )
  func cacheRefreshPreservesHiddenRows(unknownSource: String) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    _ = try await seed(dao, "GRIMMORY", .DIRTY)
    _ = try await seed(dao, "KAVITA", .DIRTY)
    for state: SyncState in [.DIRTY, .FAILED, .CLEAN, .LOCAL_ONLY] {
      _ = try await seed(dao, unknownSource, state)
    }
    let sessions = try await first(dao.observeReadingSessions())?.filter {
      $0.sourceType == unknownSource
    }
    let events = try await dao.getReadingEvents().filter { $0.sourceType == unknownSource }
    let entries = try await first(dao.observeJournalEntries())?.filter {
      $0.sourceType == unknownSource
    }
    for source in SourceType.allCases {
      _ = try await dao.markLocalReadingSessionsCleanForSource(sourceType: source.rawValue)
      try await dao.replaceCleanSourceJournalCache(
        sourceType: source.rawValue, events: [], entries: [])
    }
    #expect(
      try await first(dao.observeReadingSessions())?.filter { $0.sourceType == unknownSource }
        == sessions)
    #expect(try await dao.getReadingEvents().filter { $0.sourceType == unknownSource } == events)
    #expect(
      try await first(dao.observeJournalEntries())?.filter { $0.sourceType == unknownSource }
        == entries)
  }
}
private let unknownNow: Int64 = 1_796_904_000_000
private let duration: Int64 = 60_000
private func first<S: AsyncSequence>(_ sequence: S) async throws -> S.Element? {
  var iterator = sequence.makeAsyncIterator()
  return try await iterator.next()
}
private func seed(_ dao: JournalDao, _ source: String, _ state: SyncState) async throws -> String {
  let id = "\(source):\(state.rawValue)"
  try await dao.insertReadingEvent(
    event: JournalReadingEventEntity(
      id: "event:\(id)", itemId: id, sourceType: source, libraryId: "library", itemTitle: id,
      coverUrl: nil,
      itemKind: "BOOK", format: "EPUB", eventType: "FINISHED", fromPercent: 0, toPercent: 1,
      fromPage: 0, toPage: 10, pageCount: 10, occurredAtEpochMillis: unknownNow,
      syncState: state.rawValue))
  try await dao.insertReadingSession(
    session: JournalReadingSessionEntity(
      id: "local:\(id)", itemId: id, sourceType: source, libraryId: "library", itemTitle: id,
      coverUrl: nil,
      itemKind: "BOOK", format: "EPUB", mediaType: "BOOK",
      startedAtEpochMillis: unknownNow - duration,
      endedAtEpochMillis: unknownNow, durationMillis: duration, fromPercent: 0, toPercent: 1,
      fromPage: 0, toPage: 10, pageCount: 10, remoteUpdatedAtEpochMillis: unknownNow,
      syncState: state.rawValue))
  try await dao.insertJournalEntry(
    entry: ItemJournalEntryEntity(
      itemId: id, sourceType: source, libraryId: "library", itemTitle: id, coverUrl: nil,
      itemKind: "BOOK", format: "EPUB", rating: 7, reviewText: "Review",
      reviewedAtEpochMillis: unknownNow,
      updatedAtEpochMillis: unknownNow, remoteReviewNoteId: "note:\(id)", syncState: state.rawValue)
  )
  return id
}
