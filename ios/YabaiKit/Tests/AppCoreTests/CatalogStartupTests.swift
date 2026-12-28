import CoreCommon
import CoreModel
@testable import FeatureLibrary
import FeatureLibraryShelves
import Testing
@testable import AppCore

private struct CatalogReadProbe: RemoteItemLocalStateCache {
  let last = CurrentValueFlow("")
  let loads = CurrentValueFlow(0)
  func load(items: [ReadableItem]) -> RemoteItemLocalState? {
    loads.update { $0 += 1 }
    last.set(items.first?.id ?? "")
    return nil
  }
  func store(items: [ReadableItem], state: RemoteItemLocalState) {}
}

@MainActor private final class CatalogComputes {
  let scope = TaskScope()
  let computer = LibraryDerivedStateComputer()
  let coordinator: AppLibraryStateRecomputeCoordinator
  var state: AppUiState
  var count = 0

  init() throws {
    coordinator = AppLibraryStateRecomputeCoordinator(
      libraryDerivedStateComputer: computer,
      libraryShelvesStateComputer: .init(seriesContinuationResolver: .init()))
    state = try coordinator.initialize(baseState: .init(selectedSource: .GRIMMORY))
  }

  func apply(_ snapshot: AppCatalogSnapshot) async throws {
    let merge = AppCatalogSnapshotMerge(snapshot)
    // Prime the exact key. Every full compute, and only a full compute, now records a hit.
    _ = try computer.compute(merge.apply(state).toLibraryDerivedStateInput())
    let before = computer.derivedStateCacheHits
    try coordinator.updateState(currentState: state, transform: merge.apply, scope: scope) {
      self.state = $0
    }
    try await drainReaderScope(scope)
    count += computer.derivedStateCacheHits - before
  }
}

@MainActor struct CatalogStartupTests {
  @Test func savedCatalogBuildsIndexOffMainBeforeFirstQuickState() async throws {
    let items = [grimmoryBook, akiraIssue(1), akiraIssue(2)]
    let h = try LibraryCatalogHarness(
      items, libraries: [booksLibrary, comicsLibrary], paused: true, source: .GRIMMORY)
    let driver = try LibraryStateDriver(.init(selectedSource: .GRIMMORY))
    defer { h.scope.cancel(); driver.scope.cancel(); h.downloads.gate.open() }
    let computer = driver.coordinator.computer
    let before = computer.sourceIndexBuilds
    let mainBefore = computer.mainThreadIndexBuilds
    let snapshot = try h.snapshots.initialSnapshot()
    let reference = try LibraryStateDriver(driver.state)
    defer { reference.scope.cancel() }
    reference.update(AppCatalogSnapshotMerge(snapshot).apply)

    h.coordinator.observeCatalog(
      scope: h.scope, stateProvider: { driver.state }, recompute: driver.coordinator, updateState: driver.update)
    try await libraryWait { !driver.published.isEmpty }
    #expect(driver.published.first == reference.published.first)
    #expect(driver.published.first?.sourceItems == [grimmoryBook])
    try await driver.drain()
    #expect(driver.state.libraryHasAllBadges)
    #expect(computer.sourceIndexBuilds - before == 1)
    let mainBuilds = computer.mainThreadIndexBuilds - mainBefore
    #expect(mainBuilds == 0)
  }

  @Test func libraryTitlesArrivingAfterSavedBooksDoNotReindexOnMain() async throws {
    let items = [akiraIssue(1), akiraIssue(2)]
    let h = try LibraryCatalogHarness(items, paused: true)
    let driver = try LibraryStateDriver(.init(selectedSource: .KAVITA))
    defer { h.scope.cancel(); driver.scope.cancel(); h.downloads.gate.open() }
    let computer = driver.coordinator.computer
    let mainBefore = computer.mainThreadIndexBuilds
    h.coordinator.observeCatalog(
      scope: h.scope, stateProvider: { driver.state }, recompute: driver.coordinator, updateState: driver.update)
    try await libraryWait { driver.state.libraryHasAllBadges }
    let identity = driver.state.itemsIdentity
    let roots = driver.state.sourceItems
    h.catalog.libraries.set([comicsLibrary])
    try await libraryWait { driver.state.selectedSourceLibraryTitlesById[comicsID] == comicsLibrary.title }
    #expect(driver.state.itemsIdentity === identity)
    #expect(driver.state.sourceItems == roots)
    let mainBuilds = computer.mainThreadIndexBuilds - mainBefore
    #expect(mainBuilds == 0)
  }

