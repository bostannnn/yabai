import AppCore
import CoreModel
import FeatureLibrary

extension PhoneFrame {
  func openSearch() {
    let owner = graph.owner
    let ui = owner.uiState
    let source = ui.selectedSource
    let crossTab = ui.topLevel == .Journal || ui.topLevel == .Settings
    sourceSearch = crossTab ? SourceSearch() : nil
    search = LibrarySearchPanelState(
      query: ui.selectedLibrarySearchQuery, source: ui.selectedSource,
      sourceItems: crossTab ? [] : ui.sourceItems, results: crossTab ? [] : ui.visibleItems,
      contextTitle: crossTab ? nil : ui.selectedLibraryContextTitle,
      isSeriesBrowseActive: !crossTab && ui.isSeriesBrowseActive,
      filters: ui.selectedLibraryFilters,
      panels: ui.selectedLibraryFilterPanels,
      sorting: graph.tags.sortings?[ui.selectedSource] ?? .init(),
      progress: ui.displayProgressByItemId, localIDs: ui.locallyAvailableRemoteItemIds,
      coverURL: owner.coverImageUrlFor,
      onQueryChanged: { [weak self] value in
        owner.onLibrarySearchQueryChanged(value)
        if crossTab { self?.updateSearch(owner.uiState) }
      },
      onFiltersChanged: { [weak library] in library?.applyFilters($0) },
      onOpenItem: { item in
        if crossTab { owner.openLibrarySource(source) }
        owner.onItemSelected(item)
      },
      onClosed: { [weak self] outcome in
        self?.sourceSearch?.cancel()
        self?.sourceSearch = nil
        self?.search = nil
        switch outcome {
        case .ShowAll, .FilterByTag:
          if crossTab { owner.openLibrarySource(source) }
        case .Open, .Cancel: break
        }
      })
    if crossTab { updateSearch(ui) }
  }

  func cancelSearch() {
    searchingShelves = false
    library.lists.leaveSearch()
    guard let search else { return }
    search.leave(.Cancel)
    search.finishClosing()
  }

  func updateSearch(_ ui: AppUiState) {
    if library.browser == nil { searchingShelves = false }
    guard let search, !search.isClosing else { return }
    guard search.source == ui.selectedSource else {
      sourceSearch?.cancel()
      sourceSearch = nil
      self.search = nil
      return
    }
    if let sourceSearch {
      sourceSearch.update(ui, frame: self, panel: search)
      return
    }
    search.update(
      sourceItems: ui.sourceItems, results: ui.visibleItems,
      contextTitle: ui.selectedLibraryContextTitle,
      isSeriesBrowseActive: ui.isSeriesBrowseActive, filters: ui.selectedLibraryFilters,
      panels: ui.selectedLibraryFilterPanels,
      sorting: graph.tags.sortings?[ui.selectedSource] ?? .init(),
      progress: ui.displayProgressByItemId, localIDs: ui.locallyAvailableRemoteItemIds)
  }
}

// The owner suspends Library presentation outside its tab. Use the same feature
// projection over the live catalog, leaving the hidden series and tab in place.
@MainActor final class SourceSearch {
  private let computer = LibraryDerivedStateComputer()
  private var lastInput: LibraryDerivedStateInput?
  private var job: Task<Void, Error>?
  private var result: LibraryDerivedState?

  func cancel() { job?.cancel() }

  func update(_ ui: AppUiState, frame: PhoneFrame, panel: LibrarySearchPanelState) {
    var input = ui.toLibraryDerivedStateInput()
    input.selectedSeriesKeys = [:]
    input.selectedLibrarySearchQuery = panel.query
    input.pagedGridActive = false
    let sorting = frame.graph.tags.sortings?[ui.selectedSource] ?? .init()
    if input == lastInput {
      if panel.sorting != sorting || panel.panels != ui.selectedLibraryFilterPanels {
        apply(ui, panel: panel, sorting: sorting)
      }
      return
    }
    cancel()
    lastInput = input
    result = nil
    // A quick Submit must never open the previous query's first book.
    apply(ui, panel: panel, sorting: sorting)
    guard panel.searching else { return }
    let request = input
    job = frame.graph.ownerScope.launch { [weak self, weak frame, weak panel, computer] in
      try Task.checkCancellation()
      let result = try computer.computeQuick(request)
      try await MainActor.run {
        try Task.checkCancellation()
        guard let self, let panel, let frame, frame.search === panel, !panel.isClosing else {
          return
        }
        self.result = result
        self.apply(
          frame.graph.owner.uiState, panel: panel,
          sorting: frame.graph.tags.sortings?[panel.source] ?? .init())
      }
    }
  }

  private func apply(_ ui: AppUiState, panel: LibrarySearchPanelState, sorting: LibraryTagSorting) {
    panel.update(
      sourceItems: result?.sourceItems ?? [], results: result?.visibleItems ?? [],
      filters: ui.selectedLibraryFilters, panels: ui.selectedLibraryFilterPanels,
      sorting: sorting, progress: result?.displayProgressByItemId ?? ui.displayProgressByItemId,
      localIDs: ui.locallyAvailableRemoteItemIds)
  }
}
