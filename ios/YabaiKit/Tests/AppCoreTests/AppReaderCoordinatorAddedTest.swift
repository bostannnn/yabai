import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureReaderCore
import Foundation
import Testing

private struct ReaderPull: SourceProgressSync {
  let sourceType: SourceType
  var hasSession = true
  func completesSyncImmediately(item: ReadableItem) -> Bool { !hasSession }
  let action: @Sendable () async throws -> Void
  func syncItem(item: ReadableItem) async throws { try await action() }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] { [] }
}

@MainActor private final class ReaderActions {
  let h: PendingHarness
  let coordinator: AppReaderCoordinator
  var state = AppUiState()
  var effects: [String] = []
  var reports: [[SourceProgressSyncFailure]] = []
  var update: AppUiStateUpdater {
    { [self] change in
      effects.append("state")
      state = change(state)
    }
  }
  var refresh: ReaderProgressRefresh { { [self] in effects.append("refresh") } }
  var report: PendingSyncFailureReporter {
    { [self] failures in
      effects.append("report")
      reports.append(failures)
    }
  }
  init(
    _ item: ReadableItem, items: [ReadableItem]? = nil,
    connection: SourceConnectivityState = .Online, downloads: [any RemoteItemDownloadDataSource] = [],
    pull: ReaderPull? = nil, finished: Bool = false, lookup: (any ReadableItemLookup)? = nil
  ) {
    let books = items ?? [item]
    h = PendingHarness(item, items: books, connection: connection, finished: finished)
    let assembler = AppLibraryStateAssembler(
      localDocumentRepository: LibraryTestDocuments(),
      remoteDownloadDataSources: downloads)
    coordinator = .init(
      libraryProgressRefreshCoordinator: .init(libraryStateAssembler: assembler, readerSessionStore: h.store),
      syncItemProgressUseCase: .init(sourceProgressSyncRegistry: .init(syncs: pull.map { [$0] } ?? [])),
      pendingProgressFlushCoordinator: h.coordinator,
      nextItemResolver: .init(libraryStateAssembler: assembler, readerSessionStore: h.store),
      readableItemLookup: lookup ?? LibraryMemberLookup(members: books.filter { $0.sourceType != .LOCAL }),
      readableAccessResolver: .init(
        remoteItemLocalAvailability: .init(remoteDownloadDataSources: downloads),
        remoteSourceConnectivityPolicy: h.connectivity),
      remoteSourceConnectivityPolicy: h.connectivity,
      remoteReaderContentPreparer: .init(
        remoteDownloadDataSources: downloads,
        remoteSourceConnectivityPolicy: h.connectivity),
      readerWorkCoordinator: h.reader, sleep: h.clock.sleep)
    state.items = books
  }
  @discardableResult func select(_ item: ReadableItem) -> Task<Void, Error>? {
    coordinator.onItemSelected(
      item: item, updateState: update, scope: h.scope,
      refreshProgress: refresh, onSyncFailures: report)
  }
}

private final class IndexedDownloads: IndexedReaderStorage {
  let sourceType = SourceType.GRIMMORY
  let checks = CurrentValueFlow<[Bool]>([])
  func storedDocumentUri(item: ReadableItem) -> URL? {
    checks.update { $0.append(Thread.isMainThread) }
    return URL(fileURLWithPath: "/downloads/book.epub")
  }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { nil }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}

@MainActor struct AppReaderCoordinatorAddedTest {
  @Test func firstIndexedOpenChecksStorageOffMain() async throws {
    let data = IndexedDownloads()
    let r = ReaderActions(grimmoryBook, connection: .Offline, downloads: [data])
    defer { r.h.scope.cancel() }
    try await r.select(grimmoryBook)?.value
    #expect(data.checks.value == [false])
    #expect(r.state.selectedItem == grimmoryBook)
  }

