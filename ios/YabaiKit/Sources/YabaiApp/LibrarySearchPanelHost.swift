import AppCore
import CoreModel
import FeatureLibrary
import SwiftUI

extension PhoneFrame {
  var nativeSearchQuery: Binding<String> {
    let lists = library.lists
    let session = searchSession
    if lists.searching {
      return Binding(
        get: { lists.state.searchQuery },
        set: { [weak self] value in
          if self?.searchSession == session && lists.searching { lists.query(value) }
        })
    }
    guard searchingShelves, let browser = library.browser else { return .constant("") }
    return Binding(
      get: { browser.search.query },
      set: { [weak self] value in
        guard let self, searchSession == session, searchingShelves, library.browser === browser
        else { return }
        browser.setSearchQuery(value)
      })
  }

  func openSearch() {
    let owner = graph.owner
    let ui = owner.uiState
    let source = ui.selectedSource
    let crossTab = ui.topLevel == .Journal || ui.topLevel == .Settings
    sourceSearch = SourceSearch()
    let origin = ui.topLevel
    searchOrigin = origin
    let controller = LibrarySearchPanelController()
    let current = { [weak self] in
      self?.search?.controller === controller && owner.routeState.topLevel == origin
        && owner.routeState.selectedSource == source && !owner.routeState.isReading
    }
    let adding = library.lists.adding
    let picks: LibrarySearchPanelState.Picks? = ui.topLevel == .Library && adding.isAdding
      ? .init(contains: adding.contains) { [weak self] item in
        guard current(), let self, adding.toggleSearchResult(item) else { return }
        if let screen = libraryPage { adding.seed(screen, tip: library.tip) }
      } : nil
    search = LibrarySearchPanelState(
      controller: controller,
      query: ui.selectedLibrarySearchQuery, source: ui.selectedSource,
      sourceItems: [], results: [],
      contextTitle: crossTab ? nil : ui.selectedLibraryContextTitle,
      isSeriesBrowseActive: !crossTab && ui.isSeriesBrowseActive,
      filters: ui.selectedLibraryFilters,
      panels: ui.selectedLibraryFilterPanels,
      sorting: graph.tags.sortings?[ui.selectedSource] ?? .init(),
      progress: ui.displayProgressByItemId, localIDs: ui.locallyAvailableRemoteItemIds,
      resultsReady: false, picks: picks,
      coverURL: owner.coverImageUrlFor, onCoverVisible: owner.ensureCoverCached, library: library.home,
      onQueryChanged: { [weak self] _ in
        if current() { self?.updateSearch(owner.uiState) }
      },
      onFiltersChanged: { [weak library] in if current() { library?.applyFilters($0) } },
      onOpenItem: { item in
        guard current() else { return }
        if crossTab { owner.openLibrarySource(source) }
        owner.onItemSelected(item)
      },
      onClosed: { [weak self] outcome in
        guard let self, let panel = self.search, panel.controller === controller else { return }
        let canNavigate = current()
        self.clearSearchPanel()
        guard canNavigate else { return }
        switch outcome {
        case .ShowAll:
          owner.showAllSearchResults(panel.query)
          if crossTab { owner.openLibrarySource(source) }
        case .FilterByTag:
          owner.onLibrarySearchQueryChanged("")
          if crossTab { owner.openLibrarySource(source) }
        case .Open, .Cancel: break
        }
      })
    updateSearch(ui)
  }

  private func clearSearchPanel() {
    sourceSearch?.cancel()
    sourceSearch = nil
    searchOrigin = nil
    search = nil
  }

  func cancelSearch() {
    if searchingShelves { library.browser?.setSearchQuery("") }
    searchingShelves = false
    library.lists.leaveSearch()
    guard let search else { return }
    // A previous leave(.Open) cannot be overwritten by leave(.Cancel). Detach
    // first so finishing a displaced panel cannot replay its pending action.
    clearSearchPanel()
    search.leave(.Cancel)
    search.finishClosing()
  }

  func updateSearch(_ ui: AppUiState) {
    if searchingShelves, library.browser == nil || ui.topLevel != .Library || ui.isReading {
      cancelSearch()
    }
    if ui.topLevel != .Lists || ui.isReading { library.lists.leaveSearch() }
    guard let search else { return }
    guard search.source == ui.selectedSource, searchOrigin == ui.topLevel, !ui.isReading else {
      cancelSearch()
      return
    }
    guard !search.isClosing else { return }
    sourceSearch?.update(ui, frame: self, panel: search)
  }
}

// Each panel projects its own query over the catalog, independently of the grid.
@MainActor final class SourceSearch {
  private let computer = LibraryDerivedStateComputer()
  private var lastInput: LibraryDerivedStateInput?
  private var job: Task<Void, Error>?
  private var lastSorting: LibraryTagSorting?
  private var lastPanels: [LibraryFilterPanel]?

  func cancel() { job?.cancel() }

  func update(_ ui: AppUiState, frame: PhoneFrame, panel: LibrarySearchPanelState) {
    var input = ui.toLibraryDerivedStateInput()
    if ui.topLevel != .Library { input.selectedSeriesKeys = [:] }
    input.selectedLibraryFilters = .init()
    input.orderedItemScope = nil
    input.selectedLibrarySearchQuery = panel.query
    input.pagedGridActive = false
    let sorting = frame.graph.tags.sortings?[ui.selectedSource] ?? .init()
    if input == lastInput && lastSorting == sorting && lastPanels == ui.selectedLibraryFilterPanels { return }
    cancel()
    panel.beginResultsUpdate()
    lastInput = input
    lastSorting = sorting
    lastPanels = ui.selectedLibraryFilterPanels
    let series = ui.topLevel == .Library && ui.isSeriesBrowseActive
    let title = series ? ui.selectedLibraryContextTitle : nil
    let request = input
    job = frame.graph.ownerScope.launch { [weak self, weak frame, weak panel, computer] in
      try Task.checkCancellation()
      let result = try computer.computeQuick(request)
      try Task.checkCancellation()
      let recent = nonblank(request.selectedLibrarySearchQuery) == nil
        ? LibrarySearchPanelState.recentBooks(result.sourceItems, source: request.selectedSource,
                                              progress: result.displayProgressByItemId) : []
      try await MainActor.run {
        try Task.checkCancellation()
        guard let self, let panel, let frame, frame.search === panel, !panel.isClosing else {
          return
        }
        guard self.lastInput == request else { return }
        let current = frame.graph.owner.uiState
        panel.update(
          sourceItems: result.sourceItems, results: result.visibleItems, contextTitle: title,
          isSeriesBrowseActive: series, filters: current.selectedLibraryFilters,
          panels: current.selectedLibraryFilterPanels, sorting: sorting,
          progress: result.displayProgressByItemId, localIDs: current.locallyAvailableRemoteItemIds,
          recentBooks: recent)
      }
    }
  }
}
