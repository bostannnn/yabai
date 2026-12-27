import AppGrimmory
import AppKavita
import CoreModel
import DataGrimmory
import DataKavita
import DataRepository
import FeatureLibrary
import FeatureReaderComics
import FeatureReaderCore
import FeatureSettings
import Foundation
import Testing
@testable import AppCore
@testable import CoreCommon

@MainActor struct AppViewModelLibraryTest {
  private let graph = AppViewModelTestSupport()

  // State can already have the expected value before a refresh or a repeated
  // command. Drain only the finite work launched by this action.
  private func performAndWait(
    sourceLocation: SourceLocation = #_sourceLocation, _ action: () throws -> Void
  ) async throws {
    let finished = try SelectionCompletion.track(action)
    try await waitForUiState(sourceLocation: sourceLocation) { finished.value }
  }

  @Test("refresh progress rebuilds summaries from stored progress")
  func storedProgress() async throws {
    defer { graph.clearViewModel() }
    let book = sampleItem(id: "epub-1", title: "Left Hand", format: .EPUB)
    let comic = sampleItem(id: "cbz-1", title: "Akira", format: .CBZ)
    let progress = FakeComicReaderProgressStore()
    progress.savePage(item: comic, pageIndex: 3, pageCount: 12)
    let sessions = FakeReaderSessionStore()
    sessions.saveProgress(item: book, locator: .init(locatorType: .PAGE, page: 1), pageCount: 4)
    sessions.saveProgress(item: comic, locator: .init(locatorType: .PAGE, page: 3), pageCount: 12)
    let model = try graph.createViewModel(
      sampleItems: [book], importedRepository: .init(importedItems: [comic], pageCounts: [comic.id: 12]),
      pageSource: FakeComicPageSource(pageCounts: [book.id: 4]), progressStore: progress, readerSessionStore: sessions)
    try await performAndWait { model.refreshProgress() }
    #expect(model.uiState.progressByItemId[book.id]?.label == "Resume on page 2 of 4")
    #expect(model.uiState.progressByItemId[comic.id]?.label == "Resume on page 4 of 12")
  }

  @Test("refresh progress uses session page count for epub page locator")
  func sessionPageCount() async throws {
    defer { graph.clearViewModel() }
    let book = sampleItem(id: "epub-1", title: "Left Hand", format: .EPUB)
    let sessions = FakeReaderSessionStore()
    sessions.seedProgress(.init(itemId: book.id, locatorType: .PAGE, page: 2, syncState: .CLEAN))
    sessions.seedSession(.init(itemId: book.id, pageCount: 10))
    let model = try graph.createViewModel(
      sampleItems: [book], pageSource: FakeComicPageSource(), readerSessionStore: sessions)
    try await performAndWait { model.refreshProgress() }
    #expect(model.uiState.progressByItemId[book.id]?.label == "Resume on page 3 of 10")
  }

  @Test("refresh progress shows percent summary from generic reader session store")
  func percentSummary() async throws {
    defer { graph.clearViewModel() }
    let book = sampleItem(id: "epub-2", title: "Dune", format: .EPUB)
    let sessions = FakeReaderSessionStore()
    sessions.seedProgress(.init(itemId: book.id, locatorType: .PERCENT, percent: 0.42, syncState: .CLEAN))
    let model = try graph.createViewModel(sampleItems: [book], readerSessionStore: sessions)
    try await performAndWait { model.refreshProgress() }
    #expect(model.uiState.progressByItemId[book.id]?.label == "Resume at 42%")
  }

  @Test("refresh progress keeps epub page count for percent progress")
  func percentPageCount() async throws {
    defer { graph.clearViewModel() }
    let book = sampleItem(id: "epub-3", title: "Hyperion", format: .EPUB)
    let sessions = FakeReaderSessionStore()
    sessions.seedProgress(.init(itemId: book.id, locatorType: .PERCENT, percent: 0.42, syncState: .CLEAN))
    sessions.seedSession(.init(itemId: book.id, pageCount: 19))
    let model = try graph.createViewModel(sampleItems: [book], readerSessionStore: sessions)
    try await performAndWait { model.refreshProgress() }
    #expect(model.uiState.progressByItemId[book.id]?.pageCount == 19)
  }

  @Test("repository flow updates refresh ui state")
  func repositoryUpdates() async throws {
    defer { graph.clearViewModel() }
    let items = FakeReadableItemRepository()
    let libraries = FakeLibraryRepository()
    let model = try graph.createViewModel(libraryRepository: libraries, readableItemRepository: items)
    let library = Library(id: SourceType.GRIMMORY.remoteLibraryId("g-books"), sourceType: .GRIMMORY,
                          title: "Books", remoteId: "g-books")
    let item = sampleItem(id: "epub-live", title: "Live Catalog Item", format: .EPUB,
                          description: "Added through repository flow.").copy {
      $0.id = SourceType.GRIMMORY.remoteItemId("epub-live")
      $0.sourceType = .GRIMMORY
      $0.libraryId = library.id
      $0.remoteId = "epub-live"
    }
    libraries.emitLibraries([library])
    items.emitItems([item])
    try await waitForUiState { !model.uiState.items.isEmpty && model.uiState.libraries == [library] }
    #expect(model.uiState.libraries == [library])
    #expect(model.uiState.items == [item])
  }

  @Test("library filters combine groups with and and values with or")
  func combineFilters() async throws {
    defer { graph.clearViewModel() }
    let akira = sampleItem(id: "akira-1", title: "Akira 1", format: .CBZ, isLocalImport: true).copy {
      $0.comicMetadata = .init(series: "Akira")
    }
    let dune = sampleItem(id: "dune", title: "Dune", format: .EPUB, isLocalImport: true).copy {
      $0.bookMetadata = .init(author: "Frank Herbert")
    }
    let leftHand = sampleItem(
      id: "left-hand", title: "The Left Hand of Darkness", format: .EPUB, isLocalImport: true
    ).copy { $0.bookMetadata = .init(author: "Ursula K. Le Guin") }
    let model = try graph.createViewModel(importedRepository: .init(importedItems: [akira, dune, leftHand]))
    model.onSourceSelected(.LOCAL)
    model.onLibraryFiltersChanged(.init(formats: [.EPUB], authors: ["Frank Herbert", "Ursula K. Le Guin"]))
    try await waitForUiState { model.uiState.visibleItems == [dune, leftHand] }
    #expect(model.uiState.visibleItems == [dune, leftHand])

    try await performAndWait { model.onLibraryFiltersChanged(.init(formats: [.EPUB], authors: ["Frank Herbert"])) }
    #expect(model.uiState.visibleItems == [dune])
    #expect(model.uiState.selectedLibraryFilterFacets.formats == [.EPUB])
    #expect(model.uiState.selectedLibraryFilterFacets.authors == ["Frank Herbert", "Ursula K. Le Guin"])
    #expect(model.uiState.selectedLibraryFilterFacets.series == [])
  }

