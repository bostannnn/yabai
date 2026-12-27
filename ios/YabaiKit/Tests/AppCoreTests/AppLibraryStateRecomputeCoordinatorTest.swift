import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import Testing

@testable import AppCore

struct TestShelfResolver: LibraryShelvesInputResolver {
  let load: @Sendable (AppUiState) async throws -> LibraryShelvesInput?
  func resolve(state: AppUiState) async throws -> LibraryShelvesInput? { try await load(state) }
}

@MainActor struct AppLibraryStateRecomputeCoordinatorTest {
  private let book = libraryBook()
  private let k = libraryBook("book-1", "Kavita Book")
  private var empty: AppUiState {
    AppUiState(selectedSource: .KAVITA, libraries: [comicsLibrary], hydratedSources: [.KAVITA])
  }
  private func single(_ progress: ItemProgressSummary? = continuing(), hydrated: Bool = true)
    -> AppUiState
  {
    var state = empty
    state.items = [book]
    state.progressByItemId[book.id] = progress
    if !hydrated { state.hydratedSources = [] }
    return state
  }
  private var two: AppUiState {
    AppUiState(
      selectedSource: .KAVITA, libraries: [comicsLibrary, booksLibrary], items: [k, grimmoryBook],
      progressByItemId: [k.id: continuing(), grimmoryBook.id: continuing(0.5, 40)],
      hydratedSources: [.KAVITA, .GRIMMORY])
  }
  private func checkReady(_ state: AppUiState, _ fraction: Float? = nil) throws {
    #expect(state.libraryShelvesState.hasContent)
    #expect(!state.libraryShelvesState.isLoading)
    if let fraction {
      let entry = try persistenceSingle(state.libraryShelvesState.continueReading)
      #expect(entry.progress.fraction == fraction)
    }
  }
  private func root(_ d: LibraryStateDriver, _ progress: ItemProgressSummary = continuing()) throws
  {
    try d.change {
      $0.items = [libraryBook()]
      $0.progressByItemId = [book.id: progress]
    }
  }

