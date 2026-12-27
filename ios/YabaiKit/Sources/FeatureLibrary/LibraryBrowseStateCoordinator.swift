import CoreModel

public struct LibraryBrowseState: Hashable, Sendable, ModelCopying {
  public var filtersBySource: ModelOrderedMap<SourceType, LibraryFilterState>
  public var searchQueriesBySource: ModelOrderedMap<SourceType, String>
  public var sortsBySource: ModelOrderedMap<SourceType, LibrarySortMode>
  public var sortReversedBySource: ModelOrderedMap<SourceType, Bool>
  public var filterPanelsBySource: ModelOrderedMap<SourceType, [LibraryFilterPanel]>
  public var gridCellSizeDp: Int
  public var fadeReadItems: Bool
  public var seriesUnreadFirst: Bool
  public var coverAsPrinted: Bool
  public init(
    filtersBySource: ModelOrderedMap<SourceType, LibraryFilterState> = [:],
    searchQueriesBySource: ModelOrderedMap<SourceType, String> = [:],
    sortsBySource: ModelOrderedMap<SourceType, LibrarySortMode> = [:],
    sortReversedBySource: ModelOrderedMap<SourceType, Bool> = [:],
    filterPanelsBySource: ModelOrderedMap<SourceType, [LibraryFilterPanel]> = [:],
    gridCellSizeDp: Int = defaultLibraryGridCellSizeDp, fadeReadItems: Bool = false,
    seriesUnreadFirst: Bool = true,
    coverAsPrinted: Bool = false
  ) {
    self.filtersBySource = filtersBySource
    self.searchQueriesBySource = searchQueriesBySource
    self.sortsBySource = sortsBySource
    self.sortReversedBySource = sortReversedBySource
    self.filterPanelsBySource = filterPanelsBySource
    self.gridCellSizeDp = gridCellSizeDp
    self.fadeReadItems = fadeReadItems
    self.seriesUnreadFirst = seriesUnreadFirst
    self.coverAsPrinted = coverAsPrinted
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.filtersBySource == rhs.filtersBySource
      && ModelOrderedMap(lhs.searchQueriesBySource.map { ($0.key, textKey($0.value)) })
        == ModelOrderedMap(rhs.searchQueriesBySource.map { ($0.key, textKey($0.value)) })
      && lhs.sortsBySource == rhs.sortsBySource
      && lhs.sortReversedBySource == rhs.sortReversedBySource
      && lhs.filterPanelsBySource == rhs.filterPanelsBySource
      && lhs.gridCellSizeDp == rhs.gridCellSizeDp && lhs.fadeReadItems == rhs.fadeReadItems
      && lhs.seriesUnreadFirst == rhs.seriesUnreadFirst
      && lhs.coverAsPrinted == rhs.coverAsPrinted
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(filtersBySource)
    hasher.combine(ModelOrderedMap(searchQueriesBySource.map { ($0.key, textKey($0.value)) }))
    hasher.combine(sortsBySource)
    hasher.combine(sortReversedBySource)
    hasher.combine(filterPanelsBySource)
    hasher.combine(gridCellSizeDp)
    hasher.combine(fadeReadItems)
    hasher.combine(seriesUnreadFirst)
    hasher.combine(coverAsPrinted)
  }
}

