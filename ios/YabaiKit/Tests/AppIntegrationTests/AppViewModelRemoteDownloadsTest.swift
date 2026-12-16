import AppCore
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLibrary
import Testing

@MainActor struct AppViewModelRemoteDownloadsTest {
  private let graph = AppViewModelTestSupport()
  private let first = akiraIssue(1)
  private let second = akiraIssue(2)

  private func grimmoryModel(
    _ content: FakeGrimmoryContentRepository = .init(),
    syncs: [any SourceProgressSync] = []
  ) throws -> AppViewModel {
    let model = try graph.createViewModel(
      sampleItems: [remoteBook], grimmoryContentRepository: content, sourceProgressSyncs: syncs)
    model.onSourceSelected(.GRIMMORY)
    return model
  }

  private func seriesModel(
    stored: ModelStringSet = [], failing: ModelStringSet = []
  ) throws -> AppViewModel {
    try graph.createViewModel(sampleItems: [first, second], remoteDownloadDataSources: [
      FakeGrimmoryContentRepository(),
      FakeRemoteDownloadDataSource(sourceType: .KAVITA, storedItemIds: stored, failingItemIds: failing)
    ])
  }

  @Test("download grimmory item marks it local and enables location filter")
  func downloadGrimmoryItem() async throws {
    defer { graph.clearViewModel() }
    let model = try grimmoryModel()
    model.onDownloadRemoteItem(remoteBook)
    try await waitForUiState { model.uiState.downloadedRemoteItemIds.contains(remoteBook.id) }
    #expect(model.uiState.downloadedRemoteItemIds == [remoteBook.id])
    try await waitForUiState { model.uiState.selectedLibraryFilterFacets.fileLocations == [.LOCAL] }
    #expect(model.uiState.selectedLibraryFilterFacets.fileLocations == [.LOCAL])
    let local = LibraryFilterState(fileLocations: [.LOCAL])
    model.onLibraryFiltersChanged(local)
    try await waitForUiState { model.uiState.selectedLibraryFilters == local }
    #expect(model.uiState.visibleItems == [remoteBook])
  }

  @Test("download from a source nothing has reached yet checks the source and starts")
  func downloadFromUnknownSource() async throws {
    defer { graph.clearViewModel() }
    let check = CountingOnlineHealthCheck(.GRIMMORY)
    let files = FakeGrimmoryContentRepository()
    let policy = RemoteSourceConnectivityPolicy()
    let model = try graph.createViewModel(
      sampleItems: [remoteBook], grimmoryContentRepository: files,
      remoteSourceConnectivityPolicy: policy, remoteSourceHealthChecks: [check])
    model.onSourceSelected(.GRIMMORY)
    model.onDownloadRemoteItem(remoteBook)
    try await waitForUiState {
      model.uiState.downloadedRemoteItemIds.contains(remoteBook.id)
        && model.downloadsSnapshot.entries.map(\.status) == [.Completed]
    }
    #expect(check.callCount == 1)
    #expect(policy.isReachable(.GRIMMORY))
    #expect(model.downloadsSnapshot.entries.only?.completedItemIds == [remoteBook.id])
    #expect(files.storedDocumentUri(item: remoteBook) != nil)
  }

  @Test("download again marks the item downloaded while its first download is still listed")
  func downloadAgain() async throws {
    defer { graph.clearViewModel() }
    let model = try grimmoryModel()
    model.onDownloadRemoteItem(remoteBook)
    try await waitForUiState { model.uiState.downloadedRemoteItemIds.contains(remoteBook.id) }
    model.onDownloadAgain(remoteBook)
    try await waitForUiState {
      model.downloadsSnapshot.entries.filter { $0.status == .Completed }.count == 2
        && model.uiState.downloadedRemoteItemIds.contains(remoteBook.id)
    }
  }

