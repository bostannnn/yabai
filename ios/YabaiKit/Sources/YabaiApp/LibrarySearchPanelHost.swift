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
    sourceSearch = crossTab ? SourceSearch() : nil
    let origin = ui.topLevel
    searchOrigin = origin
    let controller = LibrarySearchPanelController()
    let current = { [weak self] in
      self?.search?.controller === controller && owner.routeState.topLevel == origin
        && owner.routeState.selectedSource == source && !owner.routeState.isReading
    }
    search = LibrarySearchPanelState(
      controller: controller,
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
        guard current() else { return }
        // A cross-tab preview has its own projection. Keep the hidden
        // library's query intact until the user chooses a destination.
        if !crossTab { owner.onLibrarySearchQueryChanged(value) }
        // Submit can arrive before SwiftUI delivers the owner's next onChange.
        self?.updateSearch(owner.uiState)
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
        case .ShowAll, .FilterByTag:
          if crossTab {
            owner.onLibrarySearchQueryChanged(panel.query)
            owner.openLibrarySource(source)
          }
        case .Open, .Cancel: break
        }
      })
    if crossTab { updateSearch(ui) }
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
    let preview = sourceSearch != nil
    clearSearchPanel()
    let ui = graph.owner.routeState
    if !preview, search.source == ui.selectedSource, textEquals(ui.selectedLibrarySearchQuery, search.query),
      !textEquals(search.query, search.controller.queryAtOpen)
    {
      graph.owner.onLibrarySearchQueryChanged(search.controller.queryAtOpen)
    }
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
    if let sourceSearch {
      sourceSearch.update(ui, frame: self, panel: search)
      return
    }
    search.update(
      sourceItems: ui.sourceItems,
      results: textEquals(search.query, ui.selectedLibrarySearchQuery) ? ui.visibleItems : [],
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
    // Blank search still needs the source projection for recent books and the full count.
    // Keep it off the main actor and invalidate it on the next query like a normal search.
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