  @Test func burstComputesOnlyNewestWaitingSnapshot() async throws {
    let probe = CatalogReadProbe()
    let h = try LibraryCatalogHarness([], libraries: [booksLibrary], cache: probe)
    let all = try CatalogComputes()
    let queued = try CatalogComputes()
    defer { h.scope.cancel(); all.scope.cancel(); queued.scope.cancel() }
    var iterator = h.snapshots.observe(scope: h.scope).makeAsyncIterator()
    let initial = try #require(try await iterator.next())
    // Hold the consumer until the producer has assembled three distinct catalogs.
    for id in ["one", "two", "three"] {
      var book = grimmoryBook
      book.id = id
      h.catalog.items.set([book])
      try await libraryWait { probe.last.value == id }
      var snapshot = initial
      snapshot.items = [book]
      snapshot.catalogItems = [book]
      try await all.apply(snapshot)
    }
    // A fourth assembly proves the preceding yield has returned.
    let loads = probe.loads.value
    h.catalog.preferencesFlow.set(.init(themeMode: .paper))
    try await libraryWait { probe.loads.value > loads }
    var themed = initial
    themed.items = h.catalog.getItems()
    themed.catalogItems = themed.items
    themed.themeMode = .paper
    try await all.apply(themed)
    while let snapshot = try await iterator.next() {
      try await queued.apply(snapshot)
      if snapshot.themeMode == .paper { break }
    }
    #expect(all.count == 3)
    #expect(queued.count == 1)
    #expect(queued.state == all.state)
  }

  @Test func firstObservationCompletesQuickPreviewOnce() async throws {
    let h = try LibraryCatalogHarness([grimmoryBook], libraries: [booksLibrary])
    let driver = try LibraryStateDriver(.init(
      selectedSource: .GRIMMORY, libraries: [booksLibrary], items: [grimmoryBook]))
    defer { h.scope.cancel(); driver.scope.cancel() }
    var snapshot = try h.snapshots.initialSnapshot()
    #expect(!driver.state.libraryHasAllBadges)
    try h.coordinator.applyCatalog(AppCatalogSnapshotMerge(snapshot), updateState: driver.update)
    try await driver.drain()
    #expect(driver.state.libraryHasAllBadges)
    let identity = driver.state.itemsIdentity
    snapshot.themeMode = .paper
    try h.coordinator.applyCatalog(AppCatalogSnapshotMerge(snapshot), updateState: driver.update)
    try await driver.drain()
    #expect(driver.state.itemsIdentity === identity)
    #expect(driver.state.themeMode == .paper)
  }

  @Test func hydrationReleasesSavedWindowEvenWhenBooksAreEqual() async throws {
    let books = [libraryBook("one"), libraryBook("two")]
    let h = try LibraryCatalogHarness(books, libraries: [comicsLibrary])
    let driver = try LibraryStateDriver(.init(
      selectedSource: .KAVITA, coldStartOrderedItemIdsBySource: [.KAVITA: ["two"]]))
    defer { h.scope.cancel(); driver.scope.cancel() }
    var snapshot = try h.snapshots.initialSnapshot()
    snapshot.hydratedSources = []
    driver.update(AppCatalogSnapshotMerge(snapshot).apply)
    try await driver.drain()
    #expect(driver.state.sourceItems.map(\.id) == ["two"])
    snapshot.hydratedSources = [.KAVITA]
    driver.update(AppCatalogSnapshotMerge(snapshot).apply)
    try await driver.drain()
    #expect(driver.state.sourceItems == books)
  }

