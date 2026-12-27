import CoreCommon
import CoreModel
import DataRepository
import FeatureJournal
import FeatureReaderCore
import Testing

@testable import AppCore

private final class DelayedJournal: JournalRepository, OrderedJournalRecorder {
  let journalWrites = JournalWriteQueue()
  let started = ReaderTestGate()
  let release = ReaderTestGate()
  let writes = CurrentValueFlow<[String]>([])
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { ModelFlow { AsyncThrowingStream { $0.finish() } } }
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
  func recordReaderProgress(input: JournalProgressInput) async throws {
    started.open()
    try await release.wait()
    writes.update { $0.append("finish") }
  }
  func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws {
    writes.update { $0.append("undo") }
  }
  func deleteItemJournal(itemId: String) async throws { writes.update { $0.append("delete") } }
}

struct JournalRecordingAdaptersAddedTest {
  @Test func droppedReadStatusDoesNotBlockLaterWrite() async throws {
    let h = try ReaderPersistenceHarness()
    defer { h.scope.cancel() }
    let journal = DelayedJournal()
    let apply = ApplyReadStatusChangeUseCase(
      progressSyncStore: ReaderSessionProgressStoreAdapter(readerSessionStore: h.store),
      journalRepository: journal)
    let item = persistenceItem()
    // The user's scope can stop before it calls the deferred journal operation.
    _ = apply.begin(item: item, markAsRead: true)
    journal.journalWrites.enqueue(itemId: item.id, launch: h.scope.launch) {
      try await journal.deleteItemJournal(itemId: item.id)
    }
    try await h.drain()
    #expect(journal.writes.value == ["delete"])
  }

  @MainActor @Test func markUnreadWaitsForEarlierFinish() async throws {
    let h = try ReaderPersistenceHarness()
    let journal = DelayedJournal()
    let apply = ApplyReadStatusChangeUseCase(
      progressSyncStore: ReaderSessionProgressStoreAdapter(readerSessionStore: h.store),
      journalRepository: journal)
    let item = persistenceItem()
    let read = try #require(apply.begin(item: item, markAsRead: true))
    let unread = try #require(apply.begin(item: item, markAsRead: false))
    // Let the second tap's task start first, then hold the finish inside the recorder.
    h.scope.launch { try await unread() }
    for _ in 0..<100 where journal.writes.value.isEmpty { try await Task.sleep(for: .milliseconds(1)) }
    h.scope.launch { try await read() }
    try await journal.started.wait()
    journal.release.open()
    try await h.drain()
    #expect(journal.writes.value == ["finish", "undo"])
  }