  @Test("download grimmory failure is recorded in downloads snapshot")
  func recordFailure() async throws {
    defer { graph.clearViewModel() }
    let model = try grimmoryModel(.init(downloadFailure: TestFailure("Disk full")))
    model.onDownloadRemoteItem(remoteBook)
    try await waitForUiState { model.downloadsSnapshot.failedEntries.only?.errorMessage == "Disk full" }
    let entry = try #require(model.downloadsSnapshot.failedEntries.only)
    #expect(entry.status == .Failed)
    #expect(entry.errorMessage == "Disk full")
  }

  @Test("remove failed download clears it from downloads snapshot")
  func removeFailure() async throws {
    defer { graph.clearViewModel() }
    let model = try grimmoryModel(.init(downloadFailure: TestFailure("Disk full")))
    model.onDownloadRemoteItem(remoteBook)
    try await waitForUiState { model.downloadsSnapshot.failedEntries.only?.errorMessage == "Disk full" }
    let id = try #require(model.downloadsSnapshot.failedEntries.only?.id)
    model.removeDownload(id)
    try await waitForUiState { model.downloadsSnapshot.entries.isEmpty }
    #expect(model.downloadsSnapshot.failedEntries.isEmpty)
    #expect(model.downloadsSnapshot.entries.isEmpty)
  }

  @Test("download grimmory success remains successful when progress sync fails")
  func successfulDownloadDespiteSyncFailure() async throws {
    defer { graph.clearViewModel() }
    let model = try grimmoryModel(syncs: [FailingSourceProgressSync(sourceType: .GRIMMORY)])
    model.onDownloadRemoteItem(remoteBook)
    try await waitForUiState { model.uiState.downloadedRemoteItemIds.contains(remoteBook.id) }
    #expect(model.uiState.downloadedRemoteItemIds == [remoteBook.id])
  }

  @Test("download kavita item marks it local and enables location filter")
  func downloadKavitaItem() async throws {
    defer { graph.clearViewModel() }
    let comic = kavitaComic("Remote Comic")
    let model = try graph.createViewModel(sampleItems: [comic], remoteDownloadDataSources: [
      FakeGrimmoryContentRepository(), FakeRemoteDownloadDataSource(sourceType: .KAVITA)
    ])
    model.onSourceSelected(.KAVITA)
    model.onDownloadRemoteItem(comic)
    try await waitForUiState { model.uiState.downloadedRemoteItemIds.contains(comic.id) }
    #expect(model.uiState.downloadedRemoteItemIds.contains(comic.id))
    #expect(model.uiState.locallyAvailableRemoteItemIds.contains(comic.id))
    let local = LibraryFilterState(fileLocations: [.LOCAL])
    model.onLibraryFiltersChanged(local)
    try await waitForUiState { model.uiState.selectedLibraryFilters == local }
    #expect(model.uiState.visibleItems.count == 1)
    let item = try #require(model.uiState.visibleItems.only)
    #expect(item.sourceType == .KAVITA && item.isSeriesContainer())
  }

  @Test("download kavita series container downloads all child issues and marks series local")
  func downloadSeries() async throws {
    defer { graph.clearViewModel() }
    let model = try seriesModel()
    let root = try #require(model.uiState.visibleItems.only)
    model.onDownloadRemoteItem(root)
    try await waitForUiState { model.uiState.downloadedRemoteItemIds == [first.id, second.id] }
    #expect(model.uiState.downloadedRemoteItemIds == [first.id, second.id])
    #expect(model.uiState.locallyAvailableRemoteItemIds == [first.id, second.id, root.id])
    try await waitForUiState {
      let actions = model.uiState.remoteDownloadActionAvailability
      return !actions.downloadableItemIds.contains(root.id) && actions.deletableDownloadedItemIds.contains(root.id)
    }
    #expect(!model.uiState.remoteDownloadActionAvailability.downloadableItemIds.contains(root.id))
    #expect(model.uiState.remoteDownloadActionAvailability.deletableDownloadedItemIds.contains(root.id))
    let local = LibraryFilterState(fileLocations: [.LOCAL])
    model.onLibraryFiltersChanged(local)
    try await waitForUiState { model.uiState.selectedLibraryFilters == local }
    #expect(model.uiState.visibleItems.count == 1)
    #expect(model.uiState.visibleItems.only?.id == root.id)
  }

