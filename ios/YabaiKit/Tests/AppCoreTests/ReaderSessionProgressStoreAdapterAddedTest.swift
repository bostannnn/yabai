import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Testing

@testable import AppCore

struct ReaderSessionProgressStoreAdapterAddedTest {
  @Test("Added: adapter forwards hydration, mapped observations and current snapshot reads")
  func addedAdapterFlowsAndCurrentValues() async throws {
    let h = try ReaderPersistenceHarness()
    let adapter = ReaderSessionProgressStoreAdapter(readerSessionStore: h.store)
    var hydration = adapter.isHydratedFlow.makeAsyncIterator()
    var progress = adapter.progressByItemIdFlow.makeAsyncIterator()
    #expect(try await hydration.next() == false)
    #expect(try await progress.next() == [:])
    try await h.store.hydrate()
    #expect(try await hydration.next() == true)
    let item = persistenceItem()
    let expected = ProgressSyncSnapshot(
      itemId: item.id, locatorType: .CFI, page: 5, cfi: "cfi", percent: 0.6,
      isFinished: true, isExplicitUnreadReset: true, syncState: .FAILED, updatedAtEpochMillis: 345)
    adapter.saveProgress(
      item: item,
      locator: ProgressSyncLocator(locatorType: .CFI, page: 5, cfi: "cfi", percent: 0.6),
      isFinished: true, isExplicitUnreadReset: true, syncState: .FAILED, pageCount: 12,
      updatedAtEpochMillis: 345)
    #expect(adapter.getProgress(item: item) == expected)
    #expect(adapter.currentProgressByItemId() == [item.id: expected])
    #expect(try await progress.next() == [item.id: expected])
    #expect(h.store.getSession(item: item)?.pageCount == 12)
    #expect(adapter.getProgress(item: persistenceItem("missing")) == nil)
    // A second subscriber gets its own fresh initial value, not a shared consumed iterator.
    var second = adapter.progressByItemIdFlow.makeAsyncIterator()
    #expect(try await second.next() == [item.id: expected])
    try await h.drain()
  }
  @Test("Added: adapter forwards compare-and-replace, removal, clearProgress and clearItem")
  func addedAdapterMutations() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    let adapter = ReaderSessionProgressStoreAdapter(readerSessionStore: h.store)
    adapter.saveProgress(
      item: item, locator: ProgressSyncLocator(locatorType: .PAGE, page: 3), pageCount: 12,
      updatedAtEpochMillis: 100)
    let expected = try #require(adapter.getProgress(item: item))
    var replacement = expected
    replacement.locatorType = .PERCENT
    replacement.page = 8
    replacement.cfi = "cfi"
    replacement.percent = 0.9
    replacement.isFinished = true
    replacement.isExplicitUnreadReset = true
    replacement.syncState = .FAILED
    replacement.updatedAtEpochMillis = 200
    #expect(
      try await adapter.replaceProgressIfCurrent(expected: expected, replacement: replacement))
    #expect(adapter.getProgress(item: item) == replacement)
    #expect(try await !adapter.replaceProgressIfCurrent(expected: expected, replacement: nil))
    #expect(try await adapter.replaceProgressIfCurrent(expected: replacement, replacement: nil))
    #expect(adapter.getProgress(item: item) == nil)
    adapter.saveProgress(item: item, locator: ProgressSyncLocator(locatorType: .PAGE, page: 4))
    adapter.clearProgress(itemId: item.id)
    #expect(adapter.currentProgressByItemId().isEmpty)
    #expect(h.store.getSession(item: item)?.pageCount == 12)
    adapter.saveProgress(item: item, locator: ProgressSyncLocator(locatorType: .PAGE, page: 6))
    adapter.clearItem(itemId: item.id)
    #expect(adapter.currentProgressByItemId().isEmpty)
    #expect(h.store.getSession(item: item) == nil)
    try await h.drain()
    #expect(try await h.progress.dao.getAll().isEmpty)
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
  @Test("Added: adapter clears all comic resume fields but preserves preferences and book state")
  func addedAdapterClearLocalReaderPositionComicAndBook() async throws {
    let h = try ReaderPersistenceHarness()
    let comic = persistenceItem()
    let book = persistenceItem("book", format: .EPUB, kind: .BOOK)
    let adapter = ReaderSessionProgressStoreAdapter(readerSessionStore: h.store)
    let preferences: ModelStringMap<String> = [
      ComicsReaderModeKey: "VerticalScroll",
      ComicsResumeAnchorPageKey: "17", ComicsResumeSegmentKey: "Full",
      ComicsResumeScrollOffsetRatioKey: "0.3", ComicsResumeProgressPageKey: "18",
    ]
    for item in [comic, book] {
      h.store.updateSession(item: item, pageCount: 20, preferences: preferences)
      h.store.saveProgress(item: item, locator: ReaderLocator(locatorType: .PAGE, page: 17))
    }
    try await h.drain()
    let bookBefore = h.store.getSession(item: book)
    let insertCount = h.sessions.insertCalls.withLock { $0.count }
    adapter.clearLocalReaderPosition(item: book)
    try await h.drain()
    #expect(h.sessions.insertCalls.withLock { $0.count } == insertCount)
    #expect(h.store.getSession(item: book) == bookBefore)
    adapter.clearLocalReaderPosition(item: comic)
    #expect(
      h.store.getSession(item: comic)
        == ReaderSessionSnapshot(
          itemId: comic.id, pageCount: 20, preferences: [ComicsReaderModeKey: "VerticalScroll"]))
    #expect(adapter.getProgress(item: comic)?.page == 17)
    try await h.drain()
    let stored = try #require(await h.sessions.dao.getByItemId(itemId: comic.id))
    #expect(stored.toSnapshot() == h.store.getSession(item: comic))
  }
  @Test("Added: adapter removes an empty comic session after clearing its only position")
  func addedAdapterClearLocalReaderPositionRemovesEmptySession() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    h.store.updateSession(item: item, preferences: [ComicsResumeAnchorPageKey: "17"])
    let adapter = ReaderSessionProgressStoreAdapter(readerSessionStore: h.store)
    adapter.clearLocalReaderPosition(item: item)
    #expect(h.store.getSession(item: item) == nil)
    adapter.clearLocalReaderPosition(item: persistenceItem("missing"))
    try await h.drain()
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
}