  @Test func backBeforeSeriesCommitReleasesWindowAfterHydration() async throws {
    let issue = akiraIssue(1)
    let series = try containerID(issue)
    let book = libraryBook()
    let h = try LibraryCatalogHarness([issue, akiraIssue(2), book], libraries: [comicsLibrary])
    let driver = try LibraryStateDriver(.init(
      selectedSource: .KAVITA, coldStartOrderedItemIdsBySource: [.KAVITA: [book.id]]))
    defer { h.scope.cancel(); driver.scope.cancel() }
    var snapshot = try h.snapshots.initialSnapshot()
    snapshot.hydratedSources = []
    driver.update(AppCatalogSnapshotMerge(snapshot).apply)
    try await driver.drain()
    #expect(driver.state.sourceItems == [book])

    // Keep the main actor until Back so neither series computation can commit.
    let key = try #require(issue.seriesGroupKey())
    try driver.change { $0.selectedSeriesKeys = [.KAVITA: key] }
    snapshot.hydratedSources = [.KAVITA]
    driver.update(AppCatalogSnapshotMerge(snapshot).apply)
    try driver.change {
      #expect($0.isSeriesBrowseActive && $0.isSelectedSourceHydrated)
      $0.selectedSeriesKeys = [:]
    }
    try await driver.drain()
    #expect(driver.state.sourceItems.map(\.id).sorted() == [series, book.id].sorted())
  }

  @Test func themeSnapshotDoesNotRebuildLists() async throws {
    let h = try LibraryCatalogHarness([grimmoryBook], libraries: [booksLibrary])
    let lists = try ListsHarness()
    defer { h.scope.cancel(); lists.stop() }
    var snapshot = try h.snapshots.initialSnapshot()
    var state = AppUiState(selectedSource: .GRIMMORY)
    var builds = 0
    func apply(_ snapshot: AppCatalogSnapshot) async throws {
      state = AppCatalogSnapshotMerge(snapshot).apply(state)
      let previous = lists.model.catalogData
      try await lists.model.refreshCatalog(lists.model.catalogInputs(state))
      if lists.model.catalogData !== previous { builds += 1 }
    }
    try await apply(snapshot)
    #expect(builds == 1)
    snapshot.themeMode = .paper
    try await apply(snapshot)
    #expect(builds == 1)
    snapshot.progressByItemId[grimmoryBook.id] = continuing()
    try await apply(snapshot)
    #expect(builds == 2)
    snapshot.includesRemoteItemLocalState = true
    snapshot.locallyAvailableRemoteItemIds = [grimmoryBook.id]
    try await apply(snapshot)
    #expect(builds == 3)
  }

  @Test func themeRefreshKeepsListsInputsThroughAvailabilityScan() async throws {
    let book = libraryBook()
    let h = try LibraryCatalogHarness([book], libraries: [comicsLibrary], stored: [book.id])
    let driver = try LibraryStateDriver(.init(selectedSource: .KAVITA), recompute: false)
    defer { h.scope.cancel(); driver.scope.cancel() }
    _ = try await h.observe(driver)
    try await libraryWait { !driver.state.isRemoteItemLocalStateRefreshing }
    let inputs = ListsCatalogInputs(stored: [], storedShelves: nil, uiState: driver.state)
    driver.published = []
    h.catalog.preferencesFlow.set(.init(themeMode: .paper))
    try await libraryWait { driver.state.themeMode == .paper && !driver.state.isRemoteItemLocalStateRefreshing }
    #expect(driver.published.allSatisfy {
      ListsCatalogInputs(stored: [], storedShelves: nil, uiState: $0) == inputs
    })
  }

  @Test func themeKeepsCatalogWithoutFullCompute() async throws {
    let h = try LibraryCatalogHarness([grimmoryBook], libraries: [booksLibrary])
    let driver = try CatalogComputes()
    defer { h.scope.cancel(); driver.scope.cancel() }
    var iterator = h.snapshots.observe(scope: h.scope).makeAsyncIterator()
    try await driver.apply(#require(try await iterator.next()))
    #expect(driver.count == 1)
    var expected = driver.state
    expected.themeMode = .paper
    h.catalog.preferencesFlow.set(.init(themeMode: .paper))
    var snapshot = try #require(try await iterator.next())
    snapshot.libraries = snapshot.libraries.map { $0 }
    snapshot.items = snapshot.items.map { $0 }
    try await driver.apply(snapshot)
    #expect(driver.count == 1)
    #expect(driver.state.itemsIdentity === expected.itemsIdentity)
    #expect(driver.state == expected)
  }
}
