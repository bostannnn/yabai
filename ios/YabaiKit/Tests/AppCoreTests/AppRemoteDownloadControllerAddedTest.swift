@testable import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import DataRepository
import FeatureDownloads
import FeatureLibraryCovers
import GRDB
import Testing
import YabaiUI

private final class ReaderScheduler: DownloadWorkScheduler {
  let scheduled = CurrentValueFlow<[String]>([])
  let cancelled = CurrentValueFlow<[String]>([])
  func scheduleEntry(entryId: String) { scheduled.update { $0.append(entryId) } }
  func cancelEntry(entryId: String) { cancelled.update { $0.append(entryId) } }
}

private final class DownloadHealth: RemoteSourceHealthCheck {
  let sourceType = SourceType.KAVITA
  let calls = CurrentValueFlow(0)
  let configured = CurrentValueFlow(true)
  func consumeStartupProbeBudget() -> Bool { false }
  func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult> {
    calls.update { $0 += 1 }
    return .immediate(configured.value ? .online : .notConfigured)
  }
}

@MainActor private final class DownloadActions {
  let issues = [akiraIssue(1), akiraIssue(2), akiraIssue(3)]
  let scope = TaskScope()
  let health = DownloadHealth()
  let policy = RemoteSourceConnectivityPolicy()
  let scheduler = ReaderScheduler()
  let comics = LibraryTestDownloads()
  let books = LibraryTestDownloads([grimmoryBook.id], source: .GRIMMORY)
  let db: DatabaseQueue
  let store: DatabaseDownloadQueueStore
  let controller: AppRemoteDownloadController
  var state = AppUiState()
  var updates = 0
  var results: [DownloadQueueActionResult] = []
  var statesAtResult: [SourceConnectivityState] = []
  var toast: AppToastMessage?
  var provider: AppUiStateProvider { { [self] in state } }
  var update: AppUiStateUpdater {
    { [self] change in
      state = change(state)
      updates += 1
    }
  }
  var ready: @Sendable (SourceType) -> Bool { { [policy] in policy.canScheduleDownload($0) } }
  var report: @MainActor @Sendable (DownloadQueueActionResult) -> Void {
    { [self] result in
      results.append(result)
      statesAtResult.append(policy.reachabilityFor(.KAVITA))
    }
  }
  init() throws {
    let docs = LibraryTestDocuments()
    let sources: [any RemoteItemDownloadDataSource] = [comics, books]
    let assembler = AppLibraryStateAssembler(
      localDocumentRepository: docs, remoteDownloadDataSources: sources)
    let library = AppLibraryActionsCoordinator(
      importDocumentUseCase: .init(localDocumentRepository: docs),
      deleteImportedItemUseCase: .init(
        importedItemDeletionService:
          DefaultImportedItemDeletionService(
            localDocumentDataSource: docs, readerSessionStore: PendingStore())),
      deleteRemoteLocalFileUseCase: .init(
        remoteDownloadDataSources: sources, libraryStateAssembler: assembler),
      remoteCoverController: .init(
        coverDataSources: [:], coverAccess: [:],
        visibleLibraryCoverRegistry: .init(), applicationScope: scope))
    db = try UnifiedReaderDatabaseFactory.inMemory()
    store = .init(downloadQueueDao: DownloadQueueDao(database: db))
    controller = .init(
      libraryActionsCoordinator: library,
      remoteDownloadQueueController: .init(
        store: store, scheduler: scheduler, remoteDownloadDataSources: sources),
      readableItemLookup: LibraryMemberLookup(members: issues), remoteSourceConnectivityPolicy: policy,
      remoteSourceConnectivityStartupCoordinator: .init(
        healthChecks: [health], remoteSourceConnectivityPolicy: policy))
    state.items = issues + [grimmoryBook]
  }
  func enqueue(_ item: ReadableItem) -> Task<Void, Error> {
    controller.onDownloadRemoteItem(
      stateProvider: provider, updateState: update, scope: scope,
      item: item, canScheduleSource: ready, onResult: report)
  }
  func schedule() async throws {
    try await controller.scheduleQueuedDownloads(scope: scope, canScheduleSource: ready).value
  }
  func remove(_ item: ReadableItem, catalog: AppCatalogStateCoordinator? = nil) throws -> AppToastMessage {
    controller.onDeleteRemoteLocalFile(
      stateProvider: provider, updateState: update,
      scope: scope, item: item, catalog: catalog,
      onRemovalFailure: { [weak self] in self?.toast = AppToasts.downloadRemovalFailed() },
      showToast: { [weak self] in self?.toast = $0 })
    return try #require(toast)
  }
}