  @Test("Added: session decorator forwards every non-recording operation")
  func addedSessionDecoratorForwarding() async throws {
    let h = try ReaderPersistenceHarness()
    let recorder = RecordingJournalEvents()
    let item = persistenceItem()
    let store = JournalRecordingReaderSessionStore(
      delegate: h.store, journalEventRecorder: recorder, scope: h.scope)
    #expect(store.isHydratedFlow === h.store.isHydratedFlow)
    #expect(store.progressByItemIdFlow === h.store.progressByItemIdFlow)
    #expect(store.sessionByItemIdFlow === h.store.sessionByItemIdFlow)
    store.updateSession(item: item, pageCount: 20, preferences: ["mode": "night"])
    #expect(store.getSession(item: item)?.preferences["mode"] == "night")
    let replacement = ReaderSessionSnapshot(itemId: item.id, pageCount: 30)
    store.replaceSession(itemId: item.id, replacement: replacement)
    #expect(store.getSession(item: item) == replacement)
    h.store.saveProgress(item: item, locator: ReaderLocator(locatorType: .PAGE, page: 5))
    let progress = try #require(store.getProgress(item: item))
    #expect(try await store.replaceProgressIfCurrent(expected: progress, replacement: nil))
    #expect(store.getProgress(item: item) == nil)
    h.store.saveProgress(item: item, locator: ReaderLocator(locatorType: .PAGE, page: 3))
    store.clearProgress(itemId: item.id)
    #expect(store.getProgress(item: item) == nil)
    store.clearItem(itemId: item.id)
    #expect(store.getSession(item: item) == nil)
    store.restoreItem(itemId: item.id)
    store.updateSession(item: item, pageCount: 18)
    store.requestFlushPendingWrites()
    try await store.flushPendingWrites()
    #expect(try persistenceSingle(await h.sessions.dao.getAll()).pageCount == 18)
    try await h.drain()
    #expect(recorder.inputs.withLock { $0.isEmpty })
  }
  @Test("Added: comic decorator forwards flows and flushes and uses the injected clock")
  func addedComicDecoratorForwardingAndClock() async throws {
    let item = persistenceItem()
    let delegate = RecordingComicProgress(item: persistenceItem(), page: 4)
    let scope = TaskScope()
    let recorder = RecordingJournalEvents()
    let store = JournalRecordingComicReaderProgressStore(
      delegate: delegate, journalEventRecorder: recorder,
      visitStartedAt: { _ in 300 }, scope: scope, clock: { 999 })
    #expect(store.isHydratedFlow === delegate.isHydratedFlow)
    #expect(store.savedPagesFlow === delegate.savedPagesFlow)
    #expect(store.loadPage(item: item) == 4)
    store.savePage(item: item, pageIndex: 99, pageCount: 10, isFinished: true)
    try await drainReaderScope(scope)
    let input = try persistenceSingle(recorder.inputs.withLock { $0 })
    #expect(input.page == 10)
    #expect(input.percent == 1)
    #expect(input.pageCount == 10)
    #expect(input.isFinished)
    #expect(input.occurredAtEpochMillis == 999)
    #expect(input.visitStartedAtEpochMillis == 300)
    try await store.flushPendingWrites()
    store.requestFlushPendingWrites()
    #expect(delegate.flushes.withLock { $0 } == 1)
    #expect(delegate.requests.withLock { $0 } == 1)
    store.savePage(item: item, pageIndex: 0, pageCount: 0, isFinished: false)
    try await drainReaderScope(scope)
    #expect(recorder.inputs.withLock { $0.count } == 1)
  }
  @Test("Added: session CFI and percent pages stay unchanged, with item page-count fallback")
  func addedSessionLocatorMappingAndPageCountFallback() async throws {
    let h = try ReaderPersistenceHarness()
    let recorder = RecordingJournalEvents()
    let item = persistenceItem()
    let store = JournalRecordingReaderSessionStore(
      delegate: h.store, journalEventRecorder: recorder, scope: h.scope)
    for locator in [LocatorType.CFI, .PERCENT] {
      store.saveProgress(
        item: item, locator: ReaderLocator(locatorType: locator, page: 3, cfi: "cfi", percent: 0.3),
        isFinished: false, isExplicitUnreadReset: true, syncState: .DIRTY, updatedAtEpochMillis: 123
      )
      try await h.drain()
    }
    let inputs = recorder.inputs.withLock { $0 }
    #expect(inputs.count == 2)
    for input in inputs {
      #expect(input.page == 3)
      #expect(input.pageCount == item.pageCount)
      #expect(input.percent == 0.3)
      #expect(input.occurredAtEpochMillis == 123)
      #expect(input.visitStartedAtEpochMillis == nil)
    }
  }
  @Test("Added: explicit reading-session sync state overrides the source default")
  func addedRemoteRecorderKeepsExplicitSyncState() async throws {
    let recorder = RecordingReadingSessions()
    let store = RemoteAwareJournalReadingSessionRecorder(delegate: recorder)
    var input = readerJournalInput(source: .GRIMMORY)
    input.syncState = .CLEAN
    try await store.recordReadingSession(input: input)
    #expect(try persistenceSingle(recorder.inputs.withLock { $0 }) == input)
  }
}
