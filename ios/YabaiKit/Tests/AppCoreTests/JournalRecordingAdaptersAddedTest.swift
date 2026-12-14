import CoreCommon
import CoreModel
import FeatureReaderCore
import Testing

@testable import AppCore

struct JournalRecordingAdaptersAddedTest {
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