  @Test("download selected kavita issues enqueues one batch and marks all local")
  func downloadBatch() async throws {
    defer { graph.clearViewModel() }
    let model = try seriesModel()
    let root = try #require(model.uiState.visibleItems.only)
    model.onDownloadRemoteItems([first, second])
    // The catalog can see both files before the worker publishes the completed row.
    try await waitForUiState {
      model.uiState.downloadedRemoteItemIds.contains(first.id)
        && model.uiState.downloadedRemoteItemIds.contains(second.id)
        && model.downloadsSnapshot.completedEntries.only != nil
    }
    let entry = try #require(model.downloadsSnapshot.completedEntries.only)
    #expect(entry.totalItemCount == 2)
    #expect(entry.selectedItemTitle == "2 selected items")
    #expect(model.uiState.downloadedRemoteItemIds == [first.id, second.id])
    #expect(model.uiState.locallyAvailableRemoteItemIds == [first.id, second.id, root.id])
  }

  @Test("partially downloaded kavita series stays local but still exposes series download action")
  func partiallyAvailableSeries() async throws {
    defer { graph.clearViewModel() }
    let model = try seriesModel(stored: [first.id])
    try await waitForUiState { model.uiState.isRemoteItemLocalStateKnown }
    let root = try #require(model.uiState.visibleItems.only)
    #expect(model.uiState.downloadedRemoteItemIds == [first.id])
    #expect(model.uiState.locallyAvailableRemoteItemIds == [first.id, root.id])
    try await waitForUiState {
      let actions = model.uiState.remoteDownloadActionAvailability
      return actions.downloadableItemIds.contains(root.id) && actions.deletableDownloadedItemIds.contains(root.id)
    }
    #expect(model.uiState.remoteDownloadActionAvailability.downloadableItemIds.contains(root.id))
    #expect(model.uiState.remoteDownloadActionAvailability.deletableDownloadedItemIds.contains(root.id))
    let local = LibraryFilterState(fileLocations: [.LOCAL])
    model.onLibraryFiltersChanged(local)
    try await waitForUiState { model.uiState.selectedLibraryFilters == local }
    #expect(model.uiState.visibleItems == [root])
  }

  @Test("partially downloaded kavita series reports already local and failed downloads separately")
  func failedRemainingIssue() async throws {
    defer { graph.clearViewModel() }
    let model = try seriesModel(stored: [first.id], failing: [second.id])
    try await waitForUiState { model.uiState.visibleItems.count == 1 && model.uiState.isRemoteItemLocalStateKnown }
    let root = try #require(model.uiState.visibleItems.only)
    model.onDownloadRemoteItem(root)
    try await waitForUiState { model.downloadsSnapshot.failedEntries.only?.status == .Failed }
    #expect(model.uiState.downloadedRemoteItemIds == [first.id])
    let failed = try #require(model.downloadsSnapshot.failedEntries.only)
    #expect(failed.status == .Failed)
    #expect(failed.errorMessage == "Unable to download Akira: Issue 2.")
  }

