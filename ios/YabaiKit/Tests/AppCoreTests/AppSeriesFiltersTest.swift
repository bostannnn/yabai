import CoreModel
import FeatureLibrary
import Testing
@testable import AppCore

@MainActor struct AppSeriesFiltersTest {
  private let issues = (1...4).map { n in
    ReadableItem(id: "issue-\(n)", sourceType: .KAVITA, libraryId: comicsID,
      remoteId: "issue-\(n)", remoteFileType: "series-7", title: "Star Courier \(n)", format: .CBZ,
      comicMetadata: .init(series: "Star Courier", issueNumber: "\(n)"))
  }
  private let book = libraryBook("book", "A book")
  private let onlyBooks = LibraryFilterState(formats: [.EPUB])
  private let comics = LibraryFilterState(formats: [.CBZ])

  private func start(_ route: AppActiveRouteSnapshot? = nil) throws -> AppOwnerHarness {
    let h = try AppOwnerHarness(saved: route, sampleItems: issues + [book])
    h.browse.store.update { $0.filtersBySource[.KAVITA] = onlyBooks }
    try h.owner.start()
    return h
  }

  private func series() throws -> ReadableItem {
    try #require(try deriveSeriesGrouping(sourceType: .KAVITA, items: issues).rootItems.first { $0.isSeriesContainer() })
  }

  private func openFromFinished(_ owner: AppViewModel) throws {
    owner.onTopLevelSelected(.Lists)
    owner.openListSeries(try series())
  }

