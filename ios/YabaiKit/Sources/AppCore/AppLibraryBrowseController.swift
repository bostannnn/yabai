import CoreCommon
import CoreModel
import FeatureLibrary

@MainActor public final class AppLibraryBrowseController {
  private let browse: LibraryBrowseStateCoordinator
  private let writer = SerialWriter()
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
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.updateSearchQuery(
        currentState: state, selectedSource: currentState.selectedSource, query: query)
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
    updateLibraryBrowseState(updateState) { [browse] state in
      browse.updateSortMode(currentState: state, selectedSource: source, sortMode: sortMode)
    }
    writer.enqueue(on: scope) { [browse] in
      try await browse.persistSortMode(sourceType: source, sortMode: sortMode)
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
