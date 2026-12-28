import CoreDatabase
import Foundation
import GRDB
import Synchronization
import Testing

@testable import FeatureJournal
@testable import YabaiUI

struct RoomJournalRepositoryAddedTests {
  @Test(arguments: [false, true])
  @MainActor func deletionToastWaitsForTransaction(fail: Bool) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db))
    try await dao.insertReadingEvents(events: [jEvent(at: 100).toEntity()])
    try await dao.insertReadingSession(session: jSession(start: 100, end: 300).toEntity())
    try await dao.insertJournalEntry(entry: jEntry(rating: 8, at: 300).toEntity())
    if fail {
      try await db.write { db in
        try db.execute(sql: """
          CREATE TRIGGER reject_delete BEFORE DELETE ON item_journal_entries
          BEGIN SELECT RAISE(ABORT, 'delete failed'); END
          """)
      }
    }
    let state = JournalScreenState(snapshot: .init())
    let toasts = AppToastState()
    var pending: Task<Void, Error>?
    let screen = JournalScreen(state: state, onDeleteItemJournal: { id in
      repo.journalWrites.enqueue(itemId: id, launch: { operation in
        let task = Task { @MainActor in try await operation() }
        pending = task
        return task
      }) { try await repo.deleteItemJournal(itemId: id) }
    })
    state.deleteItemId = testBook.id
    screen.confirmDeletion(toasts: toasts)
    #expect(toasts.current == nil)
    let task = try #require(pending)
    if fail {
      await #expect(throws: DatabaseError.self) { try await task.value }
    } else {
      try await task.value
    }
    #expect(try await dao.getReadingEventsForItem(itemId: testBook.id).isEmpty == !fail)
    #expect(try await dao.getReadingSessionsForItem(itemId: testBook.id).isEmpty == !fail)
    #expect(try await (dao.getJournalEntry(itemId: testBook.id) != nil) == fail)
    let shown = try #require(toasts.current)
    #expect(shown.id == 1)
    #expect(shown.message.isError == fail)
    #expect(shown.message.text == (fail ? "Couldn’t finish removing the book" : "Removed from your journal"))
  }

  @Test func latePageCannotUndoFinishButLaterBacktrackCan() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db))
    try await repo.recordReaderProgress(input: jInput(page: 100, percent: 1, at: 300, visit: 100, finished: true))
    try await repo.recordReaderProgress(input: jInput(page: 10, percent: 0.1, at: 200, visit: 100))
    let finished = try await dao.getReadingEventsForItem(itemId: testBook.id)
    #expect(finished.map(\.eventType) == ["FINISHED"])
    try await repo.recordReaderProgress(input: jInput(page: 10, percent: 0.1, at: 400, visit: 100))
    let back = try await dao.getReadingEventsForItem(itemId: testBook.id)
    #expect(back.map(\.eventType) == ["STARTED"])
    #expect(back.first?.occurredAtEpochMillis == 400)
  }

  @Test("Added: real DAO progress writes serialize and coalesce") func progress() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db))
    try await repo.recordReaderProgress(
      input: jInput(page: 1, percent: 0.01, at: jDate(10, 10, 12)))
    try await repo.recordReaderProgress(
      input: jInput(page: 20, percent: 0.2, at: jDate(10, 10, 13)))
    let rows = try await dao.getReadingEventsForItem(itemId: testBook.id)
    #expect(rows.count == 1)
    #expect(rows.first?.toPage == 20)
    #expect(rows.first?.eventType == "STARTED")
    try await withThrowingTaskGroup(of: Void.self) { group in
      for page in [40, 60, 80] {
        group.addTask {
          try await repo.recordReaderProgress(
            input: jInput(page: page, percent: Double(page) / 100, at: jDate(10, 10, 14)))
        }
      }
      try await group.waitForAll()
    }
    let final = try await dao.getReadingEventsForItem(itemId: testBook.id)
    #expect(final.count == 1)
    #expect(final.first?.toPage == 80)
  }
  @Test("Added: real DAO session normalizes times and bounds") func session() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db))
    try await repo.recordReadingSession(
      input: JournalReadingSessionInput(
        item: testBook, startedAtEpochMillis: 10_000, endedAtEpochMillis: 1_000, fromPage: 1,
        toPage: 3, pageCount: nil, fromPercent: -1, toPercent: 2, syncState: .DIRTY))
    let rows = try await repo.getReadingSessionsForItem(itemId: testBook.id)
    let row = try #require(rows.first)
    #expect(rows.count == 1)
    #expect(row.startedAtEpochMillis == 1_000)
    #expect(row.endedAtEpochMillis == 10_000)
    #expect(row.durationMillis == 9_000)
    #expect(row.fromPercent == 0)
    #expect(row.toPercent == 1)
    #expect(row.pageCount == 100)
    #expect(row.syncState == .DIRTY)
  }
  @Test("Added: saving both entry inputs preserves remote fields and source sync state") func save()
    async throws
  {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db), nowEpochMillis: { 999 })
    for source in SourceType.allCases {
      let item = testBook.copy {
        $0.id = source.rawValue
        $0.sourceType = source
      }
      let old = jEntry(item, rating: 3, at: 100).copy {
        $0.remoteEntryId = "remote"
        $0.remoteReviewNoteId = "note"
        $0.remoteUpdatedAtEpochMillis = 50
      }
      try await dao.insertJournalEntry(entry: old.toEntity())
      try await repo.saveJournalEntry(item: item, rating: 8, reviewText: "  review  ")
      let saved = try #require(try await dao.getJournalEntry(itemId: item.id)?.toDomainOrNull())
      #expect(saved.remoteEntryId == "remote")
      #expect(saved.remoteReviewNoteId == "note")
      #expect(saved.remoteUpdatedAtEpochMillis == 50)
      #expect(saved.reviewText == "review")
      #expect(saved.reviewedAtEpochMillis == 999)
      #expect(saved.updatedAtEpochMillis == 999)
      #expect(saved.syncState == (source == .KAVITA || source == .GRIMMORY ? .DIRTY : .CLEAN))
      try await repo.saveJournalEntry(item: saved.toItemRef(), rating: nil, reviewText: "  ")
      let blank = try #require(try await dao.getJournalEntry(itemId: item.id)?.toDomainOrNull())
      #expect(blank.remoteEntryId == saved.remoteEntryId)
      #expect(blank.remoteReviewNoteId == saved.remoteReviewNoteId)
      #expect(blank.remoteUpdatedAtEpochMillis == saved.remoteUpdatedAtEpochMillis)
      #expect(blank.reviewedAtEpochMillis == nil)
      #expect(blank.reviewText == "")
      #expect(blank.syncState == saved.syncState)
    }
  }
  @Test("Added: take back finishes then delete all item journal rows") func delete() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db))
    try await dao.insertReadingEvents(events: [
      jEvent("old", type: .FINISHED, at: 100).toEntity(),
      jEvent("new", type: .FINISHED, at: 200).toEntity(), jEvent("progress", at: 300).toEntity(),
    ])
    try await dao.insertReadingSession(session: jSession(start: 100, end: 300).toEntity())
    try await dao.insertJournalEntry(entry: jEntry(rating: 8, at: 300).toEntity())
    try await repo.takeBackFinishesSince(itemId: testBook.id, sinceEpochMillis: 200)
    #expect(
      Set(try await dao.getReadingEventsForItem(itemId: testBook.id).map(\.id)) == [
        "old", "progress",
      ])
    try await repo.deleteItemJournal(itemId: testBook.id)
    #expect(try await dao.getReadingEventsForItem(itemId: testBook.id).isEmpty)
    #expect(try await dao.getReadingSessionsForItem(itemId: testBook.id).isEmpty)
    #expect(try await dao.getJournalEntry(itemId: testBook.id) == nil)
  }
  @Test("Added: write state sorts all three streams") func writeState() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let repo = RoomJournalRepository(
      journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db))
    try await dao.insertReadingEvents(events: [
      jEvent("older", at: 100).toEntity(), jEvent("newer", at: 200).toEntity(),
    ])
    try await dao.insertReadingSessions(sessions: [
      jSession("older", start: 50, end: 100).toEntity(),
      jSession("newer", start: 50, end: 200).toEntity(),
    ])
    try await dao.insertJournalEntries(entries: [
      jEntry(localBook("older"), rating: 2, at: 100).toEntity(),
      jEntry(localBook("newer"), rating: 2, at: 200).toEntity(),
    ])
    var iterator = repo.observeWriteState().makeAsyncIterator()
    let value = try #require(try await iterator.next())
    #expect(value.events.map(\.id) == ["newer", "older"])
    #expect(value.sessions.map(\.id) == ["newer", "older"])
    #expect(value.entries.map(\.itemId) == ["newer", "older"])
  }
  @Test("Added: snapshot combines real catalog with extra items, extra wins") func snapshot()
    async throws
  {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: db)
    let catalog = RemoteCatalogDao(database: db)
    let repo = RoomJournalRepository(journalDao: dao, remoteCatalogDao: catalog)
    try await catalog.insertOrReplaceLibraries(libraries: [
      Library(id: testBook.libraryId, sourceType: .GRIMMORY, title: "Books").toEntity()
    ])
    try await catalog.insertOrReplaceItems(items: [testBook.toEntity(updatedAtEpochMillis: 0)])
    try await dao.insertReadingEvent(event: jEvent().toEntity())
    let extra = testBook.copy {
      $0.coverUrl = "extra-cover"
      $0.bookMetadata = BookMetadata(authors: ["Extra author"])
    }
    let flow = ModelFlow<[ReadableItem]> {
      AsyncThrowingStream {
        $0.yield([extra])
        $0.finish()
      }
    }
    var iterator = repo.observeSnapshot(extraCatalogItems: flow).makeAsyncIterator()
    let value = try #require(try await iterator.next())
    #expect(value.itemSummaries.first?.catalogItem == extra)
    #expect(value.itemSummaries.first?.item.coverUrl == "extra-cover")
  }
  @Test("Added: combine waits for every input and cancels all upstreams") func combine()
    async throws
  {
    let first = ControlledFlow()
    let second = ControlledFlow()
    let third = ControlledFlow()
    let received = Mutex<[[Int]]>([])
    let consumer = Task {
      for try await value in combineJournalFlows([first.flow, second.flow, third.flow]) {
        received.withLock { $0.append(value) }
      }
    }
    for source in [first, second, third] { await source.waitSubscribed() }
    first.emit(1)
    second.emit(2)
    try await Task.sleep(for: .milliseconds(30))
    #expect(received.withLock { $0.isEmpty })
    third.emit(3)
    for _ in 0..<100 where received.withLock({ $0.isEmpty }) {
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(received.withLock { $0 } == [[1, 2, 3]])
    first.emit(4)
    for _ in 0..<100 where received.withLock({ $0.count < 2 }) {
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(received.withLock { $0 } == [[1, 2, 3], [4, 2, 3]])
    consumer.cancel()
    do { try await consumer.value } catch is CancellationError {} catch { throw error }
    #expect([first, second, third].allSatisfy { $0.terminated.withLock { $0 } })
  }
  @Test("Added: combine propagates an upstream failure and cancels the open sibling")
  func combineFailure() async throws {
    let first = ControlledFlow()
    let second = ControlledFlow()
    let received = Mutex<[[Int]]>([])
    let failure = Mutex<JournalFlowTestError?>(nil)
    let completed = Mutex(false)
    let consumer = Task {
      do {
        for try await value in combineJournalFlows([first.flow, second.flow]) {
          received.withLock { $0.append(value) }
        }
      } catch {
        failure.withLock { $0 = error as? JournalFlowTestError }
      }
      completed.withLock { $0 = true }
    }
    defer { consumer.cancel() }
    await first.waitSubscribed()
    await second.waitSubscribed()
    first.emit(1)
    second.emit(2)
    for _ in 0..<500 where received.withLock({ $0.isEmpty }) {
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(received.withLock { $0 } == [[1, 2]])
    first.fail(.upstream)
    for _ in 0..<500 where !completed.withLock({ $0 }) || !second.terminated.withLock({ $0 }) {
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(completed.withLock { $0 })
    #expect(failure.withLock { $0 } == .upstream)
    #expect(second.terminated.withLock { $0 })
    second.emit(3)
    try await Task.sleep(for: .milliseconds(30))
    #expect(received.withLock { $0 } == [[1, 2]])
    consumer.cancel()
    await consumer.value
  }
}
private enum JournalFlowTestError: Error { case upstream }
private final class ControlledFlow: Sendable {
  let continuation = Mutex<AsyncThrowingStream<Int, any Error>.Continuation?>(nil)
  let terminated = Mutex(false)
  var flow: ModelFlow<Int> {
    ModelFlow { [self] in
      AsyncThrowingStream { output in
        output.onTermination = { [self] _ in terminated.withLock { $0 = true } }
        continuation.withLock { $0 = output }
      }
    }
  }
  func emit(_ value: Int) { continuation.withLock { $0 }?.yield(value) }
  func fail(_ error: JournalFlowTestError) { continuation.withLock { $0 }?.finish(throwing: error) }
  func waitSubscribed() async { while continuation.withLock({ $0 == nil }) { await Task.yield() } }
}
