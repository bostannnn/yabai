import AppCore
import CoreModel
import FeatureLibrary
import SwiftUI

extension PhoneFrame {
  func openSearch() {
    let owner = graph.owner
    let ui = owner.uiState
    let source = ui.selectedSource
    let crossTab = ui.topLevel != .Library
    let page = crossTab ? ui.withFiltersBack() : ui
    if sourceSearch?.source != source { sourceSearch = SourceSearch(source: source) }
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
      query: page.selectedLibrarySearchQuery, source: ui.selectedSource,
      sourceItems: [], results: [],
      contextTitle: crossTab ? nil : ui.selectedLibraryContextTitle,
      isSeriesBrowseActive: !crossTab && ui.isSeriesBrowseActive,
      filters: page.selectedLibraryFilters,
      panels: ui.selectedLibraryFilterPanels,
      sorting: graph.tags.sortings?[ui.selectedSource] ?? .init(),
      progress: ui.displayProgressByItemId, localIDs: ui.locallyAvailableRemoteItemIds,
      resultsReady: false, picks: picks, lists: origin == .Lists ? library.lists.search(while: current) : nil,
      coverURL: owner.coverImageUrlFor, onCoverVisible: owner.ensureCoverCached, library: library.home,
      onQueryChanged: { [weak self] _ in
        if current() { self?.updateSearch(owner.uiState) }
      },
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
          if crossTab { owner.openLibrarySource(source) }
          owner.showAllSearchResults(panel.query)
        case .FilterByTag(let chip):
          if crossTab { owner.openLibrarySource(source) }
          if chip.filterPanel != nil { library.applyFilters(panel.filters, ofLibrary: crossTab ? source : nil) }
          owner.onLibrarySearchQueryChanged("")
        case .Open, .Cancel: break
        }
      })
    updateSearch(ui)
  }

  private func clearSearchPanel() {
    sourceSearch?.cancel()
    searchOrigin = nil
    search = nil
    if sourceSearch?.releaseOnClose == true { releaseIdleSearch() }
  }

  func releaseIdleSearch() {
    if search == nil { sourceSearch = nil }
  }

  func cancelSearch() {
    guard let search else { return }
    // A previous leave(.Open) cannot be overwritten by leave(.Cancel). Detach
    // first so finishing a displaced panel cannot replay its pending action.
    clearSearchPanel()
    search.leave(.Cancel)
    search.finishClosing()
  }

  func updateSearch(_ ui: AppUiState) {
    sourceSearch?.observeContext(ui)
    guard let search else {
      if sourceSearch?.releaseOnClose == true { releaseIdleSearch() }
      return
    }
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
  let source: SourceType
  private var signedIn: Set<SourceType> = []
  private(set) var releaseOnClose = false
  let computer = LibraryPanelSearch()
  private var lastInput: LibraryDerivedStateInput?
  private var job: Task<Void, Error>?
  private var lastSorting: LibraryTagSorting?
  private var lastPanels: [LibraryFilterPanel]?

  init(source: SourceType) { self.source = source }

  func observeContext(_ ui: AppUiState) {
    // The derived state also retains catalog rows outside the selected source.
    let current = Set(ui.connections.compactMap { $0.value.hasStoredSession ? $0.key : nil })
    if source != ui.selectedSource || !signedIn.isSubset(of: current) { releaseOnClose = true }
    signedIn = current
  }

  func cancel() {
    job?.cancel()
    job = nil
    lastInput = nil
  }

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
      let result = try await computer.compute(request)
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
          isSeriesBrowseActive: series,
          filters: series ? current.selectedLibraryFilters : current.ownLibraryFilters(current.selectedSource),
          panels: current.selectedLibraryFilterPanels, sorting: sorting,
          progress: result.displayProgressByItemId, localIDs: current.locallyAvailableRemoteItemIds,
          recentBooks: recent)
      }
    }
  }
}
