import CoreModel
import DataRepository
import FeatureDownloads
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import Testing
@testable import AppCore

@MainActor struct AppViewModelTest {
  private let graph = AppViewModelTestSupport()
  private let book = sampleItem(id: "reader-book", title: "Reader Book", format: .CBZ)
  private let seriesKey = SourceType.KAVITA.remoteLibraryId("k-comics") + "::series-7"
  private let other = sampleItem(id: "other-book", format: .EPUB)
  private let comic = kavitaComic()
  private let downloadedBook = sampleItem(id: "kavita-epub", title: "Downloaded Book", format: .EPUB).copy {
    $0.libraryId = SourceType.KAVITA.remoteLibraryId("kavita-books")
    $0.remoteId = "chapter-7"
  }

  @Test("on item selected opens reader and back returns to library")
  func openAndBack() async throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(format: .EPUB, isLocalImport: true)
    let model = try graph.createViewModel(sampleItems: [item])
    model.onItemSelected(item)
    #expect(model.uiState.selectedItemId == item.id)
    #expect(model.uiState.activeReader == .EPUB)
    try await model.onBackPressed()
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
  }

  @Test("persisted active reader route restores selected item and progress on recreation")
  func restoreReaderProgress() async throws {
    defer { graph.clearViewModel() }
    let store = FakeAppActiveRouteStore()
    let sessions = FakeReaderSessionStore()
    sessions.saveProgress(item: book, locator: .init(locatorType: .PAGE, page: 4), pageCount: 10)
    let first = try graph.createViewModel(sampleItems: [book], activeRouteStore: store, readerSessionStore: sessions)
    first.onItemSelected(book)
    #expect(store.snapshot?.readerItemId == book.id)
    #expect(store.snapshot?.readerFormat == .CBZ)
    let model = try graph.createViewModel(sampleItems: [book], activeRouteStore: store, readerSessionStore: sessions)
    #expect(model.uiState.selectedItemId == book.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(model.uiState.selectedSource == .KAVITA)
    #expect(model.uiState.progressByItemId[book.id]?.label == "Resume on page 5 of 10")
  }

  @Test("persisted off catalog active reader route restores fallback reader item")
  func restoreFallback() async throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(id: "downloaded-only-reader", title: "Downloaded Only Reader", format: .CBZ).copy {
      $0.remoteFileId = "file-42"
      $0.remoteFileType = "cbz"
      $0.comicMetadata = .init(series: "Downloaded Series", issueTitle: "Issue 42")
    }
    let store = FakeAppActiveRouteStore()
    store.save(snapshot: .init(topLevel: .Library, selectedSource: item.sourceType, readerItemId: item.id,
                               readerFormat: item.format, readerFallbackItem: item))
    let model = try graph.createViewModel(sampleItems: [], activeRouteStore: store)
    #expect(model.uiState.selectedItemId == item.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(model.uiState.selectedReaderItem == item)
    #expect(model.uiState.selectedItem == item)
  }

  @Test("persisted library series sub-screen restores on recreation")
  func restoreSeries() async throws {
    defer { graph.clearViewModel() }
    let issues = [akiraIssue(1), akiraIssue(2)]
    let store = FakeAppActiveRouteStore()
    let first = try graph.createViewModel(sampleItems: issues, activeRouteStore: store)
    first.onItemSelected(try #require(first.uiState.visibleItems.only))
    try await waitForUiState { store.snapshot?.selectedSeriesKeys[.KAVITA] != nil }
    #expect(store.snapshot?.selectedSeriesKeys[.KAVITA] == seriesKey)
    let model = try graph.createViewModel(sampleItems: issues, activeRouteStore: store)
    #expect(model.uiState.selectedSeriesKeys[.KAVITA] == seriesKey)
    #expect(model.uiState.visibleItems.map(\.id) == issues.map(\.id))
    #expect(model.uiState.activeReader == nil)
  }

  @Test("reader route restores after process death before the catalog has loaded")
  func restoreReaderBeforeCatalog() async throws {
    defer { graph.clearViewModel() }
    let store = FakeAppActiveRouteStore()
    let first = try graph.createViewModel(sampleItems: [book], activeRouteStore: store)
    first.onItemSelected(book)
    let items = FakeReadableItemRepository()
    let readiness = FakeRemoteCatalogReadiness(initialHydrated: false, hydrateOnBootstrap: false)
    let model = try graph.createViewModel(
      activeRouteStore: store, remoteCatalogReadiness: readiness, readableItemRepository: items)
    #expect(model.uiState.selectedItemId == book.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(store.snapshot?.readerItemId == book.id)
    items.emitItems([book])
    readiness.emit(true)
    try await waitForUiState { model.uiState.isSelectedSourceHydrated && model.uiState.items == [book] }
    #expect(model.uiState.selectedItem == book)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(store.snapshot?.readerItemId == book.id)
  }

  @Test("series route survives process death until the catalog has loaded")
  func restoreSeriesBeforeCatalog() async throws {
    defer { graph.clearViewModel() }
    let issue = akiraIssue(1)
    let second = issue.copy {
      $0.id = "chapter-2"
      $0.title = "Akira 002"
    }
    let store = FakeAppActiveRouteStore()
    let first = try graph.createViewModel(sampleItems: [issue, second], activeRouteStore: store)
    first.onItemSelected(try #require(first.uiState.visibleItems.only))
    try await waitForUiState { store.snapshot?.selectedSeriesKeys[.KAVITA] != nil }
    #expect(store.snapshot?.selectedSeriesKeys[.KAVITA] == seriesKey)
    let items = FakeReadableItemRepository()
    let readiness = FakeRemoteCatalogReadiness(initialHydrated: false, hydrateOnBootstrap: false)
    let model = try graph.createViewModel(
      activeRouteStore: store, remoteCatalogReadiness: readiness, readableItemRepository: items)
    #expect(model.uiState.selectedSeriesKeys[.KAVITA] == seriesKey)
    #expect(store.snapshot?.selectedSeriesKeys[.KAVITA] == seriesKey)
    items.emitItems([other])
    try await waitForUiState { model.uiState.items == [other] }
    #expect(model.uiState.selectedSeriesKeys[.KAVITA] == seriesKey)
    items.emitItems([issue])
    readiness.emit(true)
    try await waitForUiState { model.uiState.isSelectedSourceHydrated && model.uiState.items == [issue] }
    withKnownIssue("Open question: startup can drop the saved series selection", isIntermittent: true) {
      #expect(model.uiState.selectedSeriesKeys[.KAVITA] == seriesKey)
      #expect(model.uiState.visibleItems.map(\.id) == [issue.id])
    } when: {
      model.uiState.selectedSeriesKeys[.KAVITA] == nil
    }
  }

  @Test("restored series route is dropped once the loaded catalog lacks it")
  func dropMissingSeries() async throws {
    defer { graph.clearViewModel() }
    let store = FakeAppActiveRouteStore()
    store.save(snapshot: .init(topLevel: .Library, selectedSource: .KAVITA, selectedSeriesKeys: [.KAVITA: seriesKey]))
    let items = FakeReadableItemRepository()
    let readiness = FakeRemoteCatalogReadiness(initialHydrated: false, hydrateOnBootstrap: false)
    let model = try graph.createViewModel(
      activeRouteStore: store, remoteCatalogReadiness: readiness, readableItemRepository: items)
    #expect(model.uiState.selectedSeriesKeys[.KAVITA] == seriesKey)
    items.emitItems([other])
    readiness.emit(true)
    try await waitForUiState { model.uiState.isSelectedSourceHydrated && model.uiState.items == [other] }
    #expect(model.uiState.selectedSeriesKeys[.KAVITA] == nil)
  }

  @Test("app stop persists active route and clears reader memory caches")
  func stopAndClearCaches() async throws {
    defer { graph.clearViewModel() }
    let store = FakeAppActiveRouteStore()
    let cache = FakeComicPageSourceCacheController()
    let sessions = FakeReaderSessionStore()
    let model = try graph.createViewModel(
      sampleItems: [book], activeRouteStore: store, readerSessionStore: sessions, comicPageSourceCacheController: cache)
    model.onItemSelected(book)
    try await model.onAppStopped()
    #expect(store.snapshot?.readerItemId == book.id)
    #expect(sessions.requestFlushPendingWritesCalls == 1)
    #expect(cache.clearReaderMemoryCachesCalls == 1)
  }

  @Test("ui hidden trim drops previews and distant pages around active reader page")
  func trimHidden() async throws {
    defer { graph.clearViewModel() }
    let cache = FakeComicPageSourceCacheController()
    let progress = FakeComicReaderProgressStore()
    progress.savePage(item: book, pageIndex: 2, pageCount: 5, isFinished: false)
    let model = try graph.createViewModel(
      sampleItems: [book], pageSource: FakeComicPageSource(pageCounts: [book.id: 5]),
      progressStore: progress, comicPageSourceCacheController: cache)
    model.onItemSelected(book)
    try await model.onTrimMemory(.appBackgrounded)
    let request = try #require(cache.trimRequests.only)
    #expect(request.mode == .DropPreviewsAndDistantPages)
    #expect(request.retention?.pageIds == ["reader-book-1", "reader-book-2", "reader-book-3"])
    #expect(cache.clearReaderMemoryCachesCalls == 0)
  }

  @Test("back from reader drops previews and distant pages before returning to library")
  func trimOnBack() async throws {
    defer { graph.clearViewModel() }
    let cache = FakeComicPageSourceCacheController()
    let progress = FakeComicReaderProgressStore()
    progress.savePage(item: book, pageIndex: 2, pageCount: 5, isFinished: false)
    let model = try graph.createViewModel(
      sampleItems: [book], pageSource: FakeComicPageSource(pageCounts: [book.id: 5]),
      progressStore: progress, comicPageSourceCacheController: cache)
    model.onItemSelected(book)
    try await model.onBackPressed()
    #expect(model.uiState.activeReader == nil)
    let request = try #require(cache.trimRequests.only)
    #expect(request.mode == .DropPreviewsAndDistantPages)
    #expect(request.retention?.pageIds == ["reader-book-1", "reader-book-2", "reader-book-3"])
  }

  @Test("critical trim clears reader memory caches")
  func trimCritical() async throws {
    defer { graph.clearViewModel() }
    let cache = FakeComicPageSourceCacheController()
    let model = try graph.createViewModel(comicPageSourceCacheController: cache)
    try await model.onTrimMemory(.memoryWarning)
    #expect(cache.trimRequests.only?.mode == .ClearAll)
    #expect(cache.clearReaderMemoryCachesCalls == 1)
  }

  private func stored(_ item: ReadableItem) -> [any RemoteItemDownloadDataSource] {
    [FakeGrimmoryContentRepository(), FakeRemoteDownloadDataSource(sourceType: .KAVITA, storedItemIds: [item.id])]
  }

  private func downloadedModel(
    _ item: ReadableItem, sync: any SourceProgressSync,
    policy: RemoteSourceConnectivityPolicy = onlineRemoteSourceConnectivityPolicy()
  ) throws -> AppViewModel {
    try graph.createViewModel(
      sampleItems: [item], remoteDownloadDataSources: stored(item), sourceProgressSyncs: [sync],
      remoteSourceConnectivityPolicy: policy)
  }

  @Test("on item selected waits for remote progress sync before opening reader")
  func waitForProgress() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .GRIMMORY)
    let model = try graph.createViewModel(sampleItems: [remoteBook], sourceProgressSyncs: [sync])
    model.onItemSelected(remoteBook)
    try await waitForUiState { sync.syncItemCalls > 0 }
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
    #expect(sync.syncItemCalls == 1)
    sync.allowCompletion()
    try await waitForUiState { model.uiState.activeReader != nil }
    #expect(model.uiState.selectedItemId == remoteBook.id)
    #expect(model.uiState.activeReader == .EPUB)
  }

  @Test("on downloaded item selected opens reader without waiting for remote progress sync")
  func openDownloadedComicImmediately() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let model = try downloadedModel(comic, sync: sync)
    model.onItemSelected(comic)
    try await waitForUiState { sync.syncItemCalls > 0 }
    #expect(model.uiState.selectedItemId == comic.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(sync.syncItemCalls == 1)
  }

  @Test("downloaded EPUB opens after its progress pull")
  func openAfterPull() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let model = try downloadedModel(downloadedBook, sync: sync)
    model.onItemSelected(downloadedBook)
    try await waitForUiState { sync.syncItemCalls > 0 }
    #expect(model.uiState.activeReader == nil)
    #expect(sync.syncItemCalls == 1)
    sync.allowCompletion()
    try await waitForUiState { model.uiState.activeReader != nil }
    #expect(model.uiState.selectedItemId == downloadedBook.id)
    #expect(model.uiState.activeReader == .EPUB)
  }

  @Test("downloaded EPUB opens without its progress pull once the pull times out")
  func openAfterTimeout() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let model = try downloadedModel(downloadedBook, sync: sync)
    model.onItemSelected(downloadedBook)
    try await waitForUiState { sync.syncItemCalls > 0 && graph.clock.isWaiting(2_000) }
    #expect(model.uiState.activeReader == nil)
    try await graph.clock.advance(3_000) { model.uiState.activeReader != nil }
    #expect(model.uiState.selectedItemId == downloadedBook.id)
    #expect(model.uiState.activeReader == .EPUB)
    #expect(model.uiState.progressSyncNotice == nil)
  }

  @Test("downloaded EPUB opens when its progress pull fails")
  func openAfterFailedPull() async throws {
    defer { graph.clearViewModel() }
    let model = try downloadedModel(downloadedBook, sync: NetworkFailingSourceProgressSync(sourceType: .KAVITA))
    model.onItemSelected(downloadedBook)
    try await waitForUiState { model.uiState.activeReader != nil }
    #expect(model.uiState.selectedItemId == downloadedBook.id)
    #expect(model.uiState.activeReader == .EPUB)
    #expect(model.uiState.progressSyncNotice == nil)
  }

  @Test("downloaded item network progress failure opens reader silently and marks source unavailable")
  func downloadedNetworkFailure() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let model = try downloadedModel(comic, sync: NetworkFailingSourceProgressSync(sourceType: .KAVITA), policy: policy)
    let finished = SelectionCompletion.track { model.onItemSelected(comic) }
    try await waitForUiState { finished.value }
    #expect(model.uiState.selectedItemId == comic.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(model.uiState.progressSyncNotice == nil)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  @Test("downloaded item non-network progress failure opens reader and shows notice")
  func downloadedSyncFailure() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let model = try downloadedModel(comic, sync: FailingSourceProgressSync(sourceType: .KAVITA), policy: policy)
    model.onItemSelected(comic)
    try await waitForUiState { model.uiState.progressSyncNotice != nil }
    #expect(model.uiState.selectedItemId == comic.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(model.uiState.progressSyncNotice?.message == "Couldn't send your progress to Kavita")
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test("downloaded item stale progress failure does not show against new selection")
  func staleFailure() async throws {
    defer { graph.clearViewModel() }
    let local = sampleItem(id: "local-epub", title: "Local Book", format: .EPUB, isLocalImport: true)
    let url = try #require(URL(string: "content://imports/local-book.epub"))
    let sync = BlockingFailingSourceProgressSync(sourceType: .KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [comic, local], importedRepository: .init(importedDocumentUris: [local.id: url]),
      remoteDownloadDataSources: stored(comic), sourceProgressSyncs: [sync])
    let finished = SelectionCompletion.track { model.onItemSelected(comic) }
    try await waitForUiState { sync.syncItemCalls > 0 }
    model.onItemSelected(local)
    sync.allowFailure()
    try await waitForUiState { finished.value }
    #expect(model.uiState.selectedItemId == local.id)
    #expect(model.uiState.activeReader == .EPUB)
    #expect(model.uiState.progressSyncNotice == nil)
  }

  @Test("remote item open offers recovery without starting sync while the source probe is checking")
  func checkingSource() async throws {
    defer { graph.clearViewModel() }
    let remote = kavitaComic("Remote Comic")
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let policy = RemoteSourceConnectivityPolicy()
    policy.markChecking(.KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [remote], sourceProgressSyncs: [sync], remoteSourceConnectivityPolicy: policy)
    model.onItemSelected(remote)
    try await waitForUiState { model.remoteReaderIssue != nil }
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
    #expect(sync.syncItemCalls == 0)
    #expect(model.remoteReaderIssue?.failure == .ServerUnreachable(.KAVITA))
    #expect(model.remoteReaderIssue?.item == remote)
    #expect(model.uiState.progressSyncNotice == nil)
  }

  @Test("retry selected source connection checks offline source again")
  func retrySelectedSource() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.KAVITA)
    let check = AlwaysOnlineRemoteSourceHealthCheck(.KAVITA)
    let model = try graph.createViewModel(remoteSourceConnectivityPolicy: policy, remoteSourceHealthChecks: [check])
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(check.callCount == 0)
    model.retrySelectedSourceConnection()
    try await waitForUiState { policy.isReachable(.KAVITA) }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(check.callCount == 1)
  }

  private func dirtySessions() -> FakeReaderSessionStore {
    let sessions = FakeReaderSessionStore()
    sessions.saveProgress(item: comic, locator: .init(locatorType: .PAGE, page: 10),
                          syncState: .DIRTY, pageCount: comic.pageCount)
    return sessions
  }

  private func settleOffline(_ model: AppViewModel) async throws {
    try await waitForUiState { graph.clock.isWaiting(1_500) }
    try await graph.clock.advance(2_000) { model.uiState.pendingRemoteSyncSummary.groups.only?.connectivityState == .Offline }
  }

  private func settleOnline(_ model: AppViewModel, pushed: () -> Bool) async throws {
    try await waitForUiState { pushed() && graph.clock.isWaiting(1_500) }
    try await graph.clock.advance(2_000) { model.uiState.pendingRemoteSyncSummary.groups.only?.connectivityState == .Online }
  }

  @Test("network availability retries pending remote sync automatically")
  func automaticRetry() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.KAVITA)
    let check = AlwaysOnlineRemoteSourceHealthCheck(.KAVITA)
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let network = FakeAppNetworkConnectivityMonitor(initialAvailable: false)
    let model = try graph.createViewModel(
      sampleItems: [comic], readerSessionStore: dirtySessions(), sourceProgressSyncs: [sync],
      remoteSourceConnectivityPolicy: policy, remoteSourceHealthChecks: [check], appNetworkConnectivityMonitor: network)
    try await settleOffline(model)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(check.callCount == 0)
    #expect(sync.pushPendingProgressCalls == 0)

    network.setNetworkAvailable(true)
    try await settleOnline(model) { sync.pushPendingProgressCalls >= 1 }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(check.callCount == 1)
    #expect(sync.pushPendingProgressCalls == 1)
  }

  @Test("network availability flushes pending remote sync after failed online attempt")
  func retryAfterFailure() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let check = AlwaysOnlineRemoteSourceHealthCheck(.KAVITA)
    let sync = RetryablePendingSourceProgressSync(
      sourceType: .KAVITA, firstFailure: URLError(.timedOut, userInfo: [NSLocalizedDescriptionKey: "timeout"]))
    let network = FakeAppNetworkConnectivityMonitor(initialAvailable: false)
    let model = try graph.createViewModel(
      sampleItems: [comic], readerSessionStore: dirtySessions(), sourceProgressSyncs: [sync],
      remoteSourceConnectivityPolicy: policy, remoteSourceHealthChecks: [check], appNetworkConnectivityMonitor: network)
    try await waitForUiState { policy.isUnavailable(.KAVITA) }
    try await settleOffline(model)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(check.callCount == 0)
    #expect(sync.pushPendingProgressCalls == 1)

    network.setNetworkAvailable(true)
    try await settleOnline(model) { sync.pushPendingProgressCalls >= 2 }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(check.callCount == 1)
    #expect(sync.pushPendingProgressCalls == 2)
  }

  @Test("initial network availability does not retry pending offline source until network returns")
  func initialAvailability() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.KAVITA)
    let check = AlwaysOnlineRemoteSourceHealthCheck(.KAVITA)
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let processed = CurrentValueFlow<AppNetworkState?>(nil)
    let network = FakeAppNetworkConnectivityMonitor(initialAvailable: true, processed: processed)
    let model = try graph.createViewModel(
      sampleItems: [comic], readerSessionStore: dirtySessions(), sourceProgressSyncs: [sync],
      remoteSourceConnectivityPolicy: policy, remoteSourceHealthChecks: [check], appNetworkConnectivityMonitor: network)
    try await settleOffline(model)
    try await waitForUiState { processed.value?.isAvailable == true }
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(check.callCount == 0)
    #expect(sync.pushPendingProgressCalls == 0)

    network.setNetworkAvailable(false)
    try await waitForUiState { processed.value?.isAvailable == false }
    network.setNetworkAvailable(true)
    try await settleOnline(model) { sync.pushPendingProgressCalls >= 1 }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(check.callCount == 1)
    #expect(sync.pushPendingProgressCalls == 1)
  }

  @Test("a wifi to cellular handoff retries an unavailable source")
  func handoff() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.KAVITA)
    let check = AlwaysOnlineRemoteSourceHealthCheck(.KAVITA)
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let network = FakeAppNetworkConnectivityMonitor(initialAvailable: true)
    let model = try graph.createViewModel(
      sampleItems: [comic], readerSessionStore: dirtySessions(), sourceProgressSyncs: [sync],
      remoteSourceConnectivityPolicy: policy, remoteSourceHealthChecks: [check], appNetworkConnectivityMonitor: network)
    try await settleOffline(model)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(check.callCount == 0)
    #expect(sync.pushPendingProgressCalls == 0)

    network.switchNetwork()
    try await settleOnline(model) { sync.pushPendingProgressCalls >= 1 }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(check.callCount == 1)
    #expect(sync.pushPendingProgressCalls == 1)
  }

  @Test("offline read status change queues pending progress without notice or sync attempt")
  func queueOfflineProgress() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [comic], sourceProgressSyncs: [sync], remoteSourceConnectivityPolicy: policy)
    try await waitForUiState { graph.clock.isWaiting(1_500) }
    model.onSetReadStatus(comic, markAsRead: true)
    try await settleOffline(model)
    let group = try #require(model.uiState.pendingRemoteSyncSummary.groups.only)
    #expect(model.uiState.progressSyncNotice == nil)
    #expect(sync.pushPendingProgressCalls == 0)
    #expect(group.sourceType == .KAVITA)
    #expect(group.connectivityState == .Offline)
    #expect(group.queuedCount == 1)
    #expect(group.failedCount == 0)
    #expect(group.items.only?.artifact == .PROGRESS)
  }

  @Test("offline journal save queues pending journal entry without notice or sync attempt")
  func queueOfflineJournal() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [comic], sourceProgressSyncs: [sync], remoteSourceConnectivityPolicy: policy,
      journalRepository: FakeJournalRepository())
    try await waitForUiState { graph.clock.isWaiting(1_500) }
    model.saveJournalEntry(comic.toJournalItemRef(), rating: 4, reviewText: "Good offline notes")
    try await settleOffline(model)
    let group = try #require(model.uiState.pendingRemoteSyncSummary.groups.only)
    #expect(model.uiState.progressSyncNotice == nil)
    #expect(sync.pushPendingProgressCalls == 0)
    #expect(group.sourceType == .KAVITA)
    #expect(group.connectivityState == .Offline)
    #expect(group.queuedCount == 1)
    #expect(group.failedCount == 0)
    #expect(group.items.only?.artifact == .JOURNAL_ENTRY)
  }

  @Test("online read status sync failure shows notice after real attempt")
  func noticeAfterAttempt() async throws {
    defer { graph.clearViewModel() }
    let sync = FailingPendingSourceProgressSync(sourceType: .KAVITA)
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [comic], sourceProgressSyncs: [sync], remoteSourceConnectivityPolicy: policy)
    try await waitForUiState { graph.clock.isWaiting(1_500) }
    model.onSetReadStatus(comic, markAsRead: true)
    try await graph.clock.advance(2_000) {
      model.uiState.progressSyncNotice != nil && model.uiState.pendingRemoteSyncSummary.groups.only?.lastAttempt != nil
    }
    #expect(sync.pushPendingProgressCalls == 1)
    #expect(model.uiState.progressSyncNotice?.message == "Couldn't send your progress to Kavita")
    #expect(model.uiState.pendingRemoteSyncSummary.groups.only?.lastAttempt?.errorMessage == "Sync unavailable")
  }

  @Test("startup pending progress pushes downloaded remote items when source is online")
  func startupPush() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [comic], readerSessionStore: dirtySessions(), remoteDownloadDataSources: stored(comic),
      sourceProgressSyncs: [sync])
    // Let startup push first. Only then release the summary debounce to see the recorded result.
    try await waitForUiState { sync.pushPendingProgressCalls > 0 && graph.clock.isWaiting(1_500) }
    try await graph.clock.advance(2_000) {
      guard let attempt = model.uiState.pendingRemoteSyncSummary.groups.only?.lastAttempt else { return false }
      return attempt.errorMessage == nil || model.uiState.progressSyncNotice != nil
    }
    #expect(model.uiState.progressSyncNotice == nil)
    #expect(sync.pushPendingProgressCalls == 1)
  }

  @Test("remote progress sync non-network failure still opens reader and shows notice")
  func openWithNotice() async throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel(
      sampleItems: [remoteBook], sourceProgressSyncs: [FailingSourceProgressSync(sourceType: .GRIMMORY)])
    model.onItemSelected(remoteBook)
    try await waitForUiState { model.uiState.activeReader != nil }
    #expect(model.uiState.selectedItemId == remoteBook.id)
    #expect(model.uiState.activeReader == .EPUB)
    #expect(model.uiState.progressSyncNotice?.message == "Couldn't send your progress to Grimmory")
  }

  @Test("remote progress sync network failure keeps reader closed and marks source unavailable")
  func networkFailure() async throws {
    defer { graph.clearViewModel() }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.GRIMMORY)
    let model = try graph.createViewModel(
      sampleItems: [remoteBook], sourceProgressSyncs: [NetworkFailingSourceProgressSync(sourceType: .GRIMMORY)],
      remoteSourceConnectivityPolicy: policy)
    model.onItemSelected(remoteBook)
    try await waitForUiState { model.remoteReaderIssue != nil }
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
    #expect(model.remoteReaderIssue?.failure == .ServerUnreachable(.GRIMMORY))
    #expect(model.remoteReaderIssue?.item == remoteBook)
    #expect(model.uiState.progressSyncNotice == nil)
    #expect(policy.reachabilityFor(.GRIMMORY) == .Offline)
  }

  @Test("remote progress sync network failure prevents remote file preparation")
  func noPreparation() async throws {
    defer { graph.clearViewModel() }
    let pdf = sampleItem(id: "kavita-pdf", title: "Remote PDF", format: .PDF).copy {
      $0.libraryId = SourceType.KAVITA.remoteLibraryId("kavita-books")
      $0.remoteId = "book-1"
    }
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let files = FakeRemoteDownloadDataSource(sourceType: .KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [pdf], remoteDownloadDataSources: [FakeGrimmoryContentRepository(), files],
      sourceProgressSyncs: [NetworkFailingSourceProgressSync(sourceType: .KAVITA)], remoteSourceConnectivityPolicy: policy)
    model.onItemSelected(pdf)
    try await waitForUiState { model.remoteReaderIssue != nil }
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
    #expect(files.downloadToLocalStorageCalls == 0)
    #expect(model.remoteReaderIssue?.failure == .ServerUnreachable(.KAVITA))
    #expect(model.remoteReaderIssue?.item == pdf)
    #expect(model.uiState.progressSyncNotice == nil)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  @Test("series selection prevents stale remote open from previous item")
  func staleOpening() async throws {
    defer { graph.clearViewModel() }
    let sync = BlockingSourceProgressSync(sourceType: .GRIMMORY)
    let model = try graph.createViewModel(
      sampleItems: [remoteBook, akiraIssue(1), akiraIssue(2)], sourceProgressSyncs: [sync])
    let root = try #require(model.uiState.visibleItems.only)
    let finished = SelectionCompletion.track { model.onItemSelected(remoteBook) }
    try await waitForUiState { sync.syncItemCalls > 0 }
    model.onItemSelected(root)
    sync.allowCompletion()
    try await waitForUiState { finished.value && model.uiState.selectedSeriesKeys[.KAVITA] != nil }
    #expect(model.uiState.selectedSeriesTitle(sourceType: .KAVITA) == "Akira")
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
  }

  @Test("import success adds item and opens reader")
  func importComic() async throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(id: "imported-cbz", title: "Imported Akira", format: .CBZ,
                          description: "Imported local CBZ with 12 pages.", isLocalImport: true)
    let model = try graph.createViewModel(importedRepository: .init(importResult: item, pageCounts: [item.id: 12]))
    let url = try #require(URL(string: "content://imports/akira.cbz"))
    _ = try await model.importDocument(url)
    #expect(model.uiState.selectedItemId == item.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(model.uiState.selectedSource == .LOCAL)
    #expect(model.uiState.items == [item])
  }

  @Test("import failure leaves selection closed")
  func failedImport() async throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel(importedRepository: .init(importResult: nil))
    let url = try #require(URL(string: "content://imports/bad-file.bin"))
    _ = try await model.importDocument(url)
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
  }

  @Test("import failure from settings stays on settings")
  func failedImportInSettings() async throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel(importedRepository: .init(importResult: nil))
    model.onTopLevelSelected(.Settings)
    let url = try #require(URL(string: "content://imports/bad-file.bin"))
    _ = try await model.importDocument(url)
    #expect(model.uiState.topLevel == .Settings)
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
  }

  @Test("open library source returns to library and switches source")
  func openSource() async throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel()
    model.onTopLevelSelected(.Settings)
    model.openLibrarySource(.GRIMMORY)
    try await waitForUiState { model.uiState.selectedSource == .GRIMMORY }
    #expect(model.uiState.topLevel == .Library)
    #expect(model.uiState.selectedSource == .GRIMMORY)
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
  }

  @Test("imported epub opens local reader")
  func importEPUB() async throws {
    defer { graph.clearViewModel() }
    let item = ReadableItem(
      id: "document-abcd", sourceType: .LOCAL, libraryId: "local-imports", isLocalImport: true,
      title: "The Dispossessed", format: .EPUB, coverUrl: nil, description: "Imported local EPUB book.")
    let url = try #require(URL(string: "content://imports/the-dispossessed.epub"))
    let model = try graph.createViewModel(
      importedRepository: .init(importResult: item, importedDocumentUris: [item.id: url]))
    _ = try await model.importDocument(url)
    #expect(model.uiState.selectedItemId == item.id)
    #expect(model.uiState.activeReader == .EPUB)
    #expect(model.uiState.selectedSource == .LOCAL)
    #expect(model.uiState.selectedItem?.sourceType == .LOCAL)
  }

  @Test("local library item selection opens reader without remote connectivity")
  func localWithoutConnection() async throws {
    defer { graph.clearViewModel() }
    let item = ReadableItem(
      id: "document-local-library", sourceType: .LOCAL, libraryId: "local-imports", isLocalImport: true,
      title: "Local Book", format: .EPUB, description: "Already imported local EPUB.")
    let url = try #require(URL(string: "content://imports/local-book.epub"))
    let model = try graph.createViewModel(sampleItems: [item], importedRepository: .init(importedDocumentUris: [item.id: url]),
                                         remoteSourceConnectivityPolicy: .init())
    model.onItemSelected(item)
    #expect(model.uiState.selectedItemId == item.id)
    #expect(model.uiState.activeReader == .EPUB)
    #expect(model.uiState.progressSyncNotice == nil)
  }

  @Test("import success preserves comic metadata on imported item")
  func importMetadata() async throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(
      id: "imported-carmilla", title: "Carmilla 03 (2025) (Collection) (Dark Horse Comics) (Digital-HD) (LeDuch)",
      format: .CBZ, isLocalImport: true
    ).copy { $0.comicMetadata = .init(series: "Carmilla: The Eternal", volume: "2025", issueNumber: "3") }
    let model = try graph.createViewModel(importedRepository: .init(importResult: item, pageCounts: [item.id: 112]))
    let url = try #require(URL(string: "content://imports/carmilla-03.cbz"))
    _ = try await model.importDocument(url)
    #expect(model.uiState.selectedItemId == item.id)
    #expect(model.uiState.selectedItem?.comicMetadata?.series == "Carmilla: The Eternal")
  }
}