public final class LibraryBrowseStateCoordinator: Sendable {
  private let preferencesStore: any LibraryBrowsePreferencesStore
  public init(preferencesStore: any LibraryBrowsePreferencesStore) {
    self.preferencesStore = preferencesStore
  }
  public func restoreState(currentSearchQueriesBySource: ModelOrderedMap<SourceType, String> = [:])
    -> LibraryBrowseState
  {
    let p = preferencesStore.preferencesFlow.value
    return LibraryBrowseState(
      filtersBySource: p.filtersBySource, searchQueriesBySource: currentSearchQueriesBySource,
      sortsBySource: p.sortsBySource, sortReversedBySource: p.sortReversedBySource,
      filterPanelsBySource: p.filterPanelsBySource,
      gridCellSizeDp: p.gridCellSizeDp, fadeReadItems: p.fadeReadItems,
      seriesUnreadFirst: p.seriesUnreadFirst, coverAsPrinted: p.coverAsPrinted)
  }
  public func clearFilters(currentState: LibraryBrowseState, selectedSource: SourceType)
    -> LibraryBrowseState
  {
    updateFilters(
      currentState: currentState, selectedSource: selectedSource, filters: LibraryFilterState())
  }
  public func updateFilterPanels(
    currentState: LibraryBrowseState, selectedSource: SourceType, panels: [LibraryFilterPanel]
  ) -> LibraryBrowseState {
    let resolved = resolveLibraryFilterPanels(sourceType: selectedSource, preferredPanels: panels)
    let visible =
      currentState.filtersBySource[selectedSource].map { filters in
        let kept = filters.libraryView(selectedSource).filterPanel
        return filters.visibleInPanels(resolved + [kept].compactMap { $0 })
      }
      ?? LibraryFilterState()
    return currentState.copy {
      $0.filtersBySource = $0.filtersBySource.updatedFilters(
        sourceType: selectedSource, filters: visible)
      $0.filterPanelsBySource = $0.filterPanelsBySource.updatedFilterPanels(
        sourceType: selectedSource, panels: resolved)
    }
  }
  public func updateFilters(
    currentState: LibraryBrowseState, selectedSource: SourceType, filters: LibraryFilterState
  ) -> LibraryBrowseState {
    currentState.copy {
      $0.filtersBySource = $0.filtersBySource.updatedFilters(
        sourceType: selectedSource, filters: filters)
    }
  }
  public func updateSearchQuery(
    currentState: LibraryBrowseState, selectedSource: SourceType, query: String
  ) -> LibraryBrowseState {
    currentState.copy {
      $0.searchQueriesBySource = $0.searchQueriesBySource.updatedSearchQuery(
        sourceType: selectedSource, query: query)
    }
  }
  public func updateSortMode(
    currentState: LibraryBrowseState, selectedSource: SourceType, sortMode: LibrarySortMode
  ) -> LibraryBrowseState {
    currentState.copy {
      let same = (currentState.sortsBySource[selectedSource] ?? defaultLibrarySortMode) == sortMode
      $0.sortReversedBySource[selectedSource] = same && currentState.sortReversedBySource[selectedSource] != true ? true : nil
      $0.sortsBySource = $0.sortsBySource.updatedSortMode(
        sourceType: selectedSource, sortMode: sortMode)
    }
  }
  public func updateGridCellSizeDp(currentState: LibraryBrowseState, gridCellSizeDp: Int)
    -> LibraryBrowseState
  { currentState.copy { $0.gridCellSizeDp = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp) } }
  public func updateSeriesUnreadFirst(currentState: LibraryBrowseState, unreadFirst: Bool) -> LibraryBrowseState {
    currentState.copy { $0.seriesUnreadFirst = unreadFirst }
  }
  public func persistSeriesUnreadFirst(_ unreadFirst: Bool) async throws {
    try await preferencesStore.setSeriesUnreadFirst(unreadFirst)
  }
  public func updateFadeReadItems(currentState: LibraryBrowseState, fadeReadItems: Bool)
    -> LibraryBrowseState
  { currentState.copy { $0.fadeReadItems = fadeReadItems } }
  public func updateCoverAsPrinted(currentState: LibraryBrowseState, coverAsPrinted: Bool)
    -> LibraryBrowseState
  { currentState.copy { $0.coverAsPrinted = coverAsPrinted } }
  public func persistFilters(sourceType: SourceType, filters: LibraryFilterState) async throws {
    try await preferencesStore.setFilters(sourceType: sourceType, filters: filters)
  }
  public func persistSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool = false) async throws {
    try await preferencesStore.setSortMode(sourceType: sourceType, sortMode: sortMode, reversed: reversed)
  }
  public func persistFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws
  { try await preferencesStore.setFilterPanels(sourceType: sourceType, panels: panels) }
  public func persistGridCellSizeDp(gridCellSizeDp: Int) async throws {
    try await preferencesStore.setGridCellSizeDp(gridCellSizeDp: gridCellSizeDp)
  }
  public func persistFadeReadItems(fadeReadItems: Bool) async throws {
    try await preferencesStore.setFadeReadItems(fadeReadItems: fadeReadItems)
  }
  public func persistCoverAsPrinted(coverAsPrinted: Bool) async throws {
    try await preferencesStore.setCoverAsPrinted(coverAsPrinted: coverAsPrinted)
  }
}
extension ModelOrderedMap where Key == SourceType, Value == LibraryFilterState {
  internal func updatedFilters(sourceType: SourceType, filters: LibraryFilterState) -> Self {
    var result = self
    result[sourceType] = filters.isEmpty ? nil : filters
    return result
  }
}
extension ModelOrderedMap where Key == SourceType, Value == LibrarySortMode {
  internal func updatedSortMode(sourceType: SourceType, sortMode: LibrarySortMode) -> Self {
    var result = self
    result[sourceType] = sortMode == defaultLibrarySortMode ? nil : sortMode
    return result
  }
}
extension ModelOrderedMap where Key == SourceType, Value == String {
  internal func updatedSearchQuery(sourceType: SourceType, query: String) -> Self {
    var result = self
    result[sourceType] = query
    return result
  }
}
extension ModelOrderedMap where Key == SourceType, Value == [LibraryFilterPanel] {
  internal func updatedFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) -> Self {
    let resolved = resolveLibraryFilterPanels(sourceType: sourceType, preferredPanels: panels)
    var result = self
    result[sourceType] = resolved == defaultVisibleLibraryFilterPanels(sourceType) ? nil : resolved
    return result
  }
}