  @Test("non library state updates reuse computed library state immediately")
  func nonLibraryStateUpdatesReuseComputedLibraryStateImmediately() throws {
    let d = try LibraryStateDriver(empty)
    let initial = d.state
    try d.change { $0.topLevel = .Settings }
    let state = try persistenceSingle(d.published)
    #expect(state.topLevel == .Settings)
    #expect(sharesCatalogStorage(initial.visibleItems, state.visibleItems))
    #expect(initial.libraryShelvesState == state.libraryShelvesState)
  }
  @Test("initialize restores computed shelves when shelf content exists")
  func initializeRestoresComputedShelvesWhenShelfContentExists() throws {
    let state = try LibraryStateDriver(single()).state
    #expect(state.visibleItems.count == 1)
    try checkReady(state)
  }
  @Test("initialize keeps shelves loading when startup catalog exists without shelf progress")
  func initializeKeepsShelvesLoadingWhenStartupCatalogExistsWithoutShelfProgress() throws {
    let state = try LibraryStateDriver(single(nil, hydrated: false)).state
    #expect(!state.isSelectedSourceHydrated)
    #expect(state.visibleItems.map(\.id) == [book.id])
    #expect(!state.libraryShelvesState.hasContent)
    #expect(state.libraryShelvesState.isLoading)
    #expect(state.shouldShowLibraryShelves)
  }
  @Test("hydrating startup catalog without shelf progress clears shelves loading")
  func hydratingStartupCatalogWithoutShelfProgressClearsShelvesLoading() throws {
    let d = try LibraryStateDriver(single(nil, hydrated: false))
    try d.change { $0.hydratedSources = [.KAVITA] }
    let state = try persistenceSingle(d.published)
    #expect(state.isSelectedSourceHydrated)
    #expect(state.visibleItems.map(\.id) == [book.id])
    #expect(!state.libraryShelvesState.hasContent)
    #expect(!state.libraryShelvesState.isLoading)
    #expect(!state.shouldShowLibraryShelves)
  }
  @Test("library updates publish coherent root presentation before full enrichment")
  func libraryUpdatesPublishCoherentRootPresentationBeforeFullEnrichment() async throws {
    let d = try LibraryStateDriver(empty)
    try root(d)
    #expect(d.published.isEmpty)
    try await d.drain()
    let state = try persistenceSingle(d.published)
    #expect(state.visibleItems.count == 1)
    try checkReady(state)
  }
  @Test("cached startup shelves stay ready while selected source hydration is pending")
  func cachedStartupShelvesStayReadyWhileSelectedSourceHydrationIsPending() async throws {
    let d = try LibraryStateDriver(single(hydrated: false))
    try root(d)
    #expect(d.published.isEmpty)
    try await d.drain()
    let state = try persistenceSingle(d.published)
    #expect(!state.isSelectedSourceHydrated)
    #expect(state.visibleItems.map(\.id) == [book.id])
    try checkReady(state)
    let entry = try persistenceSingle(state.libraryShelvesState.continueReading)
    #expect(entry.item.id == book.id)
  }
  @Test("library updates publish refreshed shelves with refreshed grid")
  func libraryUpdatesPublishRefreshedShelvesWithRefreshedGrid() async throws {
    let d = try LibraryStateDriver(single())
    try d.change { $0.progressByItemId = [book.id: continuing(0.65, 50)] }
    #expect(d.published.isEmpty)
    try await d.drain()
    let state = try persistenceSingle(d.published)
    #expect(state.visibleItems.count == 1)
    try checkReady(state, 0.65)
  }
  @Test("pending Kavita root recomputes publish only latest coherent presentation")
  func pendingKavitaRootRecomputesPublishOnlyLatestCoherentPresentation() async throws {
    let d = try LibraryStateDriver(empty)
    try root(d)
    #expect(d.published.isEmpty)
    try root(d, continuing(0.65, 50))
    #expect(d.published.isEmpty)
    try await d.drain()
    let state = try persistenceSingle(d.published)
    #expect(state.visibleItems.map(\.id) == [book.id])
    try checkReady(state, 0.65)
  }
  @Test("pending Kavita root recompute publishes with eager dispatcher")
  func pendingKavitaRootRecomputePublishesWithEagerDispatcher() async throws {
    let d = try LibraryStateDriver(empty)
    try root(d)
    // The main actor serializes registration with delivery even for an immediately ready worker.
    try await libraryWait { !d.published.isEmpty }
    let state = try persistenceSingle(d.published)
    #expect(state.visibleItems.count == 1)
    try checkReady(state)
  }
  @Test("leaving library cancels pending Kavita root recompute")
  func leavingLibraryCancelsPendingKavitaRootRecompute() async throws {
    let d = try LibraryStateDriver(empty)
    try root(d)
    #expect(d.published.isEmpty)
    try d.change { $0.topLevel = .Settings }
    #expect(d.published.count == 1)
    #expect(d.state.topLevel == .Settings)
    try await d.drain()
    #expect(d.published.count == 1)
    #expect(d.state.topLevel == .Settings)
    #expect(!d.published.contains { $0.topLevel == .Library })
  }
  private func back(_ d: LibraryStateDriver, from fraction: Float) async throws {
    #expect(!d.state.shouldReserveLibraryShelvesSlot)
    #expect(!d.state.libraryShelvesState.hasContent)
    d.published = []
    try d.change {
      $0.selectedSeriesKeys = [:]
      $0.progressByItemId = [book.id: continuing(0.65, 50)]
    }
    let reopened = try persistenceSingle(d.published)
    #expect(reopened.selectedSeriesKeys[.KAVITA] == nil)
    #expect(reopened.shouldReserveLibraryShelvesSlot)
    #expect(reopened.visibleItems.count == 1)
    try checkReady(reopened, fraction)
    try await d.drain()
    #expect(d.published.count == 2)
    #expect(d.state.shouldReserveLibraryShelvesSlot)
    #expect(d.state.visibleItems.count == 1)
    try checkReady(d.state, 0.65)
    #expect(d.state.libraryShelvesState.continueReading.first?.item.id == book.id)
  }
  @Test("returning from series publishes refreshed root shelves with grid")
  func returningFromSeriesPublishesRefreshedRootShelvesWithGrid() async throws {
    let d = try LibraryStateDriver(single())
    try d.change { $0.selectedSeriesKeys = [.KAVITA: "series-1"] }
    try await d.drain()
    try await back(d, from: 0.35)
  }
  @Test("first return from series preserves startup shelves after root identity refresh")
  func firstReturnFromSeriesPreservesStartupShelvesAfterRootIdentityRefresh() async throws {
    let d = try LibraryStateDriver(single())
    try root(d, continuing(0.45, 35))
    #expect(d.published.isEmpty)
    try await d.drain()
    let state = try persistenceSingle(d.published)
    #expect(state.visibleItems.count == 1)
    try checkReady(state)
    try d.change { $0.selectedSeriesKeys = [.KAVITA: "series-1"] }
    try await back(d, from: 0.45)
  }
  @Test func twoQuickFiltersPublishInOrder() async throws {
    var base = single()
    base.items.append(libraryBook("pdf", "Paper", .PDF))
    let d = try LibraryStateDriver(base)
    let first = LibraryFilterState(formats: [.EPUB])
    try d.change { $0.libraryFiltersBySource = [.KAVITA: first] }
    #expect(d.state.visibleItems.map(\.id) == [book.id])
    // Like the sheet, build the next edit from what was just published, without yielding.
    var second = d.state.selectedLibraryFilters
    second.readingStatuses = [.NOT_STARTED]
    try d.change { $0.libraryFiltersBySource = [.KAVITA: second] }
    #expect(d.published.map(\.selectedLibraryFilters) == [first, second])
    #expect(d.state.selectedLibraryFilters.formats == [.EPUB])
    #expect(d.state.visibleItems.isEmpty)
    try await d.drain()
    #expect(d.state.selectedLibraryFilters == second)
    #expect(d.state.visibleItems.isEmpty)
  }

