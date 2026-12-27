import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderCore
import Testing

@testable import AppCore
@testable import FeatureJournal

@MainActor struct JournalSessionOrderTest {
  @Test func deleteAfterFlushWaitsForSession() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let journal = DelayedSessionRecorder()
    let item = persistenceItem()
    let clock = CurrentValueFlow<Int64>(100)
    let tracker = ReaderActiveSessionTracker(
      item: item, recorder: RemoteAwareJournalReadingSessionRecorder(delegate: journal),
      scope: scope, nowEpochMillis: { clock.value })
    tracker.start(page: 1, percent: nil)
    clock.set(200)
    tracker.flushAndReset(page: 2, percent: nil, pageCount: nil)
    // The slot must already belong to this session when the reader returns.
    #expect(journal.reserved.value == item.id)
    journal.journalWrites.enqueue(itemId: item.id, launch: scope.launch) {
      journal.writes.update { $0.append("delete") }
    }
    journal.release.open()
    try await drainReaderScope(scope)
    #expect(journal.writes.value == ["session", "delete"])
  }

  @Test(arguments: [false, true])
  func deleteBeforeFlushDiscardsOnlyTheOldSession(deleteCompleted: Bool) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let journal = RoomJournalRepository(
      journalDao: JournalDao(database: db), remoteCatalogDao: RemoteCatalogDao(database: db))
    let item = persistenceItem()
    let scope = TaskScope()
    defer { scope.cancel() }
    let clock = CurrentValueFlow<Int64>(100)
    let tracker = ReaderActiveSessionTracker(
      item: item, recorder: RemoteAwareJournalReadingSessionRecorder(delegate: journal),
      scope: scope, nowEpochMillis: { clock.value })
    tracker.start(page: 1, percent: nil)
    let delete = journal.orderedJournalWrite(itemId: item.id) {
      try await journal.deleteItemJournal(itemId: item.id)
    }
    if deleteCompleted { try await delete() }
    clock.set(200)
    tracker.flushAndReset(page: 2, percent: nil, pageCount: nil)
    // A genuinely new visit may start even while the requested delete is queued.
    tracker.start(page: 2, percent: nil)
    clock.set(300)
    tracker.flushAndReset(page: 3, percent: nil, pageCount: nil)
    if !deleteCompleted { try await delete() }
    try await drainReaderScope(scope)
    let rows = try await journal.getReadingSessionsForItem(itemId: item.id)
    #expect(rows.map(\.startedAtEpochMillis) == [200])
  }
}

private final class DelayedSessionRecorder: JournalReadingSessionRecorder, OrderedJournalRecorder {
  let journalWrites = JournalWriteQueue()
  let reserved = CurrentValueFlow<String?>(nil)
  let writes = CurrentValueFlow<[String]>([])
  let release = ReaderTestGate()
  func orderedJournalWrite(
    itemId: String, operation: @escaping @Sendable () async throws -> Void
  ) -> @Sendable () async throws -> Void {
    reserved.set(itemId)
    return journalWrites.reserve(itemId: itemId, operation: operation)
  }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func recordReadingSession(input: JournalReadingSessionInput) async throws {
    try await release.wait()
    writes.update { $0.append("session") }
  }
}
