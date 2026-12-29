import AppCore
import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

extension PhoneFrame {
  /// `button` is the pressed button on the screen: the field grows out of it.
  /// `words`: Lists hands its own over, and their results come before the keyboard.
  func openSearch(from button: CGRect? = nil, words: String? = nil) {
    let owner = graph.owner
    let ui = owner.uiState
    guard ui.topLevel == .Library, !ui.isReading, search == nil else { return }
    let source = ui.selectedSource
    if sourceSearch?.source != source { sourceSearch = SourceSearch(source: source) }
    let controller = LibrarySearchPanelController()
    let current = { [weak self] in
      self?.search?.controller === controller && owner.routeState.topLevel == .Library
        && owner.routeState.selectedSource == source && !owner.routeState.isReading
    }
    let adding = library.lists.adding
    let picks: LibrarySearchPanelState.Picks? = adding.isAdding
      ? .init(contains: adding.contains) { [weak self] item in
        guard current(), let self, adding.toggleSearchResult(item) else { return }
        if let screen = libraryPage { adding.seed(screen, tip: library.tip) }
      } : nil
    let panel = LibrarySearchPanelState(
      controller: controller,
      query: ui.selectedLibrarySearchQuery, source: ui.selectedSource,
      sourceItems: [], results: [],
      contextTitle: ui.selectedLibraryContextTitle,
      isSeriesBrowseActive: ui.isSeriesBrowseActive,
      filters: ui.selectedLibraryFilters,
      panels: ui.selectedLibraryFilterPanels,
      sorting: graph.tags.sortings?[ui.selectedSource] ?? .init(),
      progress: ui.displayProgressByItemId, localIDs: ui.locallyAvailableRemoteItemIds,
      resultsReady: false, picks: picks, origin: button,
      coverURL: owner.coverImageUrlFor, onCoverVisible: owner.ensureCoverCached, library: library.home,
      onQueryChanged: { [weak self] _ in
        if current() { self?.updateSearch(owner.uiState) }
      },
      onOpenItem: { item in
        if current() { owner.onItemSelected(item) }
      },
      onClosed: { [weak self] outcome in
        guard let self, let panel = self.search, panel.controller === controller else { return }
        let canNavigate = current()
        // Cancel has already gone back into its button. Any other way out leaves the new page behind the sheet.
        withAnimation(AppMotion.effects) { self.clearSearchPanel() }
        guard canNavigate else { return }
        switch outcome {
        case .ShowAll: owner.showAllSearchResults(panel.query)
        case .FilterByTag(let chip):
          if chip.filterPanel != nil { library.applyFilters(panel.filters, ofLibrary: nil) }
          owner.onLibrarySearchQueryChanged("")
        case .Open, .Cancel: break
        }
      })
    search = panel
    if let words { panel.setQuery(words) } else { panel.requestFocus() }
    updateSearch(ui)
  }

  /// The last row in Lists: the same words in the whole library.
  func searchLibrary(_ words: String) {
    let owner = graph.owner
    guard owner.uiState.topLevel == .Lists, nonblank(words) != nil else { return }
    cancelSearch()
    let source = owner.uiState.selectedSource
    wordsForLibrary = (source, words)
    owner.openLibrarySource(source)
    // An older search on the grid gives way, and its filters come back.
    if nonblank(owner.uiState.selectedLibrarySearchQuery) != nil { owner.onLibrarySearchQueryChanged("") }
    searchWaitingWords(owner.uiState)
  }

  /// Opened for the first time, the Library can still be waiting for its shelves. Lists stays on the screen until then.
  private func searchWaitingWords(_ ui: AppUiState) {
    guard let (source, words) = wordsForLibrary else { return }
    let lists = library.lists
    if ui.topLevel == .Lists, !ui.isReading, lists.state.searching, !lists.pagePushed { return }
    wordsForLibrary = nil
    if ui.selectedSource == source { openSearch(words: words) }
  }

  private func clearSearchPanel() {
    sourceSearch?.cancel()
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
    searchWaitingWords(ui)
    guard let search else {
      if sourceSearch?.releaseOnClose == true { releaseIdleSearch() }
      return
    }
    guard search.source == ui.selectedSource, ui.topLevel == .Library, !ui.isReading,
      search.isSeries == ui.isSeriesBrowseActive else {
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
    let series = ui.isSeriesBrowseActive
    let title = series ? ui.selectedLibraryContextTitle : nil
    let request = input
    job = frame.graph.ownerScope.launch { [weak self, weak frame, weak panel, computer] in
      try Task.checkCancellation()
      let result = try await computer.compute(request)
      try Task.checkCancellation()
      let recent = nonblank(request.selectedLibrarySearchQuery) == nil
        ? series ? result.sourceItems.sortedInCanonicalSeriesIssueOrder()
          : LibrarySearchPanelState.recentBooks(result.sourceItems, source: request.selectedSource,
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

/// Search lies over the page it was opened on. That page keeps its place and its size, also
/// while the keyboard is still leaving after Cancel: nothing on it is typed into.
struct LibrarySearchLayer: ViewModifier {
  let frame: PhoneFrame
  let series: Bool

  func body(content: Content) -> some View {
    let panel = frame.search.flatMap { $0.isSeries == series ? $0 : nil }
    content
      .accessibilityHidden(panel != nil)
      .ignoresSafeArea(.keyboard, edges: .bottom)
      .overlay {
        if let panel {
          LibrarySearchPanel(state: panel, booksHidden: frame.library.shelves.hidden)
            .id(ObjectIdentifier(panel))
            .transition(.asymmetric(insertion: .identity, removal: .opacity))
            .appInternalBackAction(enabled: true) { panel.leave(.Cancel) }
        }
      }
  }
}
