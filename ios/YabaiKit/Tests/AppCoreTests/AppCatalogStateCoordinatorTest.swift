import CoreModel
import FeatureLibrary
import Testing

@testable import AppCore

@MainActor struct AppCatalogStateCoordinatorTest {
  private let book = libraryBook("book-1", "Remote Book")
  private var books: [Library] {
    [
      Library(
        id: comicsID, sourceType: .KAVITA, title: "Comics", remoteId: "k-comics",
        contentType: .BOOKS)
    ]
  }
  private let local = LibraryFilterState(fileLocations: [.LOCAL])
  private func filtered(
    _ item: ReadableItem, known: Bool = true, downloaded: Bool = false, libraries: [Library] = []
  ) -> AppUiState {
    let items = [item]
    let scope = items.remoteItemLocalAvailabilityScopeIds()
    return AppUiState(
      selectedSource: .KAVITA, libraries: libraries, items: items,
      libraryFiltersBySource: [.KAVITA: local],
      downloadedRemoteItemIds: downloaded ? [item.id] : [],
      locallyAvailableRemoteItemIds: downloaded ? scope : [],
      remoteItemLocalStateItemIds: [item.id], remoteItemLocalAvailabilityScopeIds: scope,
      isRemoteItemLocalStateKnown: known, hydratedSources: [.KAVITA])
  }
  @Test("local filter is pending only while remote local availability is unknown")
  func localFilterIsPendingOnlyWhileRemoteLocalAvailabilityIsUnknown() {
    var state = AppUiState(selectedSource: .KAVITA, libraryFiltersBySource: [.KAVITA: local])
    #expect(state.isSelectedLibraryLocalAvailabilityPending)
    state.isRemoteItemLocalStateKnown = true
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    state.isRemoteItemLocalStateRefreshing = true
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    state.isRemoteItemLocalStateKnown = false
    state.isRemoteItemLocalStateRefreshing = false
    state.selectedSource = .LOCAL
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
  }
  @Test("catalog snapshot preserves known series container local availability")
  func catalogSnapshotPreservesKnownSeriesContainerLocalAvailability() async throws {
    let issue = libraryIssue("series-7")
    let id = try containerID(issue)
    let h = try LibraryCatalogHarness([issue], libraries: [comicsLibrary], paused: true)
    defer { h.scope.cancel() }
    let d = try LibraryStateDriver(
      .init(
        items: [issue], locallyAvailableRemoteItemIds: [id],
        remoteItemLocalStateItemIds: [issue.id],
        remoteItemLocalAvailabilityScopeIds: [issue.id, id], isRemoteItemLocalStateKnown: true),
      recompute: false)
    let quick = try await h.observe(d)
    #expect(quick.downloadedRemoteItemIds.isEmpty)
    #expect(quick.locallyAvailableRemoteItemIds == [id])
    #expect(quick.isRemoteItemLocalStateKnown)
    #expect(quick.isRemoteItemLocalStateRefreshing)
    h.downloads.gate.open()
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing }
  }
  @Test("catalog scope change without local state marks local filter availability pending")
  func catalogScopeChangeWithoutLocalStateMarksLocalFilterAvailabilityPending() async throws {
    let old = libraryBook("old-book", "Old Book")
    let new = libraryBook("new-book", "New Book")
    let h = try LibraryCatalogHarness([new], libraries: books, paused: true)
    defer { h.scope.cancel() }
    let d = try LibraryStateDriver(filtered(old, libraries: books))
    let quick = try await h.observe(d)
    #expect(quick.remoteItemLocalStateItemIds == [new.id])
    #expect(!quick.isRemoteItemLocalStateKnown)
    #expect(quick.isRemoteItemLocalStateRefreshing)
    #expect(quick.isSelectedLibraryLocalAvailabilityPending)
    #expect(quick.visibleItems.isEmpty)
    h.downloads.gate.open()
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing }
  }
  @Test(
    "catalog snapshot preserves known local filter results until availability refresh completes")
  func catalogSnapshotPreservesKnownLocalFilterResultsUntilAvailabilityRefreshCompletes()
    async throws
  {
    let h = try LibraryCatalogHarness([book], libraries: books, stored: [book.id], paused: true)
    defer { h.scope.cancel() }
    let d = try LibraryStateDriver(filtered(book, downloaded: true, libraries: books))
    let quick = try await h.observe(d)
    #expect(quick.downloadedRemoteItemIds == [book.id])
    #expect(quick.locallyAvailableRemoteItemIds == [book.id])
    #expect(quick.visibleItems.map(\.id) == [book.id])
    h.downloads.gate.open()
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing }
    #expect(d.state.downloadedRemoteItemIds == [book.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [book.id])
    h.downloads.stored.withLock { $0 = [] }
    h.refresh(d)
    try await d.drain()
    #expect(d.state.downloadedRemoteItemIds.isEmpty)
    #expect(d.state.locallyAvailableRemoteItemIds.isEmpty)
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
    #expect(d.state.visibleItems.isEmpty)
  }
  @Test("known empty local filter renders while availability refresh discovers downloads")
  func knownEmptyLocalFilterRendersWhileAvailabilityRefreshDiscoversDownloads() async throws {
    let h = try LibraryCatalogHarness([book], stored: [book.id], paused: true)
    let d = try LibraryStateDriver(filtered(book))
    h.refresh(d)
    try await libraryWait { h.downloads.started.opened.value }
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(d.state.isRemoteItemLocalStateRefreshing)
    #expect(!d.state.isSelectedLibraryLocalAvailabilityPending)
    #expect(d.state.visibleItems.isEmpty)
    h.downloads.gate.open()
    try await d.drain()
    #expect(d.state.downloadedRemoteItemIds == [book.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [book.id])
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
    #expect(d.state.visibleItems.map(\.id) == [book.id])
  }
  @Test("catalog snapshot starts same scope availability refresh atomically")
  func catalogSnapshotStartsSameScopeAvailabilityRefreshAtomically() async throws {
    let h = try LibraryCatalogHarness([book], libraries: books, paused: true)
    defer { h.scope.cancel() }
    let d = try LibraryStateDriver(filtered(book, libraries: books))
    let quick = try await h.observe(d)
    #expect(quick.isRemoteItemLocalStateKnown)
    #expect(quick.isRemoteItemLocalStateRefreshing)
    #expect(!quick.isSelectedLibraryLocalAvailabilityPending)
    #expect(quick.visibleItems.isEmpty)
    h.downloads.gate.open()
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing }
  }
  @Test("series container scope change marks local availability pending")
  func seriesContainerScopeChangeMarksLocalAvailabilityPending() async throws {
    let old = libraryIssue("series-old")
    let new = libraryIssue()
    let h = try LibraryCatalogHarness(
      [new], libraries: [comicsLibrary], stored: [new.id], paused: true)
    defer { h.scope.cancel() }
    let d = try LibraryStateDriver(filtered(old, downloaded: true, libraries: [comicsLibrary]))
    let quick = try await h.observe(d)
    let a = try containerID(old)
    let b = try containerID(new)
    #expect(!quick.locallyAvailableRemoteItemIds.contains(a))
    #expect(!quick.locallyAvailableRemoteItemIds.contains(b))
    #expect(!quick.isRemoteItemLocalStateKnown)
    #expect(quick.isRemoteItemLocalStateRefreshing)
    #expect(quick.isSelectedLibraryLocalAvailabilityPending)
    #expect(quick.visibleItems.isEmpty)
    h.downloads.gate.open()
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing }
  }
  @Test("availability refresh derives series container local availability")
  func availabilityRefreshDerivesSeriesContainerLocalAvailability() async throws {
    let issue = libraryIssue()
    let id = try containerID(issue)
    let h = try LibraryCatalogHarness([issue], libraries: [comicsLibrary], stored: [issue.id])
    let d = try LibraryStateDriver(filtered(issue, known: false, libraries: [comicsLibrary]))
    h.refresh(d)
    try await d.drain()
    #expect(d.state.downloadedRemoteItemIds == [issue.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [issue.id, id])
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
    #expect(d.state.visibleItems.map(\.id) == [id])
  }
  @Test("availability refresh lands while a library recompute holds the screen back")
  func availabilityRefreshLandsWhileALibraryRecomputeHoldsTheScreenBack() async throws {
    let issue = libraryBook("issue-1", "Akira 1", .CBZ)
    let h = try LibraryCatalogHarness([issue], libraries: [comicsLibrary], stored: [issue.id])
    let d = try LibraryStateDriver(
      .init(
        selectedSource: .KAVITA, libraries: [comicsLibrary], items: [issue],
        hydratedSources: [.KAVITA]), recompute: false)
    h.refresh(d, shown: d.state)
    #expect(d.state.isRemoteItemLocalStateRefreshing)
    try await d.drain()
    #expect(d.state.downloadedRemoteItemIds == [issue.id])
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
  }
  @Test("availability refresh failure settles pending state with preserved known ids")
  func availabilityRefreshFailureSettlesPendingStateWithPreservedKnownIds() async throws {
    let h = try LibraryCatalogHarness([book], stored: [book.id])
    let d = try LibraryStateDriver(filtered(book, downloaded: true))
    h.downloads.fail.withLock { $0 = true }
    h.refresh(d)
    try await d.drain()
    #expect(d.state.downloadedRemoteItemIds == [book.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [book.id])
    #expect(d.state.isRemoteItemLocalStateKnown)
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
    #expect(d.state.visibleItems.map(\.id) == [book.id])
  }
  @Test("availability refresh failure keeps unknown availability pending")
  func availabilityRefreshFailureKeepsUnknownAvailabilityPending() async throws {
    let h = try LibraryCatalogHarness([book], stored: [book.id])
    let d = try LibraryStateDriver(filtered(book, known: false), recompute: false)
    h.downloads.fail.withLock { $0 = true }
    h.refresh(d)
    try await d.drain()
    #expect(!d.state.isRemoteItemLocalStateKnown)
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
    #expect(d.state.isSelectedLibraryLocalAvailabilityPending)
  }
  @Test func downloadCompletionUsesLatestCatalogWhileScreenLags() async throws {
    let old = filtered(libraryBook("old"))
    let h = try LibraryCatalogHarness([book], stored: [book.id], paused: true)
    let d = try LibraryStateDriver(old, recompute: false)
    defer { h.scope.cancel(); d.scope.cancel(); h.downloads.gate.open() }
    _ = try await h.observe(d)
    h.coordinator.refreshDownloadedRemoteItemIdsAsync(
      scope: d.scope, stateProvider: { old }, updateState: d.update, items: old.items)
    #expect(d.state.remoteItemLocalStateItemIds == [book.id])
    h.downloads.gate.open()
    try await d.drain()
    #expect(d.state.downloadedRemoteItemIds == [book.id])
    #expect(d.state.locallyAvailableRemoteItemIds == [book.id])
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
  }

  @Test func changedAvailabilityRetriesOnceWithoutPublishingStaleMarks() async throws {
    let h = try LibraryCatalogHarness([book], stored: [book.id], paused: true)
    let d = try LibraryStateDriver(filtered(book, downloaded: true), recompute: false)
    defer { d.scope.cancel(); h.downloads.gate.open() }
    h.refresh(d)
    try await libraryWait { h.downloads.started.opened.value }
    h.downloads.stored.withLock { $0 = [] }
    d.update {
      $0.withRemoteItemLocalState(
        downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [], isRefreshing: true)
    }
    d.published = []
    h.downloads.gate.open()
    try await d.drain()
    #expect(h.downloads.calls.withLock { $0 } == 2)
    #expect(d.published.allSatisfy { $0.locallyAvailableRemoteItemIds.isEmpty })
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
  }

  @Test func replacedCatalogWithSameIDsRejectsOldScan() async throws {
    let h = try LibraryCatalogHarness([book], stored: [book.id], paused: true)
    let d = try LibraryStateDriver(filtered(book), recompute: false)
    defer { d.scope.cancel(); h.downloads.gate.open() }
    h.refresh(d)
    try await libraryWait { h.downloads.started.opened.value }
    h.downloads.stored.withLock { $0 = [] }
    d.update { state in
      var next = state
      next.replaceCatalogItems([libraryBook(book.id, "Replacement")])
      return next
    }
    h.downloads.gate.open()
    try await d.drain()
    #expect(h.downloads.calls.withLock { $0 } == 2)
    #expect(d.published.allSatisfy { $0.downloadedRemoteItemIds.isEmpty })
    #expect(!d.state.isRemoteItemLocalStateRefreshing)
  }

  @Test("stale availability refresh does not overwrite newer local state")
  func staleAvailabilityRefreshDoesNotOverwriteNewerLocalState() async throws {
    let h = try LibraryCatalogHarness([book], stored: [book.id], paused: true)
    let d = try LibraryStateDriver(filtered(book, downloaded: true))
    h.refresh(d)
    try await libraryWait { h.downloads.started.opened.value }
    // The paused scan already captured the book. A fresh scan must see the deletion.
    h.downloads.stored.withLock { $0 = [] }
    d.update {
      $0.withRemoteItemLocalState(
        downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [], isKnown: true)
    }
    d.published = []
    h.downloads.gate.open()
    try await d.drain()
    #expect(h.downloads.calls.withLock { $0 } == 2)
    #expect(d.published.allSatisfy { $0.downloadedRemoteItemIds.isEmpty && $0.locallyAvailableRemoteItemIds.isEmpty })
    #expect(d.state.downloadedRemoteItemIds.isEmpty)
    #expect(d.state.locallyAvailableRemoteItemIds.isEmpty)
    #expect(d.state.visibleItems.isEmpty)
  }
}