  @Test func lateImportDuringRemoteOpenKeepsTappedBook() async throws {
    let started = ReaderTestGate(), resume = ReaderTestGate()
    let pull = ReaderPull(sourceType: .KAVITA) {
      started.open()
      try await resume.wait()
    }
    let h = try AppOwnerHarness(readerSyncs: [pull])
    defer { h.stop() }
    let app = h.owner
    let tapped = akiraIssue(1)
    let importing = app.importFromSetup(URL(fileURLWithPath: "/imports/akira.cbz")) { opened in
      #expect(!opened)
    }
    app.onItemSelected(tapped)
    try await importing.value
    try await libraryWait { started.opened.value }
    #expect(h.documents.getImportedItems() == [ownerCBZ])
    try #require(app.uiState.selectedItemId == nil)
    resume.open()
    try await libraryWait { app.uiState.selectedItemId == tapped.id }
    #expect(app.uiState.activeReader == tapped.format)
    #expect(app.uiState.items.contains(ownerCBZ))
  }

  @Test func backBeforeReadNextResolvesLeavesReaderClosed() async throws {
    let first = akiraIssue(1), next = akiraIssue(2)
    let r = ReaderActions(first, items: [first, next])
    defer { r.h.scope.cancel() }
    r.select(first)
    r.state.readerListContext = .init(listId: "list", title: "Reading", itemIds: [first.id, next.id])
    let job = r.coordinator.onReaderNextRequested(
      stateProvider: { r.state }, updateState: r.update, scope: r.h.scope,
      refreshProgress: r.refresh, onSyncFailures: r.report)
    r.coordinator.onBackPressed(
      stateProvider: { r.state }, updateState: r.update, scope: r.h.scope,
      catalogItemsProvider: { r.state.items }, refreshProgress: r.refresh, onSyncFailures: r.report)
    try await #require(job).value
    #expect(r.state.selectedItemId == nil)
    #expect(r.state.activeReader == nil)
  }

  @Test(arguments: [false, true])
  func backDiscardsOldFinishedScreen(reopen: Bool) async throws {
    let first = akiraIssue(1)
    let r = ReaderActions(first, items: [first, akiraIssue(2)])
    defer { r.h.scope.cancel() }
    r.select(first)
    let job = r.coordinator.onReaderCompletionRequested(
      stateProvider: { r.state }, updateState: r.update, scope: r.h.scope, refreshProgress: r.refresh)
    r.coordinator.onBackPressed(
      stateProvider: { r.state }, updateState: r.update, scope: r.h.scope,
      catalogItemsProvider: { r.state.items }, refreshProgress: r.refresh, onSyncFailures: r.report)
    if reopen { r.select(first) }
    try await #require(job).value
    #expect(r.state.readerCompletionState == nil)
  }

  @Test(arguments: [false, true])
  func finishedNextCannotReplaceCurrentBook(selectAnother: Bool) async throws {
    let first = akiraIssue(1), next = akiraIssue(2), other = akiraIssue(3)
    let r = ReaderActions(first, items: [first, next, other])
    defer { r.h.scope.cancel() }
    r.select(first)
    r.state.readerCompletionState = .init(itemId: first.id, nextItemId: next.id)
    let job = r.coordinator.startReaderCompletionNextItem(
      stateProvider: { r.state }, updateState: r.update, scope: r.h.scope,
      refreshProgress: r.refresh, onSyncFailures: r.report)
    if selectAnother { r.select(other) }
    else { r.coordinator.dismissReaderCompletion(updateState: r.update) }
    try await #require(job).value
    #expect(r.state.selectedItemId == (selectAnother ? other.id : first.id))
    #expect(r.state.readerCompletionState == nil)
  }