@MainActor struct AppRemoteDownloadControllerAddedTest {
  @Test func downloadAgainKeepsCopyAlreadyPassedByRunningBatch() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    d.policy.markReachable(.KAVITA)
    let first = akiraIssue(1), next = akiraIssue(2)
    try await d.controller.onDownloadRemoteItems(
      stateProvider: d.provider, updateState: d.update, scope: d.scope,
      items: [first, next], canScheduleSource: d.ready).value
    let batch = try persistenceSingle(await d.store.getEntries())
    try await d.store.updateStatus(entryId: batch.id, status: .Running)
    _ = d.comics.stored.withLock { $0.insert(first.id) }
    try await d.store.updateProgress(entryId: batch.id, completedItemIds: [first.id],
                                     currentItemId: next.id, currentItemTitle: next.title)
    try await d.controller.onDownloadAgain(
      stateProvider: d.provider, updateState: d.update, scope: d.scope,
      item: first, canScheduleSource: d.ready, onResult: d.report).value
    #expect(d.comics.storedDocumentUri(item: first) != nil)
    #expect(d.comics.deleted.withLock { $0.isEmpty })
    #expect(d.scheduler.scheduled.value == [batch.id])
    #expect(d.results.map(\.outcome) == [.AlreadyQueued])
  }

  @Test func offlineReplacementExplainsWhyTheCopyWasKept() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    d.policy.markUnavailable(.KAVITA)
    let book = akiraIssue(1)
    _ = d.comics.stored.withLock { $0.insert(book.id) }
    try await d.controller.onDownloadAgain(
      stateProvider: d.provider, updateState: d.update, scope: d.scope,
      item: book, canScheduleSource: d.ready, onResult: d.report).value
    let result = try #require(d.results.first)
    let toast = AppToasts.download(result) {}
    #expect(toast.text == "Can't reach Kavita. Kept the copy on this device.")
    #expect(toast.icon == .error)
    #expect(toast.actionLabel == nil)
    #expect(try await d.store.getEntries().isEmpty)
  }

  @Test func offlineReplacementKeepsTheReadersCopy() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    let book = akiraIssue(1)
    d.policy.markUnavailable(.KAVITA)
    _ = d.comics.stored.withLock { $0.insert(book.id) }
    try await d.controller.onDownloadAgain(
      stateProvider: d.provider, updateState: d.update, scope: d.scope,
      item: book, canScheduleSource: d.ready, onResult: d.report).value
    #expect(d.comics.storedDocumentUri(item: book) != nil)
    #expect(d.comics.deleted.withLock { $0.isEmpty })
    #expect(d.scheduler.scheduled.value.isEmpty)
  }

  @Test func replacementStillRunsWhenLibraryRefreshFailsAfterUnlink() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    let book = akiraIssue(1)
    d.policy.markReachable(.KAVITA)
    _ = d.comics.stored.withLock { $0.insert(book.id) }
    d.books.fail.withLock { $0 = true }
    try await d.controller.onDownloadAgain(
      stateProvider: d.provider, updateState: d.update, scope: d.scope,
      item: book, canScheduleSource: d.ready, onResult: d.report).value
    #expect(d.comics.storedDocumentUri(item: book) == nil)
    #expect(d.scheduler.scheduled.value.count == 1)
    #expect(d.results.map(\.outcome) == [.Queued])
  }

  @Test func keepDownloadedHandlesManualDownloadAfterSnapshot() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    d.policy.markReachable(.KAVITA)
    try await d.enqueue(akiraIssue(1)).value
    let keep = d.controller.keepDownloadedAction(
      state: d.provider, update: d.update, scope: d.scope, canSchedule: d.ready)
    keep([akiraIssue(1), akiraIssue(2)])
    try await drainReaderScope(d.scope)
    let entries = try await d.store.getEntries()
    #expect(entries.map(\.actionItemIds).contains([akiraIssue(2).id]))
    #expect(entries.count == 2)
  }

  @Test func addedEnqueueSeriesReportsBeforeProbeThenSchedulesAndCancels() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: d.issues).rootItems
    let series = try #require(roots.first { $0.isSeriesContainer() })
    try await d.enqueue(series).value
    #expect(d.statesAtResult == [.Unknown])
    #expect(d.results.map(\.outcome) == [.Queued])
    #expect(d.health.calls.value == 1 && d.policy.isReachable(.KAVITA))
    #expect(d.scheduler.scheduled.value.isEmpty)
    let entry = try persistenceSingle(await d.store.getEntries())
    #expect(entry.actionItems.map(\.id) == d.issues.map(\.id))
    try await d.schedule()
    #expect(d.scheduler.scheduled.value == [entry.id])
    try await d.controller.cancelDownload(scope: d.scope, entryId: entry.id).value
    #expect(d.scheduler.cancelled.value == [entry.id])
    #expect(try await d.store.getEntry(entryId: entry.id)?.status == .Canceled)
    try await d.controller.retryDownload(scope: d.scope, entryId: entry.id, canScheduleSource: d.ready).value
    #expect(d.scheduler.scheduled.value == [entry.id, entry.id])
    try await d.controller.cancelDownload(scope: d.scope, entryId: entry.id).value
    try await d.controller.removeDownload(scope: d.scope, entryId: entry.id).value
    #expect(try await d.store.getEntries().isEmpty)
  }

  @Test(arguments: [true, false])
  func retryAfterRelaunchProbesOnlyAnAcceptedWaitingJob(_ offline: Bool) async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    try await d.store.putEntry(entry: DownloadEntry(
      id: "retry", selectedItemId: "issue", selectedItemTitle: "Issue", sourceType: .KAVITA,
      actionItems: [], trackedItemIds: ["issue"], completedItemIds: [], status: .Failed,
      createdAtEpochMillis: 1, updatedAtEpochMillis: 1))
    if offline { d.policy.markUnavailable(.KAVITA) }
    for _ in 0..<2 {
      try await d.controller.retryDownload(
        scope: d.scope, entryId: "retry", canScheduleSource: d.ready).value
    }
    #expect(d.health.calls.value == 1)
    #expect(d.policy.isReachable(.KAVITA))
    #expect(d.scheduler.scheduled.value.isEmpty)
    try await d.schedule()
    #expect(d.scheduler.scheduled.value == ["retry"])
  }

  @Test func emptyBatchReportsNothingSelectedBeforeReturn() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    let job = d.controller.onDownloadRemoteItems(
      stateProvider: d.provider, updateState: d.update, scope: d.scope, items: [],
      canScheduleSource: d.ready, onResult: d.report)
    #expect(d.results == [.init(
      message: "Nothing selected to download", isError: true, outcome: .NothingSelected)])
    try await job.value
    #expect(d.results.count == 1 && d.health.calls.value == 0)
    #expect(try await d.store.getEntries().isEmpty)
  }

  @Test func addedBatchDeduplicatesAndWaitingSourceIsCheckedOnlyOnce() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    d.health.configured.set(false)
    try await d.controller.onDownloadRemoteItems(
      stateProvider: d.provider, updateState: d.update,
      scope: d.scope, items: [akiraIssue(1), akiraIssue(2), akiraIssue(1)],
      canScheduleSource: d.ready, onResult: d.report
    ).value
    #expect(d.health.calls.value == 1)
    try await d.schedule()
    try await d.schedule()
    #expect(d.health.calls.value == 2)
    #expect(d.scheduler.scheduled.value.isEmpty)
    let entry = try persistenceSingle(await d.store.getEntries())
    #expect(entry.actionItems.map(\.id) == [akiraIssue(1).id, akiraIssue(2).id])
    #expect(entry.status == .PausedConnectivity)
  }

  @Test(arguments: ["Download", "Download again", "Batch"])
  func immediatelyRequestRemovedBook(_ request: String) async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    d.policy.markReachable(.KAVITA)
    let issue = akiraIssue(1)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    d.comics.downloads.set([])
    let notice = try d.remove(issue)
    switch request {
    case "Batch":
      try await d.controller.onDownloadRemoteItems(
        stateProvider: d.provider, updateState: d.update, scope: d.scope,
        items: [issue, grimmoryBook], canScheduleSource: d.ready, onResult: d.report).value
    case "Download again":
      try await d.controller.onDownloadAgain(
        stateProvider: d.provider, updateState: d.update, scope: d.scope,
        item: issue, canScheduleSource: d.ready, onResult: d.report).value
    default: try await d.enqueue(issue).value
    }
    #expect(d.results.map(\.outcome) == [.Queued])
    let worker = RemoteDownloadWorkerRunner(
      store: d.store, remoteDownloadDataSources: [d.comics], completionSideEffects: [])
    for id in d.scheduler.scheduled.value { _ = try await worker.runEntry(entryId: id) }
    notice.onDismissed?()
    try await drainReaderScope(d.scope)
    #expect(d.comics.downloads.value == [issue.id])
    #expect(d.comics.storedDocumentUri(item: issue) != nil)
  }

  @Test func openCompletedEntryDuringRemovalRechecksTheFile() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    d.policy.markReachable(.KAVITA)
    let issue = akiraIssue(1)
    d.comics.downloads.set([])
    try await d.enqueue(issue).value
    let id = try #require(d.scheduler.scheduled.value.first)
    let worker = RemoteDownloadWorkerRunner(
      store: d.store, remoteDownloadDataSources: [d.comics], completionSideEffects: [])
    _ = try await worker.runEntry(entryId: id)
    #expect(try await d.controller.resolveOpenItem(entryId: id)?.id == issue.id)
    d.comics.holdDeletionUntilLookup.withLock { $0 = ReaderTestGate() }
    _ = try d.remove(issue)
    #expect(try await d.controller.resolveOpenItem(entryId: id) == nil)
  }

  @Test func dropControllerWithoutDismissingRemoval() async throws {
    let issue = akiraIssue(1)
    let (scope, comics) = try { () throws -> (TaskScope, LibraryTestDownloads) in
      let d = try DownloadActions()
      _ = d.comics.stored.withLock { $0.insert(issue.id) }
      _ = try d.remove(issue)
      d.toast = nil
      return (d.scope, d.comics)
    }()
    defer { scope.cancel() }
    try await drainReaderScope(scope)
    #expect(comics.storedDocumentUri(item: issue) == nil)
  }

  @Test(arguments: [true, false])
  func refusedDeleteRestoresBothMarks(_ throwsError: Bool) async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    d.state.downloadedRemoteItemIds = [grimmoryBook.id]
    d.state.locallyAvailableRemoteItemIds = [grimmoryBook.id]
    d.books.throwOnRemoval.withLock { $0 = throwsError }
    d.books.refuseRemoval.withLock { $0 = true }
    _ = try d.remove(grimmoryBook)
    try await drainReaderScope(d.scope)
    #expect(d.toast?.text == "Couldn’t remove the download")
    #expect(d.state.downloadedRemoteItemIds.contains(grimmoryBook.id))
    #expect(d.state.locallyAvailableRemoteItemIds.contains(grimmoryBook.id))
  }

  @Test(arguments: [true, false])
  func undoRemovedSeriesRequiresServer(_ online: Bool) async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    if online { d.policy.markReachable(.KAVITA) } else { d.policy.markUnavailable(.KAVITA) }
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: d.issues).rootItems
    let series = try #require(roots.first { $0.isSeriesContainer() })
    let ids = d.issues.prefix(2).map(\.id)
    d.comics.stored.withLock { $0 = ModelStringSet(ids) }
    d.state.downloadedRemoteItemIds = ModelStringSet(ids + [grimmoryBook.id])
    d.state.locallyAvailableRemoteItemIds = ModelStringSet(ids + [series.id, grimmoryBook.id])
    let undo = try d.remove(series)
    #expect(undo.onDismissed == nil)
    undo.onAction?()
    try await drainReaderScope(d.scope)
    #expect(d.comics.stored.withLock { $0.isEmpty })
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(d.state.downloadedRemoteItemIds == [grimmoryBook.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [grimmoryBook.id])
    if online {
      #expect(d.scheduler.scheduled.value.count == 1)
      #expect(try await d.store.getEntries().map(\.actionItemIds) == [ids])
    } else {
      #expect(d.scheduler.scheduled.value.isEmpty)
      #expect(d.toast?.text == "Can't reach Kavita" && d.toast?.isError == true)
    }
  }

  @Test func undoBringsBackTheIssuesThatAreNotOnTheirWayYet() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    d.policy.markReachable(.KAVITA)
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: d.issues).rootItems
    let series = try #require(roots.first { $0.isSeriesContainer() })
    let ids = d.issues.map(\.id)
    d.comics.stored.withLock { $0 = ModelStringSet(ids) }
    d.state.downloadedRemoteItemIds = ModelStringSet(ids)
    let undo = try d.remove(series)
    try await drainReaderScope(d.scope)
    // A list that keeps its next book downloaded asks for the first issue before Undo is tapped.
    try await d.enqueue(d.issues[0]).value
    undo.onAction?()
    try await drainReaderScope(d.scope)
    let entries = try await d.store.getEntries().map(\.actionItemIds)
    #expect(entries.count == 2 && entries.contains([ids[0]]) && entries.contains([ids[1], ids[2]]))
  }

  @Test(arguments: [true, false])
  func undoWaitsForARunningCheckOfTheServer(_ reachable: Bool) async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    let issue = akiraIssue(1)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    d.policy.markChecking(.KAVITA)
    let undo = try d.remove(issue)
    d.toast = nil
    undo.onAction?()
    try await libraryWait { d.comics.storedDocumentUri(item: issue) == nil }
    for _ in 0..<50 { await Task.yield() }
    #expect(d.toast == nil)
    #expect(try await d.store.getEntries().isEmpty)
    if reachable { d.policy.markReachable(.KAVITA) } else { d.policy.markUnavailable(.KAVITA) }
    try await drainReaderScope(d.scope)
    #expect(try await d.store.getEntries().count == (reachable ? 1 : 0))
    #expect(d.toast?.text == (reachable ? nil : "Can't reach Kavita"))
  }

  @Test func undoThatCannotBeQueuedSaysSo() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.toast = nil }
    d.policy.markReachable(.KAVITA)
    let issue = akiraIssue(1)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    let undo = try d.remove(issue)
    try await d.db.write { db in
      try db.execute(sql: """
        CREATE TRIGGER reject_insert BEFORE INSERT ON download_queue_entries
        BEGIN SELECT RAISE(ABORT, 'insert failed'); END
        """)
    }
    undo.onAction?()
    try await drainReaderScope(d.scope)
    #expect(d.toast?.text == "Couldn’t download \(issue.libraryDisplayLabel()) again")
    #expect(d.toast?.isError == true)
  }

  @Test func lateRemovalPreservesCompletedCatalogScan() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel(); d.books.gate.open(); d.toast = nil }
    let removed = libraryBook("removed"), added = libraryBook("added")
    d.state = AppUiState(items: [removed], downloadedRemoteItemIds: [removed.id],
                         locallyAvailableRemoteItemIds: [removed.id])
    d.comics.stored.withLock { $0 = [removed.id, added.id] }
    let h = try LibraryCatalogHarness([removed, added], stored: [added.id])
    defer { h.scope.cancel() }
    d.books.gate.opened.set(false)
    try d.remove(removed, catalog: h.coordinator).onDismissed?()
    try await libraryWait { d.books.started.opened.value }

    d.state.replaceCatalogItems([removed, added])
    h.coordinator.refreshDownloadedRemoteItemIdsAsync(
      scope: d.scope, stateProvider: d.provider, updateState: d.update, items: d.state.items)
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing && d.state.downloadedRemoteItemIds.contains(added.id) }
    d.books.gate.open()
    try await drainReaderScope(d.scope)
    #expect(h.downloads.calls.withLock { $0 } == 2)
    #expect(d.state.downloadedRemoteItemIds == [added.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [added.id])
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
  }

  @Test func oldCatalogDeletionRetriesNewCatalogScanOnce() async throws {
    let d = try DownloadActions()
    let scanScope = TaskScope()
    defer { d.scope.cancel(); scanScope.cancel(); d.books.gate.open(); d.comics.gate.open(); d.toast = nil }
    let removed = libraryBook("removed"), added = libraryBook("added")
    d.state = AppUiState(items: [removed], downloadedRemoteItemIds: [removed.id],
                         locallyAvailableRemoteItemIds: [removed.id])
    d.comics.stored.withLock { $0 = [removed.id, added.id] }

    // Hold the deletion on the second source after it read the old list from the first.
    let h = try LibraryCatalogHarness([removed, added], stored: [added.id], paused: true)
    defer { h.scope.cancel(); h.downloads.gate.open() }
    d.books.gate.opened.set(false)
    try d.remove(removed, catalog: h.coordinator).onDismissed?()
    try await libraryWait { d.books.started.opened.value }

    d.state.replaceCatalogItems([removed, added])
    h.coordinator.refreshDownloadedRemoteItemIdsAsync(
      scope: scanScope, stateProvider: d.provider, updateState: d.update, items: d.state.items)
    try await libraryWait { h.downloads.started.opened.value }
    d.books.gate.open()
    try await libraryWait { h.downloads.calls.withLock { $0 } == 2 }
    #expect(!d.state.isRemoteItemLocalStateKnown)
    #expect(d.state.isRemoteItemLocalStateRefreshing)

    h.downloads.gate.open()
    try await drainReaderScope(d.scope)
    try await drainReaderScope(scanScope)
    #expect(h.downloads.calls.withLock { $0 } == 2)
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(d.state.downloadedRemoteItemIds == [added.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [added.id])
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
  }

  @Test func refusedRemovalDoesNotQueueOrReportAFreshCopy() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    let issue = akiraIssue(1)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    d.comics.refuseRemoval.withLock { $0 = true }
    try await d.controller.onDownloadAgain(
      stateProvider: d.provider, updateState: d.update,
      scope: d.scope, item: issue, canScheduleSource: d.ready,
      onRemovalFailure: { d.toast = AppToasts.downloadRemovalFailed() }, onResult: d.report
    ).value
    #expect(d.toast?.isError == true)
    #expect(d.state.downloadedRemoteItemIds.contains(issue.id))
    #expect(d.state.downloadedRemoteItemIds.contains(grimmoryBook.id))
    #expect(d.scheduler.scheduled.value.isEmpty && d.results.isEmpty)
    #expect(try await d.store.getEntries().isEmpty)
  }

  @Test func readerReplacementReturnsToErrorIfRemovalWasRefused() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    let issue = akiraIssue(1)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    d.comics.refuseRemoval.withLock { $0 = true }
    let ready = try await d.controller.replaceReaderCopy(
      stateProvider: d.provider, updateState: d.update, scope: d.scope,
      item: issue, canScheduleSource: d.ready,
      onRemovalFailure: { d.toast = AppToasts.downloadRemovalFailed() }, onResult: d.report)
    #expect(!ready && d.toast?.isError == true && d.results.isEmpty)
    #expect(d.scheduler.scheduled.value.isEmpty)
  }

  @Test(arguments: [DownloadEntryStatus.Completed, .Failed, .Canceled])
  func readerReplacementOnlyReopensAfterARealCopyArrives(_ status: DownloadEntryStatus) async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    d.policy.markReachable(.KAVITA)
    let issue = akiraIssue(2)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    let job = Task {
      try await d.controller.replaceReaderCopy(
        stateProvider: d.provider, updateState: d.update, scope: d.scope,
        item: issue, canScheduleSource: d.ready,
        onRemovalFailure: { Issue.record("Unexpected removal failure") }, onResult: d.report)
    }
    defer { job.cancel() }
    try await pendingUntil { !d.results.isEmpty }
    let entry = try #require(try await d.store.getEntries().first)
    if status == .Completed { _ = d.comics.stored.withLock { $0.insert(issue.id) } }
    try await d.store.updateStatus(entryId: entry.id, status: status, completedAtEpochMillis: 10)
    let ready = try await job.value
    #expect(ready == (status == .Completed))
  }

  @Test func addedDownloadAgainDeletesBeforeSchedulingFreshEntry() async throws {
    let d = try DownloadActions()
    defer { d.scope.cancel() }
    d.policy.markReachable(.KAVITA)
    let issue = akiraIssue(2)
    _ = d.comics.stored.withLock { $0.insert(issue.id) }
    d.state.downloadedRemoteItemIds = [issue.id, grimmoryBook.id]
    try await d.controller.onDownloadAgain(
      stateProvider: d.provider, updateState: d.update,
      scope: d.scope, item: issue, canScheduleSource: d.ready, onResult: d.report
    ).value
    try await pendingUntil { !d.results.isEmpty }
    #expect(d.comics.deleted.withLock { $0 } == [issue.id])
    #expect(d.state.downloadedRemoteItemIds == [grimmoryBook.id])
    #expect(d.results.map(\.outcome) == [.Queued] && d.health.calls.value == 0)
    #expect(d.scheduler.scheduled.value.count == 1)
  }

  @Test func addedCancelledScopeDoesNotEnqueueOrReport() async throws {
    let d = try DownloadActions()
    d.scope.cancel()
    let job = d.enqueue(akiraIssue(1))
    await #expect(throws: CancellationError.self) { try await job.value }
    #expect(d.results.isEmpty && d.health.calls.value == 0)
    #expect(try await d.store.getEntries().isEmpty)
  }
}