  @Test("remove failed partial series download clears downloaded local state")
  func removeFailedSeries() async throws {
    defer { graph.clearViewModel() }
    let model = try seriesModel(failing: [second.id])
    let root = try #require(model.uiState.visibleItems.only)
    model.onDownloadRemoteItem(root)
    try await waitForUiState {
      model.downloadsSnapshot.failedEntries.only?.errorMessage == "Unable to download Akira: Issue 2."
        && model.uiState.downloadedRemoteItemIds.contains(first.id)
    }
    #expect(model.uiState.downloadedRemoteItemIds == [first.id])
    #expect(model.uiState.locallyAvailableRemoteItemIds == [first.id, root.id])
    model.removeDownload(try #require(model.downloadsSnapshot.failedEntries.only?.id))
    try await waitForUiState {
      model.downloadsSnapshot.entries.isEmpty && model.uiState.downloadedRemoteItemIds.isEmpty
        && model.uiState.locallyAvailableRemoteItemIds.isEmpty
    }
    #expect(model.downloadsSnapshot.entries.isEmpty)
    #expect(model.uiState.downloadedRemoteItemIds.isEmpty)
    #expect(model.uiState.locallyAvailableRemoteItemIds.isEmpty)
  }

  @Test("series download tracks root and child ids and blocks duplicate child request")
  func duplicateChild() async throws {
    defer { graph.clearViewModel() }
    let source = BlockingRemoteDownloadDataSource(sourceType: .KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [first, second], remoteDownloadDataSources: [FakeGrimmoryContentRepository(), source])
    let root = try #require(model.uiState.visibleItems.only)
    model.onDownloadRemoteItem(root)
    try await source.awaitFirstDownloadStarted()
    // The queue and the library projection publish on separate tasks.
    try await waitForUiState {
      model.downloadsSnapshot.entries.only?.status == .Running
        && model.uiState.downloadingRemoteItemIds.contains(root.id)
    }
    #expect(model.uiState.downloadingRemoteItemIds == [root.id, first.id, second.id])
    model.onDownloadRemoteItem(first)
    try await waitForUiState { graph.queue.enqueueAttempts == 2 }
    #expect(source.startedItemIds() == [first.id])
    source.cancelFirstDownload()
    try await waitForUiState { model.downloadsSnapshot.entries.only?.status == .Queued }
  }

  @Test("download stopped without a user cancel stays queued and shows no error")
  func stoppedDownload() async throws {
    defer { graph.clearViewModel() }
    let comic = sampleItem(id: "chapter-1", title: "Akira 001", format: .CBZ)
    let source = BlockingRemoteDownloadDataSource(sourceType: .KAVITA)
    let model = try graph.createViewModel(
      sampleItems: [comic], remoteDownloadDataSources: [FakeGrimmoryContentRepository(), source])
    model.onDownloadRemoteItem(comic)
    try await source.awaitFirstDownloadStarted()
    try await waitForUiState { model.downloadsSnapshot.entries.only?.status == .Running }
    source.cancelFirstDownload()
    try await waitForUiState { model.downloadsSnapshot.entries.only?.status == .Queued }
    #expect(model.downloadsSnapshot.failedEntries.isEmpty)
    #expect(model.downloadsSnapshot.completedEntries.isEmpty)
    #expect(model.downloadsSnapshot.entries.map(\.status) == [.Queued])
  }

  @Test("delete grimmory local file removes downloaded state")
  func deleteGrimmoryFile() async throws {
    defer { graph.clearViewModel() }
    let model = try grimmoryModel(.init(storedItemIds: [remoteBook.id]))
    try await waitForUiState {
      let state = model.uiState
      return state.downloadedRemoteItemIds == [remoteBook.id] && !state.isRemoteItemLocalStateRefreshing
        && state.selectedSource == .GRIMMORY && state.selectedLibraryFilterFacets.fileLocations == [.LOCAL]
        && state.remoteDownloadActionAvailability.deletableDownloadedItemIds.contains(remoteBook.id)
    }
    #expect(model.uiState.downloadedRemoteItemIds == [remoteBook.id])
    model.onDeleteRemoteLocalFile(remoteBook)
    try await waitForUiState {
      model.uiState.downloadedRemoteItemIds.isEmpty && model.uiState.selectedLibraryFilterFacets.fileLocations == [.SERVER]
    }
    #expect(model.uiState.downloadedRemoteItemIds.isEmpty)
    #expect(model.uiState.selectedLibraryFilterFacets.fileLocations == [.SERVER])
  }
}