  @Test func standaloneBackClearsCompletionInTheSameTurn() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let catalog = DatabaseRemoteCatalogRepository(remoteCatalogDao: RemoteCatalogDao(database: db))
    let local = ReadableItem(
      id: "comic-5", sourceType: .LOCAL, libraryId: "local-imports", isLocalImport: true,
      title: "Eclipse", format: .CBZ)
    for book in [local, grimmoryBook] {
      let r = ReaderActions(book, lookup: catalog)
      defer { r.h.scope.cancel() }
      r.select(book)
      #expect(r.state.activeReader == book.format)
      let completion = r.coordinator.onReaderCompletionRequested(
        stateProvider: { r.state }, updateState: r.update, scope: r.h.scope, refreshProgress: r.refresh)
      #expect(r.state.readerCompletionState == .init(itemId: book.id, nextItemId: nil))
      let back = r.coordinator.onBackPressed(
        stateProvider: { r.state }, updateState: r.update, scope: r.h.scope,
        catalogItemsProvider: { [book] }, refreshProgress: r.refresh, onSyncFailures: r.report)
      #expect(r.state.readerCompletionState == nil)
      try await completion?.value
      try await back?.value
      #expect(r.state.activeReader == nil && r.state.readerCompletionState == nil)
    }
  }

  @Test func immediatePullWithoutSessionOpensBeforeListsSelection() async throws {
    let pull = ReaderPull(sourceType: .GRIMMORY, hasSession: false) {}
    let r = ReaderActions(grimmoryBook, connection: .Unknown, pull: pull)
    defer { r.h.scope.cancel() }
    let job = r.select(grimmoryBook)
    #expect(r.h.connectivity.reachabilityFor(.GRIMMORY) == .Online)
    #expect(r.effects == ["refresh", "report", "refresh", "state"])
    #expect(r.reports == [[]] && r.state.activeReader == .EPUB)
    r.coordinator.onTopLevelSelected(destination: .Lists, updateState: r.update)
    try await job?.value
    #expect(r.state.topLevel == .Lists && r.state.activeReader == .EPUB)
    #expect(r.state.selectedItem == grimmoryBook)
  }

  @Test func pendingPullStillChecksListsSelectionBeforeOpeningStream() async throws {
    let gate = ReaderTestGate()
    let r = ReaderActions(
      grimmoryBook, connection: .Unknown,
      pull: ReaderPull(sourceType: .GRIMMORY) { try await gate.wait() })
    defer { r.h.scope.cancel() }
    let job = try #require(r.select(grimmoryBook))
    r.coordinator.onTopLevelSelected(destination: .Lists, updateState: r.update)
    gate.open()
    try await job.value
    #expect(r.h.connectivity.reachabilityFor(.GRIMMORY) == .Online)
    #expect(r.effects == ["refresh", "state"] && r.reports.isEmpty)
    #expect(r.state.topLevel == .Lists && r.state.activeReader == nil)
  }

  @Test func addedUnavailableRemoteIsBlockedBeforeReturn() throws {
    let r = ReaderActions(grimmoryBook, connection: .Offline)
    #expect(r.select(grimmoryBook) == nil)
    #expect(r.effects == ["refresh"] && r.reports.isEmpty)
    #expect(r.coordinator.remoteReaderIssue?.failure == .ServerUnreachable(.GRIMMORY))
    #expect(r.coordinator.remoteReaderIssue?.item == grimmoryBook)
    #expect(r.state.activeReader == nil && !r.h.reader.isReaderOpeningOrActive)
  }

  @Test func addedPreparesRemoteFileAfterPullThenRefreshesAndOpens() async throws {
    let book = readerRemoteItem(.KAVITA, .PDF)
    let data = ReaderPreparationDownloads(
      result: .init(
        uri: URL(fileURLWithPath: "/tmp/read.pdf"),
        downloadedFromNetwork: true))
    let r = ReaderActions(
      book, connection: .Unknown, downloads: [data],
      pull: ReaderPull(sourceType: .KAVITA) { #expect(data.calls.value == 0) })
    let job = try #require(r.select(book))
    #expect(r.effects == ["refresh"])
    try await job.value
    #expect(r.effects == ["refresh", "report", "refresh", "refresh", "state"])
    #expect(r.reports == [[]] && data.calls.value == 1)
    #expect(r.state.selectedItem == book && r.state.activeReader == .PDF)
    #expect(r.h.reader.isReaderOpeningOrActive)
  }

  @Test func preparationRejectionKeepsTheFailedBookUntilNavigation() async throws {
    struct Rejected: RemoteAuthorizationFailure {}
    let book = readerRemoteItem(.KAVITA, .EPUB)
    let r = ReaderActions(book, downloads: [ReaderPreparationDownloads(error: Rejected())])
    let job = try #require(r.select(book))
    try await job.value
    #expect(r.reports.isEmpty)
    #expect(r.coordinator.remoteReaderIssue?.failure == .ServerNotConnected(.KAVITA))
    #expect(r.coordinator.remoteReaderIssue?.item == book)
    #expect(r.state.activeReader == nil)
    r.coordinator.onTopLevelSelected(destination: .Settings, updateState: r.update)
    #expect(r.coordinator.remoteReaderIssue == nil)
  }

  @Test func timeoutDuringRemoteOpenDoesNotClaimProgressUploadFailed() async throws {
    let book = readerRemoteItem(.KAVITA, .EPUB)
    let r = ReaderActions(
      book, pull: ReaderPull(sourceType: .KAVITA) { throw URLError(.timedOut) })
    let job = try #require(r.select(book))
    try await job.value
    #expect(r.reports.isEmpty)
    #expect(r.coordinator.remoteReaderIssue?.failure == .ServerUnreachable(.KAVITA))
    #expect(r.state.activeReader == nil)
  }

  @Test func addedUnsupportedPreparationReportsBeforeReturn() throws {
    let book = readerRemoteItem(.KAVITA, .PDF)
    let r = ReaderActions(book)
    #expect(r.select(book) == nil)
    let failure = try persistenceSingle(persistenceSingle(r.reports))
    #expect(failure.throwable.localizedDescription == "Offline download is not supported for Remote Item.")
    #expect(r.effects == ["refresh", "report"])
  }

  @Test func addedCancelledURLPreparationReportsNothing() async throws {
    let book = readerRemoteItem(.KAVITA, .PDF)
    let r = ReaderActions(
      book, connection: .Unknown,
      downloads: [ReaderPreparationDownloads(error: URLError(.cancelled))])
    let job = try #require(r.select(book))
    await #expect(throws: CancellationError.self) { try await job.value }
    #expect(r.effects == ["refresh"] && r.reports.isEmpty)
    #expect(r.state.activeReader == nil && r.h.connectivity.reachabilityFor(.KAVITA) == .Unknown)
  }

  @Test func addedCancelledSyncResultDoesNotReportOrOpen() async throws {
    let r = ReaderActions(
      grimmoryBook, connection: .Unknown,
      pull: ReaderPull(sourceType: .GRIMMORY) { throw URLError(.cancelled) })
    let job = try #require(r.select(grimmoryBook))
    await #expect(throws: CancellationError.self) { try await job.value }
    #expect(r.effects == ["refresh"] && r.reports.isEmpty)
    #expect(r.state.activeReader == nil && r.h.connectivity.reachabilityFor(.GRIMMORY) == .Unknown)
  }

  @Test func addedDownloadedEPUBWaitsForTwoSecondTimeoutAndCancelsPull() async throws {
    let started = ReaderTestGate()
    let stopped = ReaderTestGate()
    let pending = ReaderTestGate()
    let r = ReaderActions(
      grimmoryBook,
      downloads: [LibraryTestDownloads([grimmoryBook.id], source: .GRIMMORY)],
      pull: ReaderPull(sourceType: .GRIMMORY) {
        started.open()
        defer { stopped.open() }
        try await pending.wait()
      })
    defer { r.h.scope.cancel() }
    let job = try #require(r.select(grimmoryBook))
    try await pendingUntil { started.opened.value && r.h.clock.registrations.value == 1 }
    r.h.clock.elapsed.set(1_999)
    #expect(r.state.activeReader == nil)
    r.h.clock.elapsed.set(2_000)
    try await pendingUntil { stopped.opened.value }
    try await job.value
    #expect(r.state.activeReader == .EPUB && r.effects == ["refresh", "state"])
  }

  @Test(arguments: [FormatType.PDF, .EPUB])
  func downloadedBookOpensBeforeCancelledPullFinishesCleanup(_ format: FormatType) async throws {
    let book = readerRemoteItem(.GRIMMORY, format)
    let started = ReaderTestGate()
    let cleanup = ReaderTestGate()
    let cancelled = ReaderTestGate()
    // A provider can defer returning from cancellation until its transport has closed.
    let transport = Task { try await cleanup.wait() }
    defer { cleanup.open(); transport.cancel() }
    let r = ReaderActions(
      book, downloads: [LibraryTestDownloads([book.id], source: .GRIMMORY)],
      pull: ReaderPull(sourceType: .GRIMMORY) {
        started.open()
        try await withTaskCancellationHandler {
          try await transport.value
        } onCancel: { cancelled.open() }
      })
    defer { r.h.scope.cancel() }
    let job = try #require(r.select(book))
    try await pendingUntil { started.opened.value && r.h.clock.registrations.value == 1 }
    r.h.clock.elapsed.set(2_000)
    try await pendingUntil { cancelled.opened.value }
    #expect(r.state.activeReader == format)
    #expect(r.effects == ["refresh", "state"])
    cleanup.open()
    try await job.value
    #expect(r.effects == ["refresh", "state"] && r.reports.isEmpty)
  }

  @Test func addedDownloadedComicOpensImmediatelyAndNewSelectionSupersedesPull() async throws {
    let item = akiraIssue(1)
    let gate = ReaderTestGate()
    let r = ReaderActions(
      item, downloads: [LibraryTestDownloads([item.id])],
      pull: ReaderPull(sourceType: .KAVITA) { try await gate.wait() })
    let job = try #require(r.select(item))
    #expect(r.state.activeReader == .CBZ)
    r.coordinator.onLibrarySourceSelected(sourceType: .GRIMMORY, updateState: r.update)
    gate.open()
    try await job.value
    #expect(r.effects == ["refresh", "state", "state"])
    #expect(r.state.selectedSource == .GRIMMORY && r.state.activeReader == nil)
  }

  @Test func addedCloseFlushesEvenHeldFinishedIssueBeforeRefresh() async throws {
    let item = akiraIssue(1)
    let r = ReaderActions(item, finished: true)
    let lease = r.h.reader.beginReaderSession(itemId: item.id)
    defer { lease.close() }
    r.select(item)
    r.effects = []
    let job = r.coordinator.onBackPressed(
      stateProvider: { r.state }, updateState: r.update,
      scope: r.h.scope,
      catalogItemsProvider: {
        #expect(r.state.activeReader == nil)
        r.effects.append("catalog")
        return [item]
      }, refreshProgress: r.refresh, onSyncFailures: r.report)
    #expect(r.effects == ["state", "catalog", "refresh"])
    #expect(r.state.selectedItem == nil && r.state.selectedReaderOpenMode == .Default)
    try await #require(job).value
    #expect(r.h.sync.invocations == [[item.id]])
  }

  @Test func addedCompletionPicksNextInListThenUsesLocalFallbackFromBeginning() async throws {
    let first = akiraIssue(1)
    let second = akiraIssue(2)
    let third = akiraIssue(3)
    let local = ReadableItem(
      id: "comic-5", sourceType: .LOCAL, libraryId: "local-imports",
      isLocalImport: true, title: "Eclipse", format: .CBZ)
    let r = ReaderActions(first, items: [first, second, third, local])
    r.state.readerListContext = .init(
      listId: "list:a", title: "Eclipse", itemIds: [first.id, third.id, local.id, second.id])
    r.select(first)
    func complete() async throws {
      let job = r.coordinator.onReaderCompletionRequested(
        stateProvider: { r.state }, updateState: r.update,
        scope: r.h.scope, refreshProgress: r.refresh)
      try await #require(job).value
    }
    func start() async throws {
      let job = r.coordinator.startReaderCompletionNextItem(
        stateProvider: { r.state }, updateState: r.update,
        scope: r.h.scope, refreshProgress: r.refresh, onSyncFailures: r.report)
      try await #require(job).value
    }
    try await complete()
    #expect(r.state.readerCompletionState == .init(itemId: first.id, nextItemId: third.id))
    try await start()
    #expect(r.state.selectedItem == third && r.state.readerCompletionState == nil)
    try await complete()
    #expect(r.state.readerCompletionState?.nextItemId == local.id)
    try await start()
    #expect(r.state.selectedItem == local && r.state.selectedReaderOpenMode == .StartFromBeginning)
  }

  @Test func addedScrollPositionsEvictLeastRecentlyReadContextAt64() {
    let reader = ReaderActions(grimmoryBook).coordinator
    for i in 1...64 {
      reader.onLibraryScrollPositionChanged(contextKey: "series-\(i)", position: .init(index: i))
    }
    #expect(reader.libraryScrollPositionFor(contextKey: "series-1").index == 1)
    reader.onLibraryScrollPositionChanged(contextKey: "series-65", position: .init(index: 65))
    #expect(reader.libraryScrollPositionFor(contextKey: "series-2") == .init())
    #expect(reader.libraryScrollPositionFor(contextKey: "series-1").index == 1)
    reader.clearLibraryScrollPosition(contextKey: "series-1")
    #expect(reader.libraryScrollPositionFor(contextKey: "series-1") == .init())
  }

  @Test func addedRetryablePullBlocksStreamingButDoesNotBlockDownloadedReading() async throws {
    let pull = ReaderPull(sourceType: .GRIMMORY) { throw URLError(.cannotConnectToHost) }
    let stream = ReaderActions(grimmoryBook, pull: pull)
    let streamJob = try #require(stream.select(grimmoryBook))
    try await streamJob.value
    #expect(stream.effects == ["refresh", "refresh"])
    #expect(stream.state.activeReader == nil && stream.h.connectivity.isUnavailable(.GRIMMORY))
    #expect(stream.reports.isEmpty)
    #expect(stream.coordinator.remoteReaderIssue?.failure == .ServerUnreachable(.GRIMMORY))

    let stored = ReaderActions(
      grimmoryBook,
      downloads: [LibraryTestDownloads([grimmoryBook.id], source: .GRIMMORY)], pull: pull)
    let storedJob = try #require(stored.select(grimmoryBook))
    try await storedJob.value
    #expect(stored.effects == ["refresh", "state"])
    #expect(stored.state.activeReader == .EPUB && stored.h.connectivity.isUnavailable(.GRIMMORY))
    #expect(stored.reports.isEmpty)
  }

  @Test func addedNewDestinationPreventsPendingEPUBFromOpening() async throws {
    let gate = ReaderTestGate()
    let r = ReaderActions(
      grimmoryBook,
      downloads: [LibraryTestDownloads([grimmoryBook.id], source: .GRIMMORY)],
      pull: ReaderPull(sourceType: .GRIMMORY) { try await gate.wait() })
    let job = try #require(r.select(grimmoryBook))
    r.coordinator.onTopLevelSelected(destination: .Lists, updateState: r.update)
    gate.open()
    try await job.value
    #expect(r.state.topLevel == .Lists && r.state.activeReader == nil)
    #expect(r.effects == ["refresh", "state"])
  }

  @Test func addedSeriesSelectionAndBackAreImmediateAndDoNotFlush() throws {
    let issues = [akiraIssue(1), akiraIssue(2)]
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: issues).rootItems
    let series = try #require(roots.first { $0.isSeriesContainer() })
    let r = ReaderActions(akiraIssue(1), items: issues)
    r.select(series)
    #expect(r.state.selectedSeriesKeys[.KAVITA] == series.remoteId)
    #expect(r.effects == ["state", "refresh"])
    let job = r.coordinator.onBackPressed(
      stateProvider: { r.state }, updateState: r.update,
      scope: r.h.scope,
      catalogItemsProvider: {
        Issue.record("Unexpected flush")
        return issues
      },
      refreshProgress: r.refresh, onSyncFailures: r.report)
    #expect(job == nil && r.state.selectedSeriesKeys.isEmpty)
    #expect(r.effects == ["state", "refresh", "state", "refresh"])
  }
}