  @Test("library filters do not publish new visible items with loading shelves")
  func libraryFiltersDoNotPublishNewVisibleItemsWithLoadingShelves() async throws {
    var base = single()
    let pdf = libraryBook("pdf-1", "Filtered PDF", .PDF)
    base.items = [libraryBook("book-1", "Shelf Book"), pdf]
    let d = try LibraryStateDriver(base)
    try d.change { $0.libraryFiltersBySource = [.KAVITA: .init(formats: [.PDF])] }
    let first = try persistenceSingle(d.published)
    #expect(first.visibleItems.map(\.id) == [pdf.id])
    try checkReady(first)
    try await d.drain()
    #expect(d.published.count == 2)
    #expect(d.published.allSatisfy { $0.shouldReserveLibraryShelvesSlot })
    #expect(d.published.allSatisfy { $0.libraryShelvesState.hasContent })
    #expect(
      !d.published.contains {
        $0.visibleItems.map(\.id) == [pdf.id] && $0.libraryShelvesState.isLoading
      })
    #expect(!d.state.libraryShelvesState.isLoading)
    #expect(d.state.visibleItems.map(\.id) == [pdf.id])
  }
  @Test("search browse keeps shelves deferred even after full recompute")
  func searchBrowseKeepsShelvesDeferredEvenAfterFullRecompute() async throws {
    let d = try LibraryStateDriver(empty)
    try d.change {
      $0.items = [libraryBook("book-1", "Book One")]
      $0.progressByItemId = [book.id: continuing()]
      $0.librarySearchQueriesBySource = [.KAVITA: "book"]
    }
    #expect(d.published.count == 1)
    #expect(d.state.visibleItems.count == 1)
    try await d.drain()
    #expect(d.published.count == 2)
    #expect(d.published.allSatisfy { !$0.shouldReserveLibraryShelvesSlot })
    #expect(d.published.allSatisfy { !$0.libraryShelvesState.hasContent })
    #expect(!d.published.contains { $0.libraryShelvesState.isLoading })
  }
  @Test("seedColdStartShelves publishes DB-sourced shelves before the catalog hydrates")
  func seedColdStartShelvesPublishesDBSourcedShelvesBeforeTheCatalogHydrates() async throws {
    let item = ReadableItem(
      id: "kavita:item:1", sourceType: .KAVITA, libraryId: "lib", title: "A Book", format: .EPUB)
    let input = LibraryShelvesInput(
      selectedSource: .KAVITA, items: [item], progressByItemId: [item.id: continuing(0.5, 100)])
    var base = empty
    base.hydratedSources = []
    let d = try LibraryStateDriver(
      base, resolver: TestShelfResolver { $0.selectedSource == .KAVITA ? input : nil })
    d.coordinator.seedColdStartShelves(scope: d.scope, publishState: d.publish)
    try await d.drain()
    #expect(!d.published.isEmpty)
    #expect(d.state.libraryShelvesState.hasContent)
    #expect(d.state.libraryShelvesState.continueReading.map(\.item.id) == [item.id])
  }
  @Test("switching servers shows each server's last presentation at once")
  func switchingServersShowsEachServersLastPresentationAtOnce() async throws {
    let d = try LibraryStateDriver(two)
    let initial = d.state
    try d.change { $0.selectedSource = .GRIMMORY }
    try await d.drain()
    let g = d.state
    #expect(g.visibleItems.map(\.id) == [grimmoryBook.id])
    d.published = []
    try d.change { $0.selectedSource = .KAVITA }
    #expect(d.published.count == 1)
    #expect(d.state.selectedSource == .KAVITA)
    #expect(sharesCatalogStorage(initial.visibleItems, d.state.visibleItems))
    try checkReady(d.state)
    #expect(d.state.libraryShelvesState.continueReading.map(\.item.id) == [k.id])
    try await d.drain()
    #expect(d.published.count == 2)
    #expect(d.state.visibleItems.map(\.id) == [k.id])
    #expect(d.state.libraryShelvesState.continueReading.map(\.item.id) == [k.id])
    d.published = []
    try d.change { $0.selectedSource = .GRIMMORY }
    #expect(d.published.count == 1)
    #expect(sharesCatalogStorage(g.visibleItems, d.state.visibleItems))
    #expect(
      sharesCatalogStorage(
        g.libraryShelvesState.continueReading, d.state.libraryShelvesState.continueReading))
    try d.change { $0.libraryScrollToTopRequest += 1 }
    #expect(d.published.count == 2)
    #expect(sharesCatalogStorage(g.visibleItems, d.state.visibleItems))
    try await d.drain()
    #expect(d.published.count == 3)
    #expect(d.state.selectedSource == .GRIMMORY)
    #expect(d.state.visibleItems.map(\.id) == [grimmoryBook.id])
    #expect(d.state.libraryShelvesState.continueReading.map(\.item.id) == [grimmoryBook.id])
  }
  @Test("closing the reader shows the library at once") func closingTheReaderShowsTheLibraryAtOnce()
    async throws
  {
    let d = try LibraryStateDriver(two)
    let initial = d.state
    try d.change {
      $0.selectedItemId = k.id
      $0.activeReader = .EPUB
    }
    try d.change { $0.progressByItemId[k.id] = continuing(0.8, 90) }
    try await d.drain()
    d.published = []
    try d.change {
      $0.selectedItemId = nil
      $0.activeReader = nil
    }
    #expect(d.published.count == 1)
    #expect(d.state.activeReader == nil)
    #expect(sharesCatalogStorage(initial.visibleItems, d.state.visibleItems))
    try checkReady(d.state, 0.35)
    try await d.drain()
    #expect(d.published.count == 2)
    try checkReady(d.state, 0.8)
  }
  @Test("a last presentation showing a book no longer in the catalog waits for the recompute")
  func aLastPresentationShowingABookNoLongerInTheCatalogWaitsForTheRecompute() async throws {
    let d = try LibraryStateDriver(two)
    try d.change { $0.selectedSource = .GRIMMORY }
    try await d.drain()
    d.published = []
    let other = libraryBook("book-2", "Other Book")
    try d.change {
      $0.selectedSource = .KAVITA
      $0.items = [other, grimmoryBook]
      $0.progressByItemId = [other.id: continuing(0.2, 70), grimmoryBook.id: continuing(0.5, 40)]
    }
    #expect(d.published.isEmpty)
    try await d.drain()
    #expect(d.published.count == 1)
    #expect(d.state.visibleItems.map(\.id) == [other.id])
    #expect(d.state.libraryShelvesState.continueReading.map(\.item.id) == [other.id])
  }
  @Test("a quick recompute keeps the view's download badges until the full one lands")
  func aQuickRecomputeKeepsTheViewsDownloadBadgesUntilTheFullOneLands() async throws {
    let pdf = libraryBook("pdf-1", "Paper", .PDF)
    var base = empty
    base.items = [libraryBook("book-1", "Book"), pdf]
    let d = try LibraryStateDriver(base)
    #expect(!d.state.libraryHasAllBadges)
    try d.change { $0.downloadingRemoteItemIds = [pdf.id] }
    try await d.drain()
    let full = d.state
    #expect(full.libraryHasAllBadges)
    #expect(full.remoteDownloadActionAvailability.activeDownloadingItemIds == [pdf.id])
    try d.change { $0.libraryFiltersBySource = [.KAVITA: .init(formats: [.PDF])] }
    #expect(d.state.visibleItems.map(\.id) == [pdf.id])
    #expect(d.state.libraryHasAllBadges)
    #expect(d.state.remoteDownloadActionAvailability == full.remoteDownloadActionAvailability)
    try await d.drain()
  }
}