  @Test("library filters are scoped per source")
  func sourceFilters() async throws {
    defer { graph.clearViewModel() }
    let comic = sampleItem(id: "remote-comic", title: "Remote Comic", format: .CBZ)
    let book = sampleItem(id: "local-book", title: "Local Book", format: .EPUB, isLocalImport: true)
    let model = try graph.createViewModel(sampleItems: [comic], importedRepository: .init(importedItems: [book]))
    try await performAndWait { model.onLibraryFiltersChanged(.init(formats: [.EPUB])) }
    #expect(model.uiState.visibleItems.isEmpty)
    model.onSourceSelected(.LOCAL)
    try await waitForUiState { model.uiState.visibleItems == [book] }
    #expect(model.uiState.visibleItems == [book])
    #expect(model.uiState.selectedLibraryFilters.isEmpty)
  }

  @Test("hiding a filter panel clears that panels active filters")
  func hidePanel() throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(id: "earthsea", title: "A Wizard of Earthsea", format: .EPUB).copy {
      $0.sourceType = .GRIMMORY
      $0.libraryId = SourceType.GRIMMORY.remoteLibraryId("books")
      $0.remoteId = "earthsea"
      $0.bookMetadata = .init(author: "Ursula K. Le Guin", seriesName: "Earthsea", tags: ["Wizard School"])
    }
    let model = try graph.createViewModel(sampleItems: [item])
    model.onSourceSelected(.GRIMMORY)
    model.onLibraryFiltersChanged(.init(series: ["Earthsea"], tags: ["Wizard School"]))
    model.onLibraryFilterPanelsChanged(.GRIMMORY, panels: [.Format, .Author, .Series])
    #expect(model.uiState.selectedLibraryFilters == LibraryFilterState(series: ["Earthsea"]))
    #expect(model.uiState.selectedLibraryFilterPanels.contains(.Series))
    #expect(!model.uiState.selectedLibraryFilterPanels.contains(.Tag))
  }

  @Test("library filter narrows kavita items by selected remote library")
  func remoteLibraryFilter() async throws {
    defer { graph.clearViewModel() }
    let comics = SourceType.KAVITA.remoteLibraryId("k-comics")
    let manga = SourceType.KAVITA.remoteLibraryId("k-manga")
    let saga = sampleItem(id: "comics-1", title: "Saga 001", format: .CBZ).copy {
      $0.libraryId = comics
      $0.remoteFileType = "series-1"
      $0.comicMetadata = .init(series: "Saga", issueTitle: "Issue 1")
    }
    let berserk = sampleItem(id: "manga-1", title: "Berserk 001", format: .CBZ).copy {
      $0.libraryId = manga
      $0.remoteFileType = "series-2"
      $0.comicMetadata = .init(series: "Berserk", issueTitle: "Episode 1")
    }
    let model = try graph.createViewModel(sampleItems: [saga, berserk], libraryRepository: .init(libraries: [
      .init(id: comics, sourceType: .KAVITA, title: "Comics", remoteId: "k-comics"),
      .init(id: manga, sourceType: .KAVITA, title: "Manga", remoteId: "k-manga")
    ]))
    #expect(model.uiState.selectedLibraryFilterFacets.libraries == [comics, manga])
    model.onLibraryFiltersChanged(.init(libraries: [manga]))
    try await waitForUiState { model.uiState.visibleItems.count == 1 }
    #expect(model.uiState.visibleItems.count == 1)
    #expect(model.uiState.visibleItems.only?.title == "Berserk")
  }

  @Test("library search matches item metadata and is scoped per source")
  func metadataSearch() async throws {
    defer { graph.clearViewModel() }
    let comic = sampleItem(id: "remote-comic", title: "Remote Comic", format: .CBZ).copy {
      $0.comicMetadata = .init(series: "Akira")
    }
    let russian = sampleItem(id: "russian-book", title: "Некрополи Петербурга", format: .EPUB).copy {
      $0.bookMetadata = .init(author: "Маргарита Николаева")
    }
    let local = sampleItem(id: "local-book", title: "Local Book", format: .EPUB, isLocalImport: true).copy {
      $0.bookMetadata = .init(author: "Ursula K. Le Guin")
    }
    let model = try graph.createViewModel(sampleItems: [comic, russian], importedRepository: .init(importedItems: [local]))
    model.onLibrarySearchQueryChanged("akira")
    try await waitForUiState { model.uiState.visibleItems.count == 1 }
    #expect(model.uiState.visibleItems.count == 1)
    let series = try #require(model.uiState.visibleItems.only)
    #expect(series.sourceType == .KAVITA && series.isSeriesContainer())
    #expect(series.title == "Akira")
    model.onLibrarySearchQueryChanged("петербурга")
    try await waitForUiState { model.uiState.visibleItems == [russian] }
    #expect(model.uiState.visibleItems == [russian])
    try await performAndWait { model.onLibrarySearchQueryChanged("МАРГАРИТА") }
    #expect(model.uiState.visibleItems == [russian])
    model.onSourceSelected(.LOCAL)
    try await waitForUiState { model.uiState.visibleItems == [local] }
    #expect(model.uiState.visibleItems == [local])
    #expect(model.uiState.selectedLibrarySearchQuery == "")
    try await performAndWait { model.onLibrarySearchQueryChanged("le guin") }
    #expect(model.uiState.visibleItems == [local])
  }

  @Test("library browse preferences restore persisted filters and sort per source")
  func restoreBrowse() async throws {
    defer { graph.clearViewModel() }
    let book = sampleItem(id: "local-book", title: "A Wizard of Earthsea", format: .EPUB, isLocalImport: true).copy {
      $0.bookMetadata = .init(author: "Ursula K. Le Guin")
    }
    let comic = sampleItem(id: "local-comic", title: "Akira 001", format: .CBZ, isLocalImport: true)
    let store = FakeLibraryBrowsePreferencesStore(initialPreferences: .init(
      filtersBySource: [.LOCAL: .init(formats: [.EPUB])], sortsBySource: [.LOCAL: .TITLE], gridCellSizeDp: 140))
    let model = try graph.createViewModel(
      importedRepository: .init(importedItems: [comic, book]), libraryBrowsePreferencesStore: store)
    model.onSourceSelected(.LOCAL)
    try await waitForUiState { model.uiState.visibleItems == [book] }
    #expect(model.uiState.selectedLibrarySortMode == .TITLE)
    #expect(model.uiState.selectedLibraryFilters.formats == [.EPUB])
    #expect(model.uiState.libraryGridCellSizeDp == 140)
    #expect(model.uiState.visibleItems == [book])
  }

  @Test("library browse changes persist into preferences store")
  func persistBrowse() async throws {
    defer { graph.clearViewModel() }
    let book = sampleItem(id: "local-book", title: "A Wizard of Earthsea", format: .EPUB, isLocalImport: true)
    let store = FakeLibraryBrowsePreferencesStore()
    let model = try graph.createViewModel(
      importedRepository: .init(importedItems: [book]), libraryBrowsePreferencesStore: store)
    model.onSourceSelected(.LOCAL)
    model.onLibraryFiltersChanged(.init(formats: [.EPUB], authors: ["Ursula K. Le Guin"]))
    model.onLibrarySortModeChanged(.TITLE)
    model.onLibraryGridCellSizeChanged(140)
    try await waitForUiState { store.preferencesFlow.value.gridCellSizeDp == 140 }
    let saved = store.preferencesFlow.value
    #expect(saved.filtersBySource[.LOCAL] == LibraryFilterState(formats: [.EPUB], authors: ["Ursula K. Le Guin"]))
    #expect(saved.sortsBySource[.LOCAL] == .TITLE)
    #expect(saved.gridCellSizeDp == 140)
    #expect(model.uiState.libraryGridCellSizeDp == 140)
  }

  @Test("library sort modes order filtered visible items")
  func sortModes() async throws {
    defer { graph.clearViewModel() }
    let neuromancer = sampleItem(id: "neuromancer", title: "Neuromancer", format: .EPUB, isLocalImport: true).copy {
      $0.addedAtEpochMillis = 100
      $0.bookMetadata = .init(author: "William Gibson")
    }
    let leftHand = sampleItem(
      id: "left-hand", title: "The Left Hand of Darkness", format: .EPUB, isLocalImport: true
    ).copy {
      $0.addedAtEpochMillis = 300
      $0.bookMetadata = .init(author: "Ursula K. Le Guin")
    }
    let akira = sampleItem(id: "akira", title: "Akira 001", format: .CBZ, isLocalImport: true).copy {
      $0.addedAtEpochMillis = 200
      $0.comicMetadata = .init(series: "Akira", issueTitle: "The Bike Chase")
    }
    let sessions = FakeReaderSessionStore()
    sessions.seedProgress(.init(itemId: leftHand.id, locatorType: .PERCENT, percent: 0.2, updatedAtEpochMillis: 1_000))
    sessions.seedProgress(.init(itemId: akira.id, locatorType: .PERCENT, percent: 0.4, updatedAtEpochMillis: 3_000))
    let model = try graph.createViewModel(
      importedRepository: .init(importedItems: [neuromancer, leftHand, akira]), readerSessionStore: sessions)
    model.onSourceSelected(.LOCAL)
    try await waitForUiState { model.uiState.visibleItems.count == 3 }
    #expect(model.uiState.selectedLibrarySortMode == .LAST_READ)
    #expect(model.uiState.visibleItems == [akira, leftHand, neuromancer])
    model.onLibrarySortModeChanged(.LAST_READ)
    #expect(model.uiState.visibleItems == [leftHand, akira, neuromancer])
    model.onLibrarySortModeChanged(.DATE_ADDED)
    #expect(model.uiState.visibleItems == [leftHand, akira, neuromancer])
    model.onLibrarySortModeChanged(.AUTHOR)
    #expect(model.uiState.visibleItems == [akira, neuromancer, leftHand])
    model.onLibrarySortModeChanged(.TITLE)
    #expect(model.uiState.visibleItems == [akira, neuromancer, leftHand])
    model.onLibrarySortModeChanged(.SERIES)
    #expect(model.uiState.visibleItems == [akira, neuromancer, leftHand])
  }

  @Test("changing library sort resets saved scroll for the selected sort context")
  func sortScrollReset() throws {
    defer { graph.clearViewModel() }
    let first = sampleItem(id: "first", title: "First", format: .EPUB, isLocalImport: true).copy {
      $0.addedAtEpochMillis = 100
    }
    let second = sampleItem(id: "second", title: "Second", format: .EPUB, isLocalImport: true).copy {
      $0.addedAtEpochMillis = 200
    }
    let model = try graph.createViewModel(importedRepository: .init(importedItems: [first, second]))
    model.onSourceSelected(.LOCAL)
    model.onLibrarySortModeChanged(.DATE_ADDED)
    let dateKey = model.uiState.libraryBrowseContextKey
    let firstRequest = model.uiState.libraryScrollToTopRequest
    model.onLibraryScrollPositionChanged(dateKey, position: .init(index: 9, offset: 24))
    model.onLibrarySortModeChanged(.TITLE)
    model.onLibrarySortModeChanged(.DATE_ADDED)
    #expect(model.uiState.libraryBrowseContextKey == dateKey)
    #expect(model.uiState.libraryScrollToTopRequest > firstRequest)
    #expect(model.libraryScrollPositionFor(dateKey) == LibraryScrollPosition())
    #expect(model.uiState.visibleItems == [second, first])
  }

  private func openSeriesAndWait(_ series: ReadableItem, in model: AppViewModel) async throws {
    // Let startup replace the catalog before the tap so it cannot supersede the
    // tap's recompute. The quick issue list alone does not mean it committed.
    let initialItems = model.uiState.itemsIdentity
    try await waitForUiState {
      model.uiState.itemsIdentity !== initialItems && !model.uiState.isRemoteItemLocalStateRefreshing
    }
    try await performAndWait { model.onItemSelected(series) }
  }

  @Test("kavita comics are grouped by series on top level and open issue list on tap")
  func groupAndOpenSeries() async throws {
    defer { graph.clearViewModel() }
    let issues = [akiraIssue(1), akiraIssue(2)]
    let model = try graph.createViewModel(sampleItems: issues)
    #expect(model.uiState.visibleItems.count == 1)
    let series = try #require(model.uiState.visibleItems.only)
    #expect(series.sourceType == .KAVITA && series.isSeriesContainer())
    #expect(series.title == "Akira")
    #expect(model.uiState.activeReader == nil)
    try await openSeriesAndWait(series, in: model)
    #expect(model.uiState.selectedSeriesTitle(sourceType: .KAVITA) == "Akira")
    #expect(model.uiState.visibleItems == issues)
    #expect(model.uiState.activeReader == nil)
    try await model.onBackPressed()
    #expect(model.uiState.visibleItems.count == 1)
    let root = try #require(model.uiState.visibleItems.only)
    #expect(root.sourceType == .KAVITA && root.isSeriesContainer())
  }

  @Test("reader next request opens next unread issue in same series")
  func nextUnread() async throws {
    defer { graph.clearViewModel() }
    let first = akiraIssue(1).copy { $0.comicMetadata?.issueNumber = "1" }
    let second = akiraIssue(2).copy { $0.comicMetadata?.issueNumber = "2" }
    let model = try graph.createViewModel(sampleItems: [second, first])
    model.onItemSelected(first)
    model.onReaderNextRequested()
    try await waitForUiState { model.uiState.selectedItemId == second.id }
    #expect(model.uiState.selectedItemId == second.id)
    #expect(model.uiState.activeReader == .CBZ)
    #expect(model.uiState.selectedReaderOpenMode == .StartFromBeginning)
  }

  @Test("library scroll positions are kept per browse context when entering and leaving kavita series")
  func seriesScroll() async throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel(sampleItems: [akiraIssue(1), akiraIssue(2)])
    let root = model.uiState.libraryBrowseContextKey
    let series = try #require(model.uiState.visibleItems.only)
    model.onLibraryScrollPositionChanged(root, position: .init(index: 9, offset: 24))
    try await openSeriesAndWait(series, in: model)
    let key = model.uiState.libraryBrowseContextKey
    #expect(key.utf16.starts(with: "kavita:series:".utf16))
    #expect(key != root)
    #expect(model.libraryScrollPositionFor(root) == LibraryScrollPosition(index: 9, offset: 24))
    #expect(model.libraryScrollPositionFor(key) == LibraryScrollPosition())
    model.onLibraryScrollPositionChanged(key, position: .init(index: 1, offset: 12))
    try await model.onBackPressed()
    #expect(model.uiState.libraryBrowseContextKey == root)
    #expect(model.libraryScrollPositionFor(root) == LibraryScrollPosition(index: 9, offset: 24))
    #expect(model.libraryScrollPositionFor(key) == LibraryScrollPosition(index: 1, offset: 12))
  }

  @Test("a search in a series leaves the root where it was")
  func searchInSeries() async throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel(sampleItems: [akiraIssue(1), akiraIssue(2)])
    let root = model.uiState.libraryBrowseContextKey
    let series = try #require(model.uiState.visibleItems.only)
    model.onLibraryScrollPositionChanged(root, position: .init(index: 9, offset: 24))
    model.onItemSelected(series)
    model.onLibrarySearchQueryChanged("issue 2")
    try await model.onBackPressed()
    try await waitForUiState { !model.uiState.isSeriesBrowseActive && model.uiState.selectedLibrarySearchQuery.isEmpty }
    #expect(model.uiState.libraryBrowseContextKey == root)
    #expect(model.libraryScrollPositionFor(root) == LibraryScrollPosition(index: 9, offset: 24))
  }

  @Test("library scroll position cache evicts oldest contexts")
  func evictScroll() throws {
    defer { graph.clearViewModel() }
    let model = try graph.createViewModel()
    for index in 0..<65 {
      model.onLibraryScrollPositionChanged("context-\(index)", position: .init(index: index, offset: index))
    }
    #expect(model.libraryScrollPositionFor("context-0") == LibraryScrollPosition())
    #expect(model.libraryScrollPositionFor("context-64") == LibraryScrollPosition(index: 64, offset: 64))
  }

  @Test("browse context key distinguishes delimiter heavy filter values")
  func delimiterKeys() async throws {
    defer { graph.clearViewModel() }
    let first = try graph.createViewModel()
    first.onLibraryFiltersChanged(.init(authors: ["A,B", "C"]))
    let second = try graph.createViewModel()
    second.onLibraryFiltersChanged(.init(authors: ["A", "B,C"]))
    try await waitForUiState {
      first.uiState.selectedLibraryFilters.authors.count == 2 && second.uiState.selectedLibraryFilters.authors.count == 2
    }
    #expect(first.uiState.libraryBrowseContextKey != second.uiState.libraryBrowseContextKey)
  }

  private let firstIssue = akiraIssue(1).copy { $0.pageCount = 10 }
  private let secondIssue = akiraIssue(2).copy { $0.pageCount = 10 }

  @Test("kavita root series does not synthesize aggregate progress unless every issue is finished")
  func incompleteSeries() throws {
    defer { graph.clearViewModel() }
    let sessions = FakeReaderSessionStore()
    sessions.saveProgress(item: firstIssue, locator: .init(locatorType: .PAGE, page: 9),
                          isFinished: true, pageCount: 10, updatedAtEpochMillis: 1_000)
    let model = try graph.createViewModel(sampleItems: [firstIssue, secondIssue], readerSessionStore: sessions)
    let series = try #require(model.uiState.visibleItems.only)
    let progress = model.uiState.displayProgressByItemId[series.id]
    #expect(series.sourceType == .KAVITA && series.isSeriesContainer())
    #expect(progress == nil)
  }

  @Test("kavita root series exposes completed progress when every issue is finished")
  func completeSeries() throws {
    defer { graph.clearViewModel() }
    let sessions = FakeReaderSessionStore()
    let issues = [firstIssue, secondIssue]
    for (index, issue) in issues.enumerated() {
      sessions.saveProgress(item: issue, locator: .init(locatorType: .PAGE, page: 9),
                            isFinished: true, pageCount: 10, updatedAtEpochMillis: 1_000 + Int64(index))
    }
    let model = try graph.createViewModel(sampleItems: issues, readerSessionStore: sessions)
    let series = try #require(model.uiState.visibleItems.only)
    let progress = model.uiState.displayProgressByItemId[series.id]
    #expect(series.sourceType == .KAVITA && series.isSeriesContainer())
    #expect(progress?.isFinished == true)
    #expect(progress?.fraction == 1)
    #expect(progress?.lastReadAtEpochMillis == 1_001)
  }

  @Test("kavita root series omits display progress from issue activity")
  func issueActivity() throws {
    defer { graph.clearViewModel() }
    let sessions = FakeReaderSessionStore()
    sessions.saveProgress(item: firstIssue, locator: .init(locatorType: .PAGE, page: 3),
                          pageCount: 10, updatedAtEpochMillis: 1_000)
    sessions.saveProgress(item: secondIssue, locator: .init(locatorType: .PAGE, page: 9),
                          isFinished: true, pageCount: 10, updatedAtEpochMillis: 2_000)
    let model = try graph.createViewModel(sampleItems: [firstIssue, secondIssue], readerSessionStore: sessions)
    let series = try #require(model.uiState.visibleItems.only)
    let progress = model.uiState.displayProgressByItemId[series.id]
    #expect(series.sourceType == .KAVITA && series.isSeriesContainer())
    #expect(progress == nil)
  }

  @Test("theme mode selection updates ui state")
  func darkTheme() async throws {
    defer { graph.clearViewModel() }
    let store = FakeSettingsPreferencesStore()
    let model = try graph.createViewModel(settingsPreferencesStore: store)
    model.onThemeModeSelected(.dark)
    try await waitForUiState { store.preferencesFlow.value.themeMode == .dark && model.uiState.themeMode == .dark }
    #expect(model.uiState.themeMode == .dark)
    #expect(store.preferencesFlow.value.themeMode == .dark)
  }

  @Test("selected source hydration reflects remote catalog readiness")
  func sourceHydration() async throws {
    defer { graph.clearViewModel() }
    let readiness = FakeRemoteCatalogReadiness(initialHydrated: false, hydrateOnBootstrap: false)
    let model = try graph.createViewModel(remoteCatalogReadiness: readiness)
    model.onSourceSelected(.GRIMMORY)
    try await waitForUiState { model.uiState.selectedSource == .GRIMMORY }
    #expect(!model.uiState.isSelectedSourceHydrated)
    readiness.emit(true)
    try await waitForUiState { model.uiState.isSelectedSourceHydrated }
    #expect(model.uiState.isSelectedSourceHydrated)
  }

  private let comicsLibrary = Library(
    id: SourceType.KAVITA.remoteLibraryId("comics"), sourceType: .KAVITA, title: "Comics",
    remoteId: "comics", contentType: .COMICS)

  private func kavitaStore(backup: String? = nil, apiKey: String? = "saved-api-key") -> FakeKavitaCredentialStore {
    FakeKavitaCredentialStore(.init(
      displayName: "Home Kavita", baseUrl: "https://kavita.example", backupBaseUrl: backup, username: "reader",
      accessToken: "saved-access-token", refreshToken: "saved-refresh-token", apiKey: apiKey))
  }

  // A server task can return before the library publishes the new connection.
  private func waitForServer(
    _ model: AppViewModel, _ source: SourceType, sourceLocation: SourceLocation = #_sourceLocation,
    _ action: () throws -> Void
  ) async throws {
    let finished = try SelectionCompletion.track(action)
    try await waitForUiState(sourceLocation: sourceLocation) {
      let connection = model.uiState.connection(source)
      return finished.value && !connection.isConnecting && connection.message != nil
    }
  }

  private func enterCredentials(_ model: AppViewModel, _ source: SourceType, name: String, url: String) throws {
    try model.onServerDisplayNameChanged(source, displayName: name)
    try model.onServerBaseUrlChanged(source, baseUrl: url)
    try model.onServerUsernameChanged(source, username: "reader")
    try model.onServerPasswordChanged(source, password: "secret")
  }

  @Test("connect kavita authenticates quickly and waits for explicit sync")
  func connectKavita() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(connectionResult: .init(
      libraryCount: 2, libraries: [comicsLibrary],
      session: .init(accessToken: "access-token", refreshToken: "refresh-token", apiKey: "api-key")))
    let store = FakeKavitaCredentialStore()
    let model = try graph.createViewModel(kavitaCatalogSyncer: syncer, kavitaCredentialStore: store)
    try enterCredentials(model, .KAVITA, name: "Home Kavita", url: "https://kavita.example/")
    try await waitForServer(model, .KAVITA) { try model.connectServer(.KAVITA) }
    try await waitForUiState { !model.uiState.connection(.KAVITA).availableLibraries.isEmpty }
    let connection = model.uiState.connection(.KAVITA)
    #expect(syncer.lastConnectRequest?.displayName == "Home Kavita")
    #expect(syncer.lastConnectRequest?.baseUrl == "https://kavita.example")
    #expect(syncer.lastConnectRequest?.username == "reader")
    #expect(syncer.lastConnectRequest?.password == "secret")
    #expect(syncer.lastSyncRequest == nil)
    #expect(store.sessionFlow.value?.accessToken == "access-token")
    #expect(store.sessionFlow.value?.refreshToken == "refresh-token")
    #expect(store.sessionFlow.value?.apiKey == "api-key")
    #expect(model.uiState.topLevel == .Library)
    #expect(connection.message == "Connected to Kavita. Tap Sync now to get your library.")
    #expect(connection.hasStoredSession)
    #expect(!connection.isError)
    #expect(connection.password == "")
    #expect(connection.availableLibraries.count == 1)
  }

  @Test("connect kavita with stored session reuses saved credentials for quick connect")
  func reconnectKavita() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(result: .init(
      libraryCount: 2, itemCount: 12, supportedFormatCounts: [.CBZ: 12]))
    let model = try graph.createViewModel(kavitaCatalogSyncer: syncer, kavitaCredentialStore: kavitaStore())
    try await waitForUiState { model.uiState.connection(.KAVITA).hasStoredSession }
    try await waitForServer(model, .KAVITA) { try model.connectServer(.KAVITA) }
    #expect(syncer.lastSyncRequest == nil)
    #expect(syncer.lastConnectRequest?.password == nil)
    #expect(syncer.lastConnectRequest?.accessToken == "saved-access-token")
    #expect(syncer.lastConnectRequest?.refreshToken == "saved-refresh-token")
    #expect(syncer.lastConnectRequest?.apiKey == "saved-api-key")
    #expect(model.uiState.connection(.KAVITA).message == "Connected to Kavita. Tap Sync now to get your library.")
  }

  @Test("connect kavita with edited backup url uses saved session on connect path")
  func changeBackup() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(connectionResult: .init(libraryCount: 1))
    let model = try graph.createViewModel(
      kavitaCatalogSyncer: syncer, kavitaCredentialStore: kavitaStore(backup: "https://tailscale-old.example"))
    try await waitForUiState { model.uiState.connection(.KAVITA).hasStoredSession }
    try model.onServerBackupBaseUrlChanged(.KAVITA, backupBaseUrl: "https://tailscale-new.example")
    try await waitForServer(model, .KAVITA) { try model.connectServer(.KAVITA) }
    #expect(syncer.lastSyncRequest == nil)
    #expect(syncer.lastConnectRequest?.baseUrl == "https://kavita.example")
    #expect(syncer.lastConnectRequest?.backupBaseUrl == "https://tailscale-new.example")
    #expect(syncer.lastConnectRequest?.activeBaseUrl == nil)
    #expect(syncer.lastConnectRequest?.accessToken == "saved-access-token")
    #expect(syncer.lastConnectRequest?.refreshToken == "saved-refresh-token")
    #expect(syncer.lastConnectRequest?.apiKey == "saved-api-key")
  }

  @Test("refresh kavita requires password when stored session has no api key")
  func missingAPIKey() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer()
    let model = try graph.createViewModel(kavitaCatalogSyncer: syncer, kavitaCredentialStore: kavitaStore(apiKey: nil))
    try await waitForUiState { model.uiState.connection(.KAVITA).hasStoredSession }
    try await waitForServer(model, .KAVITA) { try model.connectServer(.KAVITA) }
    #expect(syncer.lastConnectRequest == nil)
    #expect(syncer.lastSyncRequest == nil)
    #expect(model.uiState.connection(.KAVITA).message ==
      "Re-enter the Kavita password once to refresh the API key for covers and reading.")
    #expect(model.uiState.connection(.KAVITA).isError)
  }

  private let kavitaItem = sampleItem(id: "kavita:item:issue-1", title: "Kavita Issue", format: .CBZ).copy {
    $0.libraryId = SourceType.KAVITA.remoteLibraryId("kavita-library")
    $0.remoteId = "issue-1"
    $0.remoteFileType = "series-1"
    $0.coverUrl = "https://kavita.example/api/Image/chapter-cover?chapterId=issue-1&apiKey=saved-api-key"
  }

  @Test("cached kavita cover is used immediately after startup and preserved on kavita sync")
  func preserveKavitaCover() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(result: .init(
      libraryCount: 1, itemCount: 5, supportedFormatCounts: [.CBZ: 5],
      session: .init(accessToken: "refreshed-access-token", refreshToken: "refreshed-refresh-token",
                     apiKey: "refreshed-api-key")))
    let covers = FakeKavitaCoverRepository(coverUri: URL(fileURLWithPath: "/tmp/kavita-cover.png"))
    let pages = FakeComicPageSourceCacheController()
    let model = try graph.createViewModel(
      sampleItems: [kavitaItem], kavitaCatalogSyncer: syncer, kavitaCredentialStore: kavitaStore(),
      kavitaCoverRepository: covers, comicPageSourceCacheController: pages)
    try await waitForUiState { model.uiState.connection(.KAVITA).hasStoredSession }
    try await performAndWait { model.ensureCoverCached(kavitaItem, variant: .Grid) }
    #expect(model.coverImageUrlFor(kavitaItem, variant: .Grid) == "file:///tmp/kavita-cover.png")
    try await waitForServer(model, .KAVITA) { try model.refreshServerLibrary(.KAVITA) }
    #expect(pages.clearedSourceTypes == [.KAVITA])
    #expect(covers.clearCachedCoversCalls == 0)
    #expect(model.coverImageUrlFor(kavitaItem, variant: .Grid) == "file:///tmp/kavita-cover.png")
  }

  @Test("library fast sync preserves selected kavita series")
  func fastSyncSeries() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(result: .init(
      libraryCount: 1, itemCount: 1, supportedFormatCounts: [.CBZ: 1]))
    let issue = sampleItem(id: "kavita:item:issue-1", title: "Issue 1", format: .CBZ).copy {
      $0.libraryId = SourceType.KAVITA.remoteLibraryId("kavita-library")
      $0.remoteId = "issue-1"
      $0.remoteFileType = "series-1"
      $0.comicMetadata = .init(series: "Series 1")
    }
    let key = issue.libraryId + "::series-1"
    let series = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: key, issues: [issue])
    let model = try graph.createViewModel(
      sampleItems: [issue], kavitaCatalogSyncer: syncer, kavitaCredentialStore: kavitaStore())
    try await waitForUiState { model.uiState.connection(.KAVITA).hasStoredSession }
    model.onItemSelected(series)
    try await waitForUiState { model.uiState.isSeriesBrowseActive }
    try await waitForServer(model, .KAVITA) { model.refreshSelectedRemoteLibrary() }
    #expect(model.uiState.selectedSeriesKeys[.KAVITA] == key)
    #expect(model.uiState.topLevel == .Library)
    #expect(model.uiState.selectedSource == .KAVITA)
    #expect(syncer.lastFastSyncRequest?.pullUnchangedProgressDuringFastSync == false)
    #expect(syncer.lastFastSyncRequest?.pullJournalDuringFastSync == false)
    #expect(model.uiState.connection(.KAVITA).message == "Kavita fast sync complete.")
  }

  @Test("clear cached kavita covers removes cached cover on demand")
  func clearKavitaCovers() async throws {
    defer { graph.clearViewModel() }
    let covers = FakeKavitaCoverRepository(coverUri: URL(fileURLWithPath: "/tmp/kavita-cover.png"))
    let model = try graph.createViewModel(sampleItems: [kavitaItem], kavitaCoverRepository: covers)
    try await performAndWait { model.ensureCoverCached(kavitaItem, variant: .Grid) }
    #expect(model.coverImageUrlFor(kavitaItem, variant: .Grid) == "file:///tmp/kavita-cover.png")
    try await performAndWait { model.clearCachedCovers(.KAVITA) }
    #expect(covers.clearCachedCoversCalls == 1)
    try await waitForUiState { model.uiState.connection(.KAVITA).coverPreload.message == "Cover cache removed." }
    #expect(model.uiState.connection(.KAVITA).coverPreload.message == "Cover cache removed.")
    #expect(model.coverImageUrlFor(kavitaItem, variant: .Grid) == nil)
  }

  private func restoreLibraries(
    _ syncer: FakeKavitaCatalogSyncer, _ cache: FakeRemoteLibraryCacheStore, seed: Bool
  ) async throws -> AppViewModel {
    if seed {
      try await cache.replaceCachedLibraries(
        sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader", libraries: [comicsLibrary])
    }
    let scope = TaskScope()
    let model = try graph.createViewModel(
      kavitaCatalogSyncer: syncer, kavitaCredentialStore: kavitaStore(),
      remoteLibraryCacheStore: cache, remoteCatalogReadiness: .init(initialHydrated: false),
      libraryRepository: .init(libraries: []), scope: scope)
    // Wait for the hydrated snapshot and its scan even when the catalog stays empty.
    // An empty lookup publishes nothing. TaskScope removes the lookup only after
    // StoredSessionObservation has returned, including any MainActor update.
    // 13 startup observers + two session listeners + catalog and capture upstreams
    // + the pending progress debounce remain for this empty, idle graph.
    let observers = 13 + 2 + 2 + 1
    try await waitForUiState {
      guard let result = cache.firstRead.value, model.uiState.hydratedSources.contains(.KAVITA),
            !model.uiState.isRemoteItemLocalStateRefreshing,
            graph.clock.isWaiting(1_500), scope.trackedTaskCount == observers else { return false }
      return result.isEmpty || !model.uiState.connection(.KAVITA).availableLibraries.isEmpty
    }
    return model
  }

  @Test("stored kavita session restores cached libraries without live fetch")
  func restoreCachedLibraries() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(failure: TestFailure("offline"))
    let model = try await restoreLibraries(syncer, FakeRemoteLibraryCacheStore(), seed: true)
    #expect(model.uiState.connection(.KAVITA).availableLibraries == [comicsLibrary])
    #expect(syncer.lastConnectRequest == nil)
  }

  @Test("stored kavita session does not hydrate libraries from unrelated legacy source snapshot")
  func ignoreLegacySnapshot() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(failure: TestFailure("offline"))
    let cache = FakeRemoteLibraryCacheStore()
    let model = try await restoreLibraries(syncer, cache, seed: false)
    #expect(model.uiState.connection(.KAVITA).availableLibraries == [])
    let libraries = try await cache.getCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader")
    #expect(libraries == [])
  }

  @Test("stored kavita session keeps cached libraries without observed live fetch")
  func keepCachedLibraries() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeKavitaCatalogSyncer(connectionResult: .init(libraryCount: 0, libraries: []))
    let cache = FakeRemoteLibraryCacheStore()
    let model = try await restoreLibraries(syncer, cache, seed: true)
    #expect(model.uiState.connection(.KAVITA).availableLibraries == [comicsLibrary])
    #expect(syncer.lastConnectRequest == nil)
    let libraries = try await cache.getCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader")
    #expect(libraries == [comicsLibrary])
  }

  private func grimmoryStore(backup: String? = nil) -> FakeGrimmoryCredentialStore {
    FakeGrimmoryCredentialStore(.init(
      displayName: "Home Grimmory", baseUrl: "https://grimmory.example", backupBaseUrl: backup, username: "reader",
      accessToken: "saved-access-token", refreshToken: "saved-refresh-token"))
  }

  private func grimmoryBook(_ id: String, withCover: Bool) -> ReadableItem {
    sampleItem(id: "grimmory:item:\(id)", title: "Grimmory Book", format: .EPUB).copy {
      $0.sourceType = .GRIMMORY
      $0.libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books")
      $0.remoteId = id
      if withCover { $0.coverUrl = "https://grimmory.example/api/v1/media/book/\(id)/thumbnail" }
    }
  }

  @Test("connect grimmory authenticates quickly and waits for explicit sync")
  func connectGrimmory() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer(connectionResult: .init(
      libraryCount: 2, session: .init(accessToken: "access-token", refreshToken: "refresh-token")))
    let store = FakeGrimmoryCredentialStore()
    let model = try graph.createViewModel(grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: store)
    try enterCredentials(model, .GRIMMORY, name: "Home Grimmory", url: "https://grimmory.example/")
    try await waitForServer(model, .GRIMMORY) { try model.connectServer(.GRIMMORY) }
    let connection = model.uiState.connection(.GRIMMORY)
    #expect(syncer.lastConnectRequest?.displayName == "Home Grimmory")
    #expect(syncer.lastConnectRequest?.baseUrl == "https://grimmory.example")
    #expect(syncer.lastConnectRequest?.username == "reader")
    #expect(syncer.lastConnectRequest?.password == "secret")
    #expect(syncer.lastConnectRequest?.accessToken == nil)
    #expect(syncer.lastSyncRequest == nil)
    #expect(store.sessionFlow.value?.accessToken == "access-token")
    #expect(store.sessionFlow.value?.refreshToken == "refresh-token")
    #expect(model.uiState.topLevel == .Library)
    #expect(connection.password == "")
    #expect(connection.hasStoredSession)
    #expect(!connection.isError)
    #expect(connection.message == "Connected to Grimmory. Tap Sync now to get your library.")
  }

  @Test("connect grimmory with stored session reuses saved credentials for quick connect")
  func reconnectGrimmory() async throws {
    defer { graph.clearViewModel() }
    let store = grimmoryStore()
    let syncer = FakeGrimmoryCatalogSyncer(result: .init(
      libraryCount: 1, itemCount: 4, supportedFormatCounts: [.EPUB: 4]))
    let model = try graph.createViewModel(grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: store)
    try await waitForServer(model, .GRIMMORY) { try model.connectServer(.GRIMMORY) }
    #expect(syncer.lastSyncRequest == nil)
    #expect(syncer.lastConnectRequest?.password == nil)
    #expect(syncer.lastConnectRequest?.accessToken == "saved-access-token")
    #expect(syncer.lastConnectRequest?.refreshToken == "saved-refresh-token")
    #expect(store.sessionFlow.value?.displayName == "Home Grimmory")
    #expect(model.uiState.connection(.GRIMMORY).message == "Connected to Grimmory. Tap Sync now to get your library.")
    #expect(model.uiState.connection(.GRIMMORY).hasStoredSession)
  }

  @Test("sync now in settings uses the stored session and opens grimmory")
  func refreshGrimmory() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer(result: .init(
      libraryCount: 1, itemCount: 9, supportedFormatCounts: [.EPUB: 9]))
    let book = grimmoryBook("book-1", withCover: true)
    let covers = FakeGrimmoryCoverRepository(coverUri: URL(fileURLWithPath: "/tmp/grimmory-cover.png"))
    let model = try graph.createViewModel(
      sampleItems: [book], grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: grimmoryStore(),
      grimmoryCoverRepository: covers)
    try await performAndWait { model.ensureCoverCached(book, variant: .Grid) }
    #expect(model.coverImageUrlFor(book, variant: .Grid) == "file:///tmp/grimmory-cover.png")
    model.onTopLevelSelected(.Settings)
    try await waitForServer(model, .GRIMMORY) { try model.refreshServerLibrary(.GRIMMORY) }
    #expect(model.uiState.topLevel == .Library)
    #expect(syncer.lastRequest?.password == nil)
    #expect(syncer.lastRequest?.accessToken == "saved-access-token")
    #expect(syncer.lastRequest?.refreshToken == "saved-refresh-token")
    #expect(model.uiState.selectedSource == .GRIMMORY)
    #expect(model.uiState.connection(.GRIMMORY).message == "Grimmory library synced.")
    #expect(covers.clearCachedCoversCalls == 0)
    #expect(model.coverImageUrlFor(book, variant: .Grid) == "file:///tmp/grimmory-cover.png")
  }

  @Test("library refresh on grimmory keeps the open book and saves only what changed")
  func refreshOpenBook() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer(result: .init(
      libraryCount: 1, itemCount: 1, supportedFormatCounts: [.EPUB: 1], hasCatalogChanges: false))
    let book = grimmoryBook("book-1", withCover: false)
    let model = try graph.createViewModel(
      sampleItems: [book], grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: grimmoryStore())
    try await waitForUiState { model.uiState.connection(.GRIMMORY).hasStoredSession }
    model.openLibrarySource(.GRIMMORY)
    model.onItemSelected(book)
    try await waitForUiState { model.uiState.selectedItemId == book.id }
    try await waitForServer(model, .GRIMMORY) { model.refreshSelectedRemoteLibrary() }
    #expect(syncer.refreshCount == 1)
    #expect(syncer.lastSyncRequest == nil)
    #expect(model.uiState.selectedItemId == book.id)
    #expect(model.uiState.selectedSource == .GRIMMORY)
    #expect(model.uiState.connection(.GRIMMORY).activeAction == nil)
    #expect(!model.uiState.connection(.GRIMMORY).isConnecting)
  }

  @Test("grimmory library refreshes by itself when shown and not again right after")
  func automaticRefresh() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer()
    let model = try graph.createViewModel(grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: grimmoryStore())
    try await waitForUiState { model.uiState.connection(.GRIMMORY).hasStoredSession }
    model.openLibrarySource(.GRIMMORY)
    try await waitForUiState { model.uiState.selectedSource == .GRIMMORY }
    try await performAndWait { model.onLibraryShown() }
    try await waitForUiState { syncer.refreshCount > 0 && !model.uiState.connection(.GRIMMORY).isConnecting }
    try await performAndWait { model.onLibraryShown() }
    #expect(syncer.refreshCount == 1)
    #expect(syncer.lastSyncRequest == nil)
  }

  @Test("a grimmory sync asked for while one runs is not started a second time")
  func duplicateSync() async throws {
    defer { graph.clearViewModel() }
    let gate = TestGate()
    let syncer = FakeGrimmoryCatalogSyncer(syncGate: gate.wait)
    let model = try graph.createViewModel(grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: grimmoryStore())
    try await waitForUiState { model.uiState.connection(.GRIMMORY).hasStoredSession }
    model.openLibrarySource(.GRIMMORY)
    try await waitForUiState { model.uiState.selectedSource == .GRIMMORY }
    try model.refreshServerLibrary(.GRIMMORY)
    try await waitForUiState { syncer.syncCount > 0 }
    // Only track the two later commands. The first is still blocked at the server.
    try await performAndWait {
      try model.refreshServerLibrary(.GRIMMORY)
      model.refreshSelectedRemoteLibrary()
    }
    #expect(syncer.syncCount == 1)
    #expect(syncer.refreshCount == 0)
    #expect(model.uiState.connection(.GRIMMORY).isConnecting)
    gate.open()
    try await waitForUiState { !model.uiState.connection(.GRIMMORY).isConnecting }
    #expect(!model.uiState.connection(.GRIMMORY).isConnecting)
  }

  @Test("cached grimmory cover is published after visible prefetch")
  func visiblePrefetch() async throws {
    defer { graph.clearViewModel() }
    let book = grimmoryBook("book-2", withCover: true)
    let covers = FakeGrimmoryCoverRepository(coverUri: URL(fileURLWithPath: "/tmp/grimmory-cover-immediate.png"))
    let model = try graph.createViewModel(
      sampleItems: [book], grimmoryCredentialStore: grimmoryStore(), grimmoryCoverRepository: covers)
    #expect(model.coverImageUrlFor(book, variant: .Grid) == "file:///tmp/grimmory-cover-immediate.png")
    try await performAndWait { model.ensureCoverCached(book, variant: .Grid) }
    #expect(model.coverImageUrlFor(book, variant: .Grid) == "file:///tmp/grimmory-cover-immediate.png")
  }

  @Test("refresh grimmory library shows http warning for stored backup url")
  func backupHTTPWarning() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer(result: .init(
      libraryCount: 1, itemCount: 9, supportedFormatCounts: [.EPUB: 9]))
    let model = try graph.createViewModel(
      grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: grimmoryStore(backup: "http://backup.example.com"))
    try await waitForServer(model, .GRIMMORY) { try model.refreshServerLibrary(.GRIMMORY) }
    #expect(model.uiState.connection(.GRIMMORY).message == "Grimmory library synced. \(HTTP_WARNING_MESSAGE)")
  }

  @Test("connect grimmory validates server url before syncing")
  func validateGrimmoryURL() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer()
    let model = try graph.createViewModel(grimmoryCatalogSyncer: syncer)
    try enterCredentials(model, .GRIMMORY, name: "Home Grimmory", url: "grimmory.example")
    try await waitForServer(model, .GRIMMORY) { try model.connectServer(.GRIMMORY) }
    #expect(syncer.lastRequest == nil)
    #expect(model.uiState.connection(.GRIMMORY).isError)
    #expect(model.uiState.connection(.GRIMMORY).message == "Enter a server URL that starts with http:// or https://.")
  }

  @Test("connect grimmory allows public http server url")
  func publicHTTP() async throws {
    defer { graph.clearViewModel() }
    let syncer = FakeGrimmoryCatalogSyncer()
    let model = try graph.createViewModel(grimmoryCatalogSyncer: syncer)
    try enterCredentials(model, .GRIMMORY, name: "Home Grimmory", url: "http://grimmory.example")
    try await waitForServer(model, .GRIMMORY) { try model.connectServer(.GRIMMORY) }
    #expect(syncer.lastRequest?.baseUrl == "http://grimmory.example")
    #expect(!model.uiState.connection(.GRIMMORY).isError)
    #expect(model.uiState.connection(.GRIMMORY).message ==
      "Connected to Grimmory. Tap Sync now to get your library. \(HTTP_WARNING_MESSAGE)")
  }

  @Test("delete imported item removes it clears selection and clears reader state")
  func deleteImported() async throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(id: "imported-cbz", title: "Imported Akira", format: .CBZ, isLocalImport: true)
    let sessions = FakeReaderSessionStore()
    sessions.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 3), pageCount: 12)
    let model = try graph.createViewModel(
      importedRepository: .init(importedItems: [item], pageCounts: [item.id: 12]), readerSessionStore: sessions)
    model.onItemSelected(item)
    _ = try await model.deleteImportedItem(item)
    #expect(!model.uiState.items.contains { textEquals($0.id, item.id) })
    #expect(model.uiState.selectedItemId == nil)
    #expect(model.uiState.activeReader == nil)
    #expect(sessions.getProgress(item: item) == nil)
    #expect(sessions.getSession(item: item) == nil)
  }
}
