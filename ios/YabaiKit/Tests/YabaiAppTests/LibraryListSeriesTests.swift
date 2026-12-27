import AppCore
import CoreDatabase
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureReaderCore
import Testing
@testable import YabaiApp

@MainActor struct LibraryListSeriesTests {
  @Test func finishedTapScopesFiltersToTheSeries() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    defer { graph.cancel() }
    let source = SourceType.KAVITA
    let comics = Library(id: source.remoteLibraryId("night"), sourceType: source, title: "Night",
                         remoteId: "night", contentType: .COMICS)
    let issues = (1...4).map { number in
      ReadableItem(id: source.remoteItemId(String(number)), sourceType: source, libraryId: comics.id,
                   remoteId: String(number), remoteFileId: String(number), remoteFileType: "6",
                   title: "Star Courier #\(number)", format: .CBZ, kind: .COMIC,
                   comicMetadata: .init(series: "Star Courier", issueNumber: String(number)))
    }
    let progress = issues.map {
      ReaderProgressSnapshot(itemId: $0.id, locatorType: .PERCENT, percent: 1,
                             isFinished: true, updatedAtEpochMillis: 100).toEntity()
    }
    let inserted = try await graph.stores.remoteDao.insertCatalogIfEmpty(sources: [source], updatedAt: 100) { _ in
      ([comics], issues, progress)
    }
    try #require(inserted)
    try await graph.start()
    let owner = graph.owner
    owner.openLibrarySource(source)
    try await eventually {
      owner.uiState.selectedSource == source && owner.uiState.progressByItemId.count == 4
        && owner.uiState.visibleItems.count == 1
    }
    let home = LibraryFilterState(readingStatuses: [.IN_PROGRESS])
    owner.onLibraryFiltersChanged(home)
    try await eventually { owner.uiState.selectedLibraryFilters == home && owner.uiState.visibleItems.isEmpty }
    let saved = graph.stores.preferences.browse.preferencesFlow
    try await eventually { saved.value.filtersBySource[source] == home }
    let library = LibraryRoute(graph: graph, files: .init(), start: .init(preferences: nil))
    let host = library.lists
    try await graph.lists.refreshCatalog(graph.lists.catalogInputs(owner.uiState))
    host.open(UserListIds.Finished)
    host.update()
    let page = try #require(host.page)
    let series = try #require(page.books.first)
    let item = try #require(series.item)
    try #require(item.issueCount == 4)
    var work: [ListHosts.PageComputation] = []
    host.onPageComputation = { work.append($0) }
    page.openFilters()
    #expect(work == [.facets])
    work.removeAll()
    for index in 0..<3 {
      host.searching = index.isMultiple(of: 2)
      host.update()
    }
    #expect(work.isEmpty)
    host.filters?.apply(.init(readingStatuses: [.FINISHED]))
    #expect(work == [.facets])
    work.removeAll()
    var refreshed = owner.uiState
    refreshed.items = refreshed.items.map { item in item.copy { $0.title += " (updated)" } }
    try await graph.lists.refreshCatalog(graph.lists.catalogInputs(refreshed))
    host.update()
    #expect(work.contains(.books))
    host.filters?.dismiss()
    page.tap(series)
    try await eventually { owner.uiState.isSeriesBrowseActive }
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    #expect(saved.value.filtersBySource[source] == home)
    #expect(Set(owner.uiState.visibleItems.map(\.id)) == Set(issues.map(\.id)))
    try await owner.onBackPressed()
    try await eventually { !owner.uiState.isSeriesBrowseActive }
    #expect(owner.uiState.selectedLibraryFilters == home)

    page.tap(series)
    try await eventually { owner.uiState.isSeriesBrowseActive }
    owner.openLibrarySource(.LOCAL)
    try await eventually { owner.uiState.selectedSource == .LOCAL }
    #expect(owner.uiState.libraryFiltersBySource[source] == home)
    #expect(saved.value.filtersBySource[source] == home)

    page.tap(series)
    try await eventually { owner.uiState.isSeriesBrowseActive }
    owner.onTopLevelSelected(.Journal)
    var another = item
    another.remoteId = "other"
    owner.onItemSelected(another)
    try await eventually { owner.uiState.selectedSeriesKeys[source] == "other" }
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    #expect(owner.uiState.ownLibraryFilters(source) == home)

    page.tap(series)
    try await eventually { owner.uiState.selectedSeriesKeys[source] == item.remoteId }
    let changed = LibraryFilterState(readingStatuses: [.FINISHED])
    owner.onLibraryFiltersChanged(changed)
    try await eventually { owner.uiState.selectedLibraryFilters == changed }
    try await owner.onBackPressed()
    try await eventually { !owner.uiState.isSeriesBrowseActive }
    #expect(owner.uiState.selectedLibraryFilters == home)
    #expect(saved.value.filtersBySource[source] == home)
    owner.onItemSelected(item)
    try await eventually { owner.uiState.isSeriesBrowseActive }
    #expect(owner.uiState.selectedLibraryFilters.isEmpty)
    try await stop(graph)
  }
}
