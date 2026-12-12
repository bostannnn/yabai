import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryShelves
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppCore

private final class UncooperativeShelfInput: LibraryShelvesInputResolver {
  let waiting = Mutex<CheckedContinuation<Void, Never>?>(nil)
  func resolve(state: AppUiState) async throws -> LibraryShelvesInput? {
    if state.items.first?.id == "old" {
      await withCheckedContinuation { pending in waiting.withLock { $0 = pending } }
    }
    return state.toLibraryShelvesInput()
  }
  func release() {
    let pending = waiting.withLock { slot in
      defer { slot = nil }
      return slot
    }
    pending?.resume()
  }
}
private final class RecordingSeeder: ColdStartCatalogSeeder {
  let ids = Mutex<[String]>([])
  func seedItemsByIds(sourceType: SourceType, orderedItemIds: [String]) async throws {
    ids.withLock { $0 = orderedItemIds }
  }
}
private final class RecordingOrderStore: ColdStartLibraryOrderStore {
  let reads = Mutex(0)
  func save(sourceType: SourceType, orderedItemIds: [String]) {}
  func restore(sourceType: SourceType) -> [String] {
    reads.withLock { $0 += 1 }
    return [grimmoryBook.id]
  }
}

@MainActor struct AppLibraryCoordinationAddedTest {
  @Test func addedStaleRecomputeReturningAfterReplacementCannotPublish() async throws {
    let resolver = UncooperativeShelfInput()
    defer { resolver.release() }
    let d = try LibraryStateDriver(
      .init(selectedSource: .KAVITA, libraries: [comicsLibrary], hydratedSources: [.KAVITA]),
      resolver: resolver)
    try d.change {
      $0.items = [libraryBook("old")]
      $0.progressByItemId = ["old": continuing()]
    }
    try await libraryWait { resolver.waiting.withLock { $0 != nil } }
    try d.change {
      $0.items = [libraryBook("new")]
      $0.progressByItemId = ["new": continuing(0.7, 99)]
    }
    try await libraryWait { !d.published.isEmpty }
    resolver.release()
    try await d.drain()
    #expect(d.published.count == 1)
    #expect(d.state.visibleItems.map(\.id) == ["new"])
    #expect(d.state.libraryShelvesState.continueReading.map(\.item.id) == ["new"])
  }

  @Test func addedRetainedPresentationPerViewAcrossRecomputeWithSeriesBooksAndImport() async throws
  {
    let issues = [akiraIssue(1), akiraIssue(2)]
    let catalog = issues + [grimmoryBook, importedBook]
    let d = try LibraryStateDriver(
      .init(
        selectedSource: .KAVITA, libraries: [comicsLibrary, booksLibrary], items: catalog,
        progressByItemId: [grimmoryBook.id: continuing(), importedBook.id: continuing(0.4, 40)],
        hydratedSources: [.KAVITA, .GRIMMORY, .LOCAL]))
    let root = d.state.visibleItems
    #expect(root.contains { $0.isSeriesContainer() })
    try d.change { $0.selectedSource = .GRIMMORY }
    try await d.drain()
    let books = d.state.visibleItems
    #expect(books == [grimmoryBook])
    try d.change { $0.selectedSource = .LOCAL }
    try await d.drain()
    #expect(d.state.visibleItems == [importedBook])
    try d.change {
      $0.selectedSource = .GRIMMORY
      $0.progressByItemId[grimmoryBook.id] = continuing(0.75, 100)
    }
    #expect(sharesCatalogStorage(books, d.state.visibleItems))
    #expect(d.state.libraryShelvesState.continueReading.first?.progress.fraction == 0.35)
    try await d.drain()
    #expect(d.state.libraryShelvesState.continueReading.first?.progress.fraction == 0.75)
    try d.change { $0.selectedSource = .KAVITA }
    #expect(sharesCatalogStorage(root, d.state.visibleItems))
    try await d.drain()
    #expect(d.state.visibleItems == root)
  }

  @Test func addedPartialCatalogMergeReplacesOnlyKnownLibraryBeforeFullScan() async throws {
    let issues = [akiraIssue(1), akiraIssue(2)]
    let cache = InMemoryRemoteItemLocalStateCache()
    let series = try containerID(akiraIssue(1))
    cache.store(
      items: issues,
      state: .init(
        downloadedItemIds: [akiraIssue(2).id], locallyAvailableItemIds: [akiraIssue(2).id, series]))
    let h = try LibraryCatalogHarness(
      issues + [grimmoryBook], libraries: [comicsLibrary, booksLibrary], stored: [grimmoryBook.id],
      paused: true, cache: cache)
    defer { h.scope.cancel() }
    h.documents.importedItemsFlow.set([importedBook])
    let initial = try h.snapshots.initialSnapshot()
    #expect(initial.items == issues + [grimmoryBook, importedBook])
    #expect(initial.hydratedSources == [.KAVITA, .GRIMMORY, .LOCAL])
    #expect(h.downloads.calls.withLock { $0 } == 0)
    let state = AppUiState(items: initial.items).withRemoteItemLocalState(
      downloadedRemoteItemIds: [akiraIssue(1).id, grimmoryBook.id],
      locallyAvailableRemoteItemIds: [akiraIssue(1).id, series, grimmoryBook.id])
    let d = try LibraryStateDriver(state, recompute: false)
    let quick = try await h.observe(d)
    #expect(Array(quick.downloadedRemoteItemIds) == [grimmoryBook.id, akiraIssue(2).id])
    #expect(quick.locallyAvailableRemoteItemIds == [akiraIssue(2).id, series, grimmoryBook.id])
    #expect(quick.isRemoteItemLocalStateKnown && quick.isRemoteItemLocalStateRefreshing)
    h.downloads.gate.open()
    try await libraryWait { !d.state.isRemoteItemLocalStateRefreshing }
    #expect(d.state.downloadedRemoteItemIds == [grimmoryBook.id])
    #expect(h.coordinator.catalogItems() == issues + [grimmoryBook])
    var route = d.state
    route.activeReader = .EPUB
    route.selectedItemId = importedBook.id
    try h.coordinator.updateLibraryState(
      currentState: route, updateState: d.update, selectedSource: .LOCAL)
    #expect(d.state.selectedItem == importedBook)
    try h.coordinator.updateLibraryState(
      currentState: route, updateState: d.update, selectedItemId: nil, activeReader: nil)
    #expect(d.state.selectedItem == nil && d.state.activeReader == nil)
  }

