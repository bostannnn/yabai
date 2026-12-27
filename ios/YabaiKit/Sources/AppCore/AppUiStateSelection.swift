import CoreModel
import FeatureLibrary

extension AppUiState {
  public var selectedLibraryFilters: LibraryFilterState {
    libraryFiltersBySource[selectedSource] ?? LibraryFilterState()
  }

  public var selectedLibrarySearchQuery: String { librarySearchQueriesBySource[selectedSource] ?? "" }

  public var selectedLibrarySortReversed: Bool { librarySortReversedBySource[selectedSource] ?? false }
  public var selectedLibrarySortMode: LibrarySortMode {
    librarySortsBySource[selectedSource] ?? defaultLibrarySortMode
  }

  public var selectedLibraryFilterPanels: [LibraryFilterPanel] {
    resolveLibraryFilterPanels(
      sourceType: selectedSource, preferredPanels: libraryFilterPanelsBySource[selectedSource])
  }

  public var isSelectedSourceHydrated: Bool { hydratedSources.contains(selectedSource) }

  public var seriesFilesKnown: Bool {
    guard let first = sourceItems.first, isSelectedSourceHydrated,
      !selectedSource.profile.downloadFormats.isEmpty else { return false }
    return isRemoteItemLocalStateKnown
      || remoteItemLocalStateKnownSourceLibraryScopeIds.contains(first.remoteItemLocalStateSourceLibraryScopeId())
  }

  public var libraryScrollContextKey: String {
    isSeriesBrowseActive ? "\(libraryBrowseContextKey)|unreadFirst=\(librarySeriesUnreadFirst)" : libraryBrowseContextKey
  }

  public var isSelectedLibraryLocalAvailabilityPending: Bool {
    selectedSource != .LOCAL && selectedLibraryFilters.fileLocations.contains(.LOCAL)
      && !isSelectedLibraryRemoteItemLocalStateKnown
  }

  private var isSelectedLibraryRemoteItemLocalStateKnown: Bool {
    let required = selectedLibraryRemoteItemLocalStateSourceLibraryScopeIds()
    return isRemoteItemLocalStateKnown
      || (!required.isEmpty && required.allSatisfy(remoteItemLocalStateKnownSourceLibraryScopeIds.contains))
  }

  private func selectedLibraryRemoteItemLocalStateSourceLibraryScopeIds() -> ModelStringSet {
    guard selectedSource != .LOCAL else { return [] }
    let libraries = selectedLibraryFilters.libraries
    var required = ModelStringSet()
    for item in items where item.sourceType == selectedSource {
      if libraries.isEmpty || libraries.contains(item.libraryId) {
        required.insert(item.remoteItemLocalStateSourceLibraryScopeId())
      }
    }
    return required
  }

  public var isSeriesBrowseActive: Bool {
    selectedSource.profile.seriesGrouping != nil && selectedSeriesKeys[selectedSource] != nil
  }

  private var matchesReaderItem: Bool {
    guard let selectedItemId, let selectedReaderItem else { return false }
    return textEquals(selectedReaderItem.id, selectedItemId)
  }

  package var hasSelectedItem: Bool { selectedIndex != nil || matchesReaderItem }

  public var selectedItem: ReadableItem? {
    if let selectedIndex, items.indices.contains(selectedIndex) { return items[selectedIndex] }
    return matchesReaderItem ? selectedReaderItem : nil
  }

  public func selectedSeriesTitle(sourceType: SourceType) -> String? {
    guard let key = selectedSeriesKeys[sourceType],
      let item = items.first(where: { $0.sourceType == sourceType && $0.belongsToSeries(key) })
    else { return nil }
    return nonblank(item.comicMetadata?.series) ?? item.title
  }

  public var selectedSeriesTitle: String? { selectedSeriesTitle(sourceType: selectedSource) }
  public var selectedLibraryContextTitle: String? {
    guard isSeriesBrowseActive else { return nil }
    let first = sourceItems.first
    return nonblank(first?.comicMetadata?.series) ?? nonblank(first?.bookMetadata?.seriesName)
      ?? selectedSeriesTitle ?? "Series"
  }

  public var shouldShowLibraryShelves: Bool {
    shouldReserveLibraryShelvesSlot && (libraryShelvesState.hasContent || libraryShelvesState.isLoading)
  }

  public var shouldReserveLibraryShelvesSlot: Bool {
    nonblank(selectedLibrarySearchQuery) == nil && !isSeriesBrowseActive
  }

  public var selectedSourceConnectivity: SourceConnectivityState {
    sourceConnectivityBySource[selectedSource] ?? .Unknown
  }
}