  @Test func itOpensWithEveryIssueAndBackBringsTheLibrarysOwnViewBack() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    try await libraryWait { owner.uiState.visibleItems == [book] }
    try openFromFinished(owner)
    #expect(owner.uiState.topLevel == .Library)
    #expect(owner.uiState.visibleItems == issues)
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    #expect(h.browse.store.value.filtersBySource[.KAVITA] == onlyBooks)
    #expect(owner.uiState.ownLibraryFilters(.KAVITA) == onlyBooks)
    try await owner.onBackPressed()
    try await libraryWait { owner.uiState.visibleItems == [book] }
    #expect(owner.uiState.selectedLibraryFilters == onlyBooks)
    #expect(owner.uiState.libraryFiltersAside == nil)
  }

  @Test func everyOtherWayOutOfTheSeriesBringsTheViewBackToo() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    for source in [SourceType.LOCAL, .KAVITA] {
      try openFromFinished(owner)
      owner.onTopLevelSelected(.Journal)
      #expect(owner.uiState.libraryFiltersBySource.isEmpty && owner.uiState.isSeriesBrowseActive)
      if source == .LOCAL { owner.onSourceSelected(source) } else { owner.openLibrarySource(source) }
      try await libraryWait { !owner.uiState.isSeriesBrowseActive && owner.uiState.selectedSource == source }
      #expect(owner.uiState.libraryFiltersBySource[.KAVITA] == onlyBooks)
    }
  }

  @Test func openedFromTheLibraryShowsEveryIssueAndBackRestoresItsPlace() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    let filter = LibraryFilterState(formats: [.CBZ], series: ["Star Courier"])
    owner.onLibraryFiltersChanged(filter)
    try await libraryWait { owner.uiState.selectedLibraryFilters == filter }
    let place = owner.uiState.libraryBrowseContextKey
    let series = try series()
    owner.onLibraryScrollPositionChanged(place, position: .init(index: 9, offset: 24))
    owner.onItemSelected(series)
    #expect(owner.uiState.visibleItems == issues && owner.uiState.selectedLibraryFilters.isEmpty)
    owner.onLibrarySearchQueryChanged("Courier 2")
    try await owner.onBackPressed()
    try await libraryWait { !owner.uiState.isSeriesBrowseActive }
    #expect(owner.uiState.selectedLibraryFilters == filter)
    #expect(owner.uiState.visibleItems.map(\.id) == [series.id])
    #expect(owner.uiState.libraryBrowseContextKey == place)
    #expect(owner.libraryScrollPositionFor(place) == LibraryScrollPosition(index: 9, offset: 24))
  }

  @Test func filtersCountIssuesAreNeverSavedAndGoWithTheVisit() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    for fromList in [true, false] {
      if fromList { try openFromFinished(owner) } else { owner.onItemSelected(try series()) }
      owner.onLibraryFiltersChanged(comics)
      try await libraryWait { owner.uiState.selectedLibraryFilterFacets.counts.formats[.CBZ] == issues.count }
      #expect(owner.uiState.visibleItems == issues)
      #expect(owner.uiState.selectedLibraryFilterFacets.counts.formats.count == 1)
      owner.onLibraryFiltersChanged(onlyBooks)
      #expect(owner.uiState.visibleItems.isEmpty)
      owner.clearLibraryFilters()
      #expect(owner.uiState.visibleItems == issues)
      owner.onLibraryFiltersChanged(comics)
      #expect(h.browse.store.value.filtersBySource[.KAVITA] == onlyBooks)
      try await owner.onBackPressed()
      try await libraryWait { owner.uiState.selectedLibraryFilters == onlyBooks }
      #expect(h.browse.store.value.filtersBySource[.KAVITA] == onlyBooks)
      owner.onItemSelected(try series())
      #expect(owner.uiState.selectedLibraryFilters.isEmpty)
      try await owner.onBackPressed()
    }
  }

  @Test func picksInALibraryWithoutFiltersGoWithTheVisitToo() async throws {
    let h = try start()
    defer { h.stop() }
    h.owner.clearLibraryFilters()
    h.owner.onItemSelected(try series())
    h.owner.onLibraryFiltersChanged(onlyBooks)
    try await h.owner.onBackPressed()
    try await libraryWait { !h.owner.uiState.isSeriesBrowseActive && h.browse.store.value.filtersBySource[.KAVITA] == nil }
    #expect(h.owner.uiState.libraryFiltersBySource.isEmpty)
  }

  @Test func aSearchFindsTheSeriesAndItsIssuesAreAllThere() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    owner.clearLibraryFilters()
    owner.onLibrarySearchQueryChanged("Courier 2")
    owner.onItemSelected(try series())
    #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty && owner.uiState.visibleItems == issues)
    owner.onLibrarySearchQueryChanged("Courier 3")
    #expect(owner.uiState.visibleItems == [issues[2]])
    try await owner.onBackPressed()
    #expect(owner.uiState.selectedLibrarySearchQuery == "Courier 2")
  }

  @Test func listFiltersAndSectionsReachTheLibraryNotTheOpenSeries() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    owner.onItemSelected(try series())
    let list = LibraryFilterState(genres: ["Noir"])
    owner.onLibraryFiltersChanged(list, source: .KAVITA, persist: false)
    #expect(owner.uiState.visibleItems == issues)
    #expect(owner.uiState.ownLibraryFilters(.KAVITA) == list)
    owner.onLibraryFiltersChanged(onlyBooks, source: .KAVITA)
    owner.onLibraryFiltersChanged(comics)
    owner.onLibraryFilterPanelsChanged(.KAVITA, panels: [.Format])
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    try await owner.onBackPressed()
    try await libraryWait { !owner.uiState.isSeriesBrowseActive }
    #expect(h.browse.store.value.filtersBySource[.KAVITA] == onlyBooks)
    #expect(owner.uiState.selectedLibraryFilters == onlyBooks)
  }

  @Test func aSeriesOpenWhenTheAppEndsComesBackWhole() async throws {
    let first = try start()
    first.owner.onItemSelected(try series())
    let route = try #require(first.route.restore())
    first.stop()
    let h = try start(route)
    defer { h.stop() }
    #expect(h.owner.uiState.visibleItems == issues)
    try await h.owner.onBackPressed()
    try await libraryWait { h.owner.uiState.visibleItems == [book] }
    #expect(h.owner.uiState.selectedLibraryFilters == onlyBooks)
  }

  @Test func showAllKeepsSeparatePicksAndForgetsThePreviousVisit() async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    owner.showAllSearchResults("Courier")
    owner.onItemSelected(try series())
    owner.onLibrarySearchQueryChanged("")
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    owner.onLibraryFiltersChanged(comics)
    owner.showAllSearchResults("Courier 1")
    owner.onLibrarySearchQueryChanged("")
    #expect(owner.uiState.selectedLibraryFilters == comics)
    owner.showAllSearchResults("Courier 2")
    try await owner.onBackPressed()
    owner.onItemSelected(try series())
    owner.onLibrarySearchQueryChanged("")
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    try await owner.onBackPressed()
    #expect(owner.uiState.selectedLibrarySearchQuery == "Courier")
    owner.onLibrarySearchQueryChanged("")
    try await libraryWait { owner.uiState.selectedLibraryFilters == onlyBooks }
  }

  @Test(arguments: [false, true])
  func panelChangesSaveOnlyVisiblePicksOutsideShowAll(inSeries: Bool) async throws {
    let h = try start()
    defer { h.stop() }
    let owner = h.owner
    let picks = LibraryFilterState(formats: [.CBZ], genres: ["Noir"])
    owner.onLibraryFiltersChanged(picks, persist: false)
    owner.showAllSearchResults("Courier")
    if inSeries {
      owner.onItemSelected(try series())
      owner.onLibrarySearchQueryChanged("Courier 2")
    }
    owner.onLibraryFilterPanelsChanged(.KAVITA, panels: [.Genre, .Format])
    try await libraryWait { h.browse.store.value.filtersBySource[.KAVITA] == picks }
    let genre = LibraryFilterState(genres: ["Noir"])
    owner.onLibraryFilterPanelsChanged(.KAVITA, panels: [.Genre])
    try await libraryWait { h.browse.store.value.filtersBySource[.KAVITA] == genre }
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    if inSeries {
      #expect(owner.uiState.selectedLibrarySearchQuery == "Courier 2")
      try await owner.onBackPressed()
    }
    #expect(owner.uiState.selectedLibrarySearchQuery == "Courier")
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    owner.onLibrarySearchQueryChanged("")
    try await libraryWait { owner.uiState.selectedLibraryFilters == genre }
  }

  @Test func losingTheSeriesDuringHydrationRestoresTheLibrary() async throws {
    let h = try start()
    defer { h.stop() }
    h.owner.onItemSelected(try series())
    h.owner.onLibraryFiltersChanged(comics)
    h.catalog.items.set([book])
    try await libraryWait { h.owner.uiState.items == [book] && !h.owner.uiState.isSeriesBrowseActive }
    #expect(h.owner.uiState.selectedLibraryFilters == onlyBooks)
    #expect(h.owner.uiState.libraryFiltersAside == nil)
  }
}
