import CoreDatabase
import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import GRDB
import Testing

@testable import AppCore

struct ReaderSessionProgressStoreAdapterAddedTest {
  private func sync(
    _ h: ReaderPersistenceHarness, items: [ReadableItem], pulledPage: Int? = nil,
    delta: Bool = false, cancelBeforeCommit: Bool = false
  ) async throws {
    let catalog = DatabaseRemoteCatalogRepository(
      remoteCatalogDao: RemoteCatalogDao(database: h.progress.dao.database))
    let library = Library(id: "library:1", sourceType: .KAVITA, title: "Comics")
    let _: RemoteCatalogSyncOutcome<Void> = try await finalizeRemoteCatalogSync(
      sourceType: .KAVITA, fetch: RemoteCatalogFetch(libraries: [library], entries: items),
      remoteCatalogWriter: catalog,
      progressSyncStore: ReaderSessionProgressStoreAdapter(readerSessionStore: h.store).forRemotePull(),
      nowEpochMillis: 100, onProgress: { message, _ in
        if cancelBeforeCommit && message == "saving" { withUnsafeCurrentTask { $0?.cancel() } }
      }, savingMessage: "saving", applyingProgressMessage: "applying", itemOf: { $0 },
      progressOf: { item in
        pulledPage.map {
          ReadingProgress(itemId: item.id, locatorType: .PAGE, page: $0, updatedAtEpochMillis: 90)
        }
      }, writeOnlyChanges: delta
    ) { _ in RemoteCatalogProgressPushResult(session: nil, failures: []) }
  }

  @Test(arguments: [false, true])
  func returnedBookAcceptsPullAndSavesPage(delta: Bool) async throws {
    let h = try ReaderPersistenceHarness()
    let book = persistenceItem()
    try await sync(h, items: [book], pulledPage: 2)
    try await h.drain()
    #expect(try await h.progress.dao.getByItemId(itemId: book.id)?.page == 2)
    try await sync(h, items: [])
    h.store.saveProgress(item: book, locator: ReaderLocator(locatorType: .PAGE, page: 3))
    try await h.drain()
    #expect(try await h.progress.dao.getByItemId(itemId: book.id) == nil)

    try await sync(h, items: [book], pulledPage: delta ? 4 : nil, delta: delta)
    try await h.drain()
    #expect(try await h.progress.dao.getByItemId(itemId: book.id)?.page == (delta ? 4 : nil))
    h.store.saveProgress(item: book, locator: ReaderLocator(locatorType: .PAGE, page: 6))
    try await h.drain()
    #expect(try await h.progress.dao.getByItemId(itemId: book.id)?.page == 6)
  }

  @Test(arguments: [false, true])
  func uncommittedCatalogKeepsPositionsAndAcceptsSaves(cancel: Bool) async throws {
    let h = try ReaderPersistenceHarness()
    let books = [persistenceItem("clean"), persistenceItem("dirty"), persistenceItem("failed")]
    try await sync(h, items: books)
    for (book, state) in zip(books, [SyncState.CLEAN, .DIRTY, .FAILED]) {
      h.store.saveProgress(
        item: book, locator: ReaderLocator(locatorType: .PAGE, page: 2), syncState: state,
        pageCount: 10, updatedAtEpochMillis: 50)
    }
    try await h.drain()
    let before = h.store.progressByItemIdFlow.value
    if cancel {
      let task = Task { try await sync(h, items: [], cancelBeforeCommit: true) }
      await #expect(throws: CancellationError.self) { try await task.value }
    } else {
      try await h.progress.dao.database.write { db in
        try db.execute(sql: """
          CREATE TEMP TRIGGER fail_replace AFTER DELETE ON readable_items
          BEGIN SELECT RAISE(ABORT, 'failed catalog replacement'); END
          """)
      }
      await #expect(throws: DatabaseError.self) { try await sync(h, items: []) }
    }
    try await h.drain()
    let catalog = RemoteCatalogDao(database: h.progress.dao.database)
    #expect(try await catalog.getItemsForSourceType(sourceType: "KAVITA").count == books.count)
    #expect(h.store.progressByItemIdFlow.value == before)
    for book in books {
      #expect(try await h.progress.dao.getByItemId(itemId: book.id)?.toSnapshot() == before[book.id])
      #expect(h.store.getSession(item: book)?.pageCount == 10)
      h.store.saveProgress(item: book, locator: ReaderLocator(locatorType: .PAGE, page: 7))
    }
    try await h.drain()
    for book in books {
      #expect(try await h.progress.dao.getByItemId(itemId: book.id)?.page == 7)
    }
  }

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
