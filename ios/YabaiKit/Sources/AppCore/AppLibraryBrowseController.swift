import CoreCommon
import CoreModel
import FeatureLibrary

@MainActor public final class AppLibraryBrowseController {
  private let browse: LibraryBrowseStateCoordinator
  private let writer = SerialWriter()
  // Show all is temporary, just like the query. Leave the persisted preferences intact.
  private var suspendedFilters: [SourceType: LibraryFilterState] = [:]

  public func showAllSearchResults(currentState: AppUiState, updateState: AppUiStateUpdater, query: String) {
    guard nonblank(query) != nil else { return }
    let source = currentState.selectedSource
    if !currentState.selectedLibraryFilters.isEmpty {
      suspendedFilters[source] = currentState.selectedLibraryFilters
    }
    updateLibraryBrowseState(updateState) { [browse] state in
      let cleared = browse.clearFilters(currentState: state, selectedSource: source)
      return browse.updateSearchQuery(currentState: cleared, selectedSource: source, query: query)
    }
  }
  public init(libraryBrowseStateCoordinator: LibraryBrowseStateCoordinator) {
    browse = libraryBrowseStateCoordinator
  }
  public func restoreState(updateState: AppUiStateUpdater) {
    let initial = browse.restoreState()
    updateState { $0.withLibraryBrowseState(initial) }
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
    let source = sourceType ?? currentState.selectedSource
    if !filters.isEmpty { suspendedFilters[source] = nil }
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.updateFilters(currentState: state, selectedSource: source, filters: filters)
    }
    guard persist else { return }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistFilters(sourceType: source, filters: filters)
    }
  }
  public func onLibrarySearchQueryChanged(
    currentState: AppUiState, updateState: AppUiStateUpdater, query: String
  ) {
    let source = currentState.selectedSource
    let restore = nonblank(query) == nil ? suspendedFilters.removeValue(forKey: source) : nil
    updateLibraryBrowseState(updateState) { [browse] state in
      let next = browse.updateSearchQuery(currentState: state, selectedSource: source, query: query)
      guard let restore, next.filtersBySource[source]?.isEmpty != false else { return next }
      return browse.updateFilters(currentState: next, selectedSource: source, filters: restore)
    }
  }
  public func clearLibraryFilters(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope
  ) {
    let source = currentState.selectedSource
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.clearFilters(currentState: state, selectedSource: source)
    }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistFilters(sourceType: source, filters: .init())
    }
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
    let next = browse.updateSortMode(
      currentState: currentState.toLibraryBrowseState(), selectedSource: source, sortMode: sortMode)
    updateLibraryBrowseState(updateState) { _ in next }
    let reversed = next.sortReversedBySource[source] == true
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistSortMode(sourceType: source, sortMode: sortMode, reversed: reversed)
    }
  }
  public func onLibraryFilterPanelsChanged(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope,
    sourceType: SourceType, panels: [LibraryFilterPanel]
  ) {
    let next = browse.updateFilterPanels(
      currentState: currentState.toLibraryBrowseState(), selectedSource: sourceType, panels: panels)
    updateLibraryBrowseState(updateState) { _ in next }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistFilters(
        sourceType: sourceType, filters: next.filtersBySource[sourceType] ?? .init())
      try await browse.persistFilterPanels(sourceType: sourceType, panels: panels)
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
