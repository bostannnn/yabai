import CoreDatabase
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureLists
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import GRDB
import Observation
import Testing
@testable import AppCore
@testable import CoreCommon
@testable import DataRepository
@testable import YabaiUI

@MainActor struct AppStateOwnerAddedTest {
  @Test func keepDownloadedCountsOnlyAcceptedFilesAfterManualDownload() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.policy.markReachable(.KAVITA)
    h.policy.markReachable(.GRIMMORY)
    let active = akiraIssue(1), next = akiraIssue(2)
    let other = grimmoryBook.copy { $0.id = "grimmory:book:2"; $0.remoteId = "2" }
    let lists = h.lists
    lists.uiState.items = [active, next, grimmoryBook, other]
    for pair in [[active, next], [grimmoryBook, other]] {
      let id = try await lists.store.createList(name: pair[0].title, items: pair)
      try await lists.store.setKeepNextDownloaded(listId: id, keep: true)
    }
    try await lists.observe()
    h.owner.onKeepDownloaded([active]) { _ in }
    try await drainReaderScope(h.scope)
    let effect = AppListDownloads(model: lists.model, scope: lists.scope, sleep: { _ in })
    try await effect.update(lists.uiState, onQueue: h.owner.onKeepDownloaded)?.value
    try await drainReaderScope(h.scope)
    #expect(lists.model.keepDownloadedAsked == [next.id, other.id])
    #expect(h.scheduler.scheduled.value.count == 3)
    #expect(h.owner.toasts.current == nil)
  }

  @Test func keepDownloadedReportsFailedInsertAndRetriesOnChange() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.policy.markReachable(.KAVITA)
    let lists = h.lists, book = akiraIssue(1)
    lists.uiState.items = [book]
    let id = try await lists.store.createList(name: "Next", items: [book])
    try await lists.store.setKeepNextDownloaded(listId: id, keep: true)
    try await lists.observe()
    try await h.queueDao.database.write { db in
      try db.execute(sql: """
        CREATE TRIGGER reject_download BEFORE INSERT ON download_queue_entries
        BEGIN SELECT RAISE(ABORT, 'queue rejected'); END
        """)
    }
    let effect = AppListDownloads(model: lists.model, scope: lists.scope, sleep: { _ in })
    try await effect.update(lists.uiState, onQueue: h.owner.onKeepDownloaded)?.value
    try await drainReaderScope(h.scope)
    #expect(lists.model.keepDownloadedAsked.isEmpty)
    #expect(h.owner.toasts.current?.message.text == "Couldn’t download the book")
    try await h.queueDao.database.write { try $0.execute(sql: "DROP TRIGGER reject_download") }
    lists.uiState.items.append(akiraIssue(2))
    try await effect.update(lists.uiState, onQueue: h.owner.onKeepDownloaded)?.value
    try await drainReaderScope(h.scope)
    #expect(lists.model.keepDownloadedAsked == [book.id])
    #expect(h.scheduler.scheduled.value.count == 1)
  }

  @Test func addedStartChecksThenInitializesBothSourcesRestoresAndRebuildsOnce() async throws {
    let ids = [akiraIssue(2).id, akiraIssue(1).id]
    let h = try AppOwnerHarness(hydrated: false, restores: ids)
    defer { h.stop() }
    let app = h.owner
    #expect(h.events.value.isEmpty)
    #expect(!app.uiState.connection(.KAVITA).hasStoredSession)
    h.theme.store.set(.init(themeMode: .paper))
    h.direction.preferencesFlow.update { $0.libraryDirectionsById[comicsID] = .rtl }
    h.mode.preferencesFlow.update { $0.libraryModesById[comicsID] = .verticalScroll }
    try app.start()
    // Each of the two source initializations publishes through the route store before settings.
    #expect(Array(h.events.value.prefix(8)) == ["probe", "save", "save", "settings", "save", "browse", "save", "restore"])
    #expect(app.uiState.connection(.KAVITA).hasStoredSession)
    #expect(app.uiState.connection(.GRIMMORY).hasStoredSession)
    #expect(app.uiState.themeMode == .paper)
    #expect(app.uiState.libraryGridCellSizeDp == 160)
    #expect(app.uiState.coldStartOrderedItemIdsBySource[.KAVITA] == ids)
    #expect(app.uiState.selectedSourceConnectivity == .Checking)
    #expect(app.uiState.comicReadingDirectionPreferences.libraryDirectionsById[comicsID] == .rtl)
    #expect(app.uiState.comicReaderModePreferences.libraryModesById[comicsID] == .verticalScroll)
    try app.start()
    try await libraryWait {
      h.probe.calls.value == 1 && h.grid.seed.value == ids &&
        h.events.value.contains("grid") && h.events.value.contains("startup")
    }
    #expect(h.events.value.filter { $0 == "grid" }.count == 1)
    #expect(h.events.value.filter { $0 == "restore" }.count == 1)
    h.probe.gate.open()
    try await libraryWait { app.uiState.selectedSourceConnectivity == .Online }
    #expect(app.libraryGridPagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
      === app.libraryGridPagingData(source: .KAVITA, sortMode: .TITLE, filters: .init()))
    #expect(h.grid.base.requests.withLock { $0 } == 1)
  }

  @Test func addedProgressBeforeHydrationSeedsShelvesAndSavesRoute() async throws {
    let h = try AppOwnerHarness(hydrated: false)
    defer { h.stop() }
    try h.owner.start()
    try await libraryWait { h.shelves.inputs.value.contains(false) && !h.owner.uiState.isRemoteItemLocalStateRefreshing }
    #expect(!h.owner.uiState.libraryShelvesState.hasContent)
    let before = h.events.value.count
    h.sessions.saveProgress(item: akiraIssue(1), locator: .init(locatorType: .PAGE, page: 3), pageCount: 10)
    try await libraryWait { h.owner.uiState.libraryShelvesState.hasContent }
    #expect(!h.owner.uiState.isSelectedSourceHydrated)
    #expect(h.owner.uiState.libraryShelvesState.continueReading.first?.item.id == akiraIssue(1).id)
    #expect(h.shelves.inputs.value.contains(true))
    #expect(h.events.value.dropFirst(before).contains("save"))
    #expect(h.route.restore() == h.owner.uiState.toActiveRouteSnapshot())
  }

  @Test func addedUpdatePublishesObservableReaderRouteAndRestoresListContext() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    h.probe.gate.open()
    try app.start()
    let changed = CurrentValueFlow(false)
    withObservationTracking { _ = app.uiState.selectedItemId } onChange: { changed.set(true) }
    app.onItemSelected(grimmoryBook)
    try await libraryWait { app.uiState.selectedItemId == grimmoryBook.id }
    #expect(changed.value)
    #expect(app.uiState.activeReader == .EPUB)
    #expect(h.route.restore()?.readerItemId == grimmoryBook.id)
    #expect(h.route.restore()?.readerFormat == .EPUB)
    let list = AppReaderListContext(listId: "order", title: "Weekend", itemIds: [grimmoryBook.id, akiraIssue(1).id])
    app.restoreReaderListContext(list)
    #expect(app.uiState.readerListContext == list)
    try await app.onBackPressed()
    #expect(app.uiState.activeReader == nil)
    #expect(h.pages.trims.value.first?.mode == .DropPreviewsAndDistantPages)
    try await app.onAppStopped()
    #expect(h.pages.trims.value.last == .ClearAll)
  }

  @Test func addedUnchangedCompletionSetSkipsAvailabilityButUpdatesActiveIDs() throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let state = try AppStatePublication(factory: h.initial, scope: h.scope)
    var requests: [[ReadableItem]] = []
    var entry = DownloadEntry(
      id: "series", selectedItemId: "akira", selectedItemTitle: "Akira", sourceType: .KAVITA,
      actionItems: [], trackedItemIds: [akiraIssue(1).id, akiraIssue(2).id],
      completedItemIds: [], status: .Queued, createdAtEpochMillis: 10, updatedAtEpochMillis: 10)
    func send() { state.receive(.init(entries: [entry])) { requests.append($0) } }
    send()
    entry.status = .Running
    send()
    #expect(requests == [h.catalog.getItems()])
    #expect(state.uiState.downloadingRemoteItemIds == entry.trackedItemIds)
    entry.completedItemIds = [akiraIssue(1).id, akiraIssue(2).id]
    send()
    entry.completedItemIds = [akiraIssue(2).id, akiraIssue(1).id]
    entry.status = .Completed
    send()
    #expect(requests.count == 2)
    #expect(state.uiState.downloadingRemoteItemIds.isEmpty)
    #expect(state.downloadsSnapshot.completedEntries == [entry])
    entry.id = "download-again"
    send()
    #expect(requests.count == 3)
  }

  @Test(arguments: [true, false])
  func completedTransferRetiresOnlyItsOwnShortcut(replaceWithUndo: Bool) throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let state = try AppStatePublication(factory: h.initial, scope: h.scope)
    let host = AppToastState()
    let notice = AppToastMessage(text: "Downloading", icon: .download, actionLabel: "View")
    let undo = AppToastMessage(text: "Undo removal", actionLabel: "Undo", onAction: {})
    var first = DownloadEntry(
      id: "first", selectedItemId: "issue", selectedItemTitle: "Issue", sourceType: .KAVITA,
      actionItems: [], trackedItemIds: ["issue"], completedItemIds: [], status: .Running,
      createdAtEpochMillis: 10, updatedAtEpochMillis: 10)
    var other = first
    other.id = "second"
    state.showDownloadNotice(notice, entryId: first.id, host: host)
    state.receive(.init(entries: [other])) { _ in }
    state.receive(.init(entries: [first, other])) { _ in }
    #expect(host.current?.message.id == notice.id)
    if replaceWithUndo { host.show(undo) }
    first.status = .Completed
    state.receive(.init(entries: [first, other])) { _ in }
    #expect(host.current?.message.id == (replaceWithUndo ? undo.id : nil))
    state.showDownloadNotice(notice, entryId: first.id, host: host)
    #expect(host.current?.message.id == (replaceWithUndo ? undo.id : nil))
  }

  @Test func addedDownloadQueuedWhileCheckingThenScheduledWithViewToast() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    try app.start()
    app.onDownloadRemoteItem(akiraIssue(1))
    try await libraryWait { app.toasts.current != nil && app.downloadsSnapshot.entries.count == 1 }
    let message = try #require(app.toasts.current)
    #expect(message.message.actionLabel == "View")
    #expect(h.scheduler.scheduled.value.isEmpty)
    app.toasts.performAction(message)
    #expect(app.isDownloadsSheetVisible)
    app.hideDownloadsSheet()
    #expect(!app.isDownloadsSheetVisible)
    h.probe.gate.open()
    try await libraryWait { !h.scheduler.scheduled.value.isEmpty }
    #expect(h.scheduler.scheduled.value.first == app.downloadsSnapshot.entries.first?.id)
    #expect(app.toasts.current == nil)
  }

  @Test(arguments: [true, false])
  func openingDownloadsClearsOnlyItsOwnShortcut(replaceNotice: Bool) async throws {
    let h = try AppOwnerHarness()
    defer { h.probe.gate.open(); h.stop() }
    let app = h.owner
    try app.start()
    app.onDownloadRemoteItem(akiraIssue(1))
    try await libraryWait { app.toasts.current?.message.actionLabel == "View" }
    let replacement = AppToastMessage(text: "Unrelated action", actionLabel: "Undo", onAction: {})
    if replaceNotice { app.toasts.show(replacement) }
    app.showDownloadsSheet()
    #expect(app.isDownloadsSheetVisible)
    #expect(app.toasts.current?.message.id == (replaceNotice ? replacement.id : nil))
  }

  @Test func addedLocalImportMarkReadAndDeleteShowToasts() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    try app.start()
    app.onDocumentImported(URL(fileURLWithPath: "/imports/bad.bin"))
    try await libraryWait { app.toasts.current?.message.isError == true }
    #expect(app.toasts.current?.message.text == AppToasts.unreadableFile().text)
    app.onDocumentImported(URL(fileURLWithPath: "/imports/akira.cbz"))
    try await libraryWait { app.uiState.selectedItem == ownerCBZ && app.toasts.current?.message.icon == .added }
    #expect(app.uiState.activeReader == .CBZ)
    #expect(app.uiState.selectedSource == .LOCAL)
    app.onSetReadStatus(ownerCBZ, markAsRead: true)
    try await libraryWait { app.toasts.current?.message.text == "Marked as finished" }
    #expect(h.sessions.getProgress(item: ownerCBZ)?.isFinished == true)
    app.onDeleteImportedItem(ownerCBZ)
    try await libraryWait { app.toasts.current?.message.icon == .removed && app.uiState.selectedItemId == nil }
    #expect(!app.uiState.items.contains(ownerCBZ))
    #expect(app.uiState.activeReader == nil)
  }

  @Test func addedListModeUsesTemporaryFiltersAndListSelectionOpensBook() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    try app.start()
    let modes = AppListLibraryModes(app: app, model: h.lists.model, onFailure: { _ in Issue.record("list failure") })
    let filter = LibraryFilterState(formats: [.EPUB])
    modes.startListLibraryMode(.NewSmart(sourceType: .GRIMMORY, previousFilters: .init()), filters: filter)
    try await libraryWait { app.uiState.selectedSource == .GRIMMORY }
    #expect(app.uiState.selectedLibraryFilters == filter)
    #expect(h.browse.store.value.filtersBySource[.GRIMMORY] == nil)
    modes.endListLibraryMode(openListId: "weekend")
    #expect(app.uiState.topLevel == .Lists)
    #expect(app.uiState.selectedLibraryFilters.isEmpty)
    let list = AppReaderListContext(listId: "weekend", title: "Weekend", itemIds: [grimmoryBook.id])
    app.onListItemSelected(grimmoryBook, listContext: list)
    #expect(app.uiState.readerListContext == list)
    #expect(app.uiState.selectedItemId == grimmoryBook.id)
  }

  @Test func addedCancelledURLRequestToastsNothing() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.journal.cancelWrites.set(true)
    h.owner.onSetReadStatus(akiraIssue(1), markAsRead: true)
    try await drainReaderScope(h.scope)
    #expect(h.journal.attempts.value == 1)
    #expect(h.owner.toasts.current == nil)
    #expect(h.owner.uiState.progressSyncNotice == nil)
  }

  @Test func addedFullJournalIsLazySharedAndClearingStopsObservers() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    try app.start()
    let writes = JournalSnapshot(entries: [pendingEntry(grimmoryBook, state: .CLEAN)])
    h.journal.writes.set(writes)
    try await libraryWait { app.uiState.journalSnapshot == writes }
    #expect(h.journal.fullRequests.value == 0)
    #expect(app.journalFullSnapshotFlow.value == nil)
    let flow = app.journalFullSnapshotFlow
    let a = Task { for try await _ in flow {} }
    let b = Task { for try await _ in flow {} }
    defer { a.cancel(); b.cancel() }
    try await libraryWait { flow.value != nil }
    a.cancel()
    b.cancel()
    _ = await (a.result, b.result)
    h.journal.full.set(writes)
    try await libraryWait { flow.value == writes }
    #expect(h.journal.fullRequests.value == 1)
    app.onCleared()
    try await drainReaderScope(h.scope)
    let last = app.uiState
    h.policy.markUnavailable(.GRIMMORY)
    h.journal.writes.set(.init())
    h.catalog.items.set([])
    try app.start()
    #expect(h.scope.trackedTaskCount == 0)
    #expect(app.uiState == last)
    #expect(!h.application.isCancelled)
  }
}