  @Test func addedDatabaseShelvesUseBoundedReaderStateOnlyForEligibleSource() async throws {
    let issue = akiraIssue(1)
    let h = try LibraryCatalogHarness([issue, grimmoryBook])
    h.reader.store.progressByItemIdFlow.set([
      issue.id: .init(itemId: issue.id, locatorType: .PAGE, page: 3)
    ])
    let resolver = AppLibraryShelvesInputResolver(
      shelvesInputSource: LibraryMemberLookup(members: [issue]),
      libraryStateAssembler: h.assembler, readerSessionStore: h.reader.store)
    let input = try await resolver.resolve(state: .init(selectedSource: .KAVITA))
    #expect(input?.items == [issue])
    #expect(input?.progressByItemId[issue.id]?.currentPage == 4)
    let other = try await resolver.resolve(state: .init(selectedSource: .GRIMMORY))
    #expect(other == nil)
  }

  @Test func p3CancelledRestoreSkipsReadPublicationAndSeed() async throws {
    let store = RecordingOrderStore()
    let seeder = RecordingSeeder()
    let coordinator = AppColdStartLibraryViewCoordinator(
      orderStore: store, coldStartCatalogSeeder: seeder,
      libraryGridPager: try RecordingLibraryGridPager())
    let cancelled = try LibraryStateDriver(.init(selectedSource: .GRIMMORY), recompute: false)
    cancelled.scope.cancel()
    coordinator.restore(scope: cancelled.scope, source: .GRIMMORY, updateState: cancelled.update)
    try await cancelled.drain()
    #expect(store.reads.withLock { $0 } == 0)
    #expect(cancelled.published.isEmpty)
    #expect(cancelled.state.coldStartOrderedItemIdsBySource.isEmpty)
    #expect(seeder.ids.withLock { $0.isEmpty })

    let live = try LibraryStateDriver(.init(selectedSource: .GRIMMORY), recompute: false)
    defer { live.scope.cancel() }
    coordinator.restore(scope: live.scope, source: .GRIMMORY, updateState: live.update)
    #expect(store.reads.withLock { $0 } == 1)
    #expect(live.state.coldStartOrderedItemIdsBySource[.GRIMMORY] == [grimmoryBook.id])
    try await live.drain()
    #expect(seeder.ids.withLock { $0 } == [grimmoryBook.id])
  }

  @Test func addedColdStartCaptureReadsSQLOrVisibleOrderThenRestoresBeforeSeed() async throws {
    let suite = UUID().uuidString
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
    let store = SharedPreferencesColdStartLibraryOrderStore(
      preferences: UserDefaultsStartupPreferences(suiteName: suite))
    let seeder = RecordingSeeder()
    let pager = try RecordingLibraryGridPager()
    pager.ordered.withLock { $0 = ["series", "book"] }
    let capture = AppColdStartLibraryViewCoordinator(
      orderStore: store, coldStartCatalogSeeder: seeder, libraryGridPager: pager)
    let d = try LibraryStateDriver(.init(selectedSource: .KAVITA), recompute: false)
    for source in [SourceType.KAVITA, .GRIMMORY] {
      let state = AppUiState(
        selectedSource: source, hydratedSources: [source], visibleItems: [grimmoryBook])
      let stream = AsyncStream<AppUiState> {
        $0.yield(state)
        $0.yield(state)
        $0.finish()
      }
      try await capture.startCapture(scope: d.scope, uiStates: stream).value
    }
    #expect(store.restore(sourceType: .KAVITA) == ["series", "book"])
    #expect(store.restore(sourceType: .GRIMMORY) == [grimmoryBook.id])
    capture.restore(scope: d.scope, source: .KAVITA, updateState: d.update)
    #expect(d.state.coldStartOrderedItemIdsBySource[.KAVITA] == ["series", "book"])
    #expect(d.state.toLibraryDerivedStateInput().orderedItemScope?.key == "coldstart:KAVITA")
    try await d.drain()
    #expect(seeder.ids.withLock { $0 } == ["series", "book"])
    d.state.hydratedSources = [.KAVITA]
    #expect(d.state.toLibraryDerivedStateInput().orderedItemScope == nil)
  }
}
