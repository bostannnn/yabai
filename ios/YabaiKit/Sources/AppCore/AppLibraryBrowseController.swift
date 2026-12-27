import CoreCommon
import CoreModel
import FeatureLibrary

@MainActor public final class AppLibraryBrowseController {
  private let browse: LibraryBrowseStateCoordinator
  private let writer = SerialWriter()

  public func showAllSearchResults(currentState: AppUiState, updateState: AppUiStateUpdater, query: String) {
    guard nonblank(query) != nil else { return }
    updateState { [browse] current in
      let source = current.selectedSource
      var next = current
      if !current.selectedLibraryFilters.isEmpty {
        next.suspendedFilters[source] = current.selectedLibraryFilters
      }
      let cleared = browse.clearFilters(currentState: current.toLibraryBrowseState(), selectedSource: source)
      return next.withLibraryBrowseState(
        browse.updateSearchQuery(currentState: cleared, selectedSource: source, query: query))
    }
  }

  public init(libraryBrowseStateCoordinator: LibraryBrowseStateCoordinator) {
    browse = libraryBrowseStateCoordinator
  }
  public func restoreState(updateState: AppUiStateUpdater) {
    let initial = browse.restoreState()
    updateState {
      var next = $0.withLibraryBrowseState(initial)
      next.libraryFiltersAside = nil
      next.suspendedFilters = [:]
      return next
    }
  }

  private func updateLibraryBrowseState(
    _ updateState: AppUiStateUpdater,
    _ transform: @escaping (LibraryBrowseState) -> LibraryBrowseState
  ) {
    updateState { $0.withLibraryBrowseState(transform($0.toLibraryBrowseState())) }
  }

  public func onLibraryFiltersChanged(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope,
    filters: LibraryFilterState,
    sourceType: SourceType? = nil, persist: Bool = true
  ) {
    // Resolve the page inside the reducer. A cross-tab search can already have
    // left the series while the root grid is still being computed.
    updateState { [browse, writer] current in
      let source = sourceType ?? current.selectedSource
      let inSeries = sourceType == nil && current.isSeriesBrowseActive
      var next = inSeries ? current : current.withFiltersBack()
      next.suspendedFilters[source] = nil
      if persist && !inSeries {
        writer.enqueue(on: scope) {
          try await browse.persistFilters(sourceType: source, filters: filters)
        }
      }
      return next.withLibraryBrowseState(browse.updateFilters(
        currentState: next.toLibraryBrowseState(), selectedSource: source, filters: filters))
    }
  }

  public func onLibrarySearchQueryChanged(
    currentState: AppUiState, updateState: AppUiStateUpdater, query: String
  ) {
    updateState { [browse] current in
      let source = current.selectedSource
      var next = current
      if nonblank(query) == nil, let restore = current.suspendedFilters[source] {
        next.suspendedFilters[source] = nil
        if current.selectedLibraryFilters.isEmpty { next.libraryFiltersBySource[source] = restore }
      }
      return next.withLibraryBrowseState(browse.updateSearchQuery(
        currentState: next.toLibraryBrowseState(), selectedSource: source, query: query))
    }
  }

  public func clearLibraryFilters(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope
  ) {
    onLibraryFiltersChanged(
      currentState: currentState, updateState: updateState, scope: scope, filters: .init())
  }

  public func onLibrarySortModeChanged(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope,
    sortMode: LibrarySortMode
  ) {
    let source = currentState.selectedSource
    if currentState.isSeriesBrowseActive {
      let unreadFirst = sortMode == LibrarySeriesOrder.UnreadFirst.mode
      guard unreadFirst != currentState.librarySeriesUnreadFirst else { return }
      updateLibraryBrowseState(updateState) { [browse] state in
        browse.updateSeriesUnreadFirst(currentState: state, unreadFirst: unreadFirst)
      }
      writer.enqueue(on: scope) { [browse] in try await browse.persistSeriesUnreadFirst(unreadFirst) }
      return
    }
    updateLibraryBrowseState(updateState) { [browse, writer] current in
      let next = browse.updateSortMode(currentState: current, selectedSource: source, sortMode: sortMode)
      let reversed = next.sortReversedBySource[source] == true
      writer.enqueue(on: scope) {
        try await browse.persistSortMode(sourceType: source, sortMode: sortMode, reversed: reversed)
      }
      return next
    }
  }
  public func onLibraryFilterPanelsChanged(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope,
    sourceType: SourceType, panels: [LibraryFilterPanel]
  ) {
    updateState { [browse, writer] current in
      let root = current.withFiltersBack()
      var state = root.toLibraryBrowseState()
      let suspended = root.suspendedFilters[sourceType]
      if let suspended { state.filtersBySource[sourceType] = suspended }
      let next = browse.updateFilterPanels(
        currentState: state, selectedSource: sourceType, panels: panels)
      writer.enqueue(on: scope) {
        try await browse.persistFilters(
          sourceType: sourceType, filters: next.filtersBySource[sourceType] ?? .init())
        try await browse.persistFilterPanels(sourceType: sourceType, panels: panels)
      }
      guard suspended != nil else { return root.withLibraryBrowseState(next) }
      // Only the saved picks change. Keep the current search and any series visit intact.
      var result = current
      result.libraryFilterPanelsBySource = next.filterPanelsBySource
      if result.libraryFiltersAside?.source == sourceType {
        result.libraryFiltersAside?.suspendedFilters = next.filtersBySource[sourceType]
      } else {
        result.suspendedFilters[sourceType] = next.filtersBySource[sourceType]
      }
      return result
    }
  }
  public func onLibraryGridCellSizeChanged(
    updateState: AppUiStateUpdater, scope: TaskScope, gridCellSizeDp: Int
  ) {
    let size = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp)
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.updateGridCellSizeDp(currentState: state, gridCellSizeDp: size)
    }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistGridCellSizeDp(gridCellSizeDp: size)
    }
  }
  public func onLibraryFadeReadItemsChanged(
    updateState: AppUiStateUpdater, scope: TaskScope, fadeReadItems: Bool
  ) {
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.updateFadeReadItems(currentState: state, fadeReadItems: fadeReadItems)
    }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistFadeReadItems(fadeReadItems: fadeReadItems)
    }
  }
  public func onLibraryCoverAsPrintedChanged(
    updateState: AppUiStateUpdater, scope: TaskScope, coverAsPrinted: Bool
  ) {
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.updateCoverAsPrinted(currentState: state, coverAsPrinted: coverAsPrinted)
    }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistCoverAsPrinted(coverAsPrinted: coverAsPrinted)
    }
  }
}