extension AppStateOwnerAddedTest {
  @Test func addedCompositeReadyBeforeIssuesClearsSavedSelectionAndDoesNotRestoreIt() async throws {
    let repository = try RecordingLibraryGridPager().repository
    let issues = [akiraIssue(1), akiraIssue(2)]
    let key = try #require(akiraIssue(1).seriesGroupKey())
    try await repository.replaceSourceCatalog(
      sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
      items: issues.map { $0.toEntity(updatedAtEpochMillis: 1) })
    let h = try AppOwnerHarness(
      hydrated: false, composite: repository,
      saved: .init(topLevel: .Library, selectedSource: .KAVITA, selectedSeriesKeys: [.KAVITA: key]))
    defer { h.stop() }
    let app = h.owner
    try app.start()
    #expect(app.uiState.items == [ownerCBZ])
    #expect(app.uiState.selectedSeriesKeys[.KAVITA] == key)
    // Force the known ordering instead of relying on the race between the two upstreams.
    h.catalog.isHydratedFlow.set(true)
    try await libraryWait { app.uiState.isSelectedSourceHydrated }
    #expect(app.uiState.items == [ownerCBZ])
    #expect(app.uiState.selectedSeriesKeys[.KAVITA] == nil)
    #expect(h.route.restore()?.selectedSeriesKeys[.KAVITA] == nil)
    h.remoteGate.open()
    try await libraryWait { app.uiState.items.count == 3 }
    #expect(app.uiState.items.filter { $0.belongsToSeries(key) }.count == 2)
    #expect(app.uiState.selectedSeriesKeys[.KAVITA] == nil)
    #expect(h.route.restore()?.selectedSeriesKeys[.KAVITA] == nil)
  }
}
