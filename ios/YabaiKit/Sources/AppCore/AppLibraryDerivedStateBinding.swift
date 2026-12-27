import CoreModel
import FeatureLibrary

extension AppUiState {
  public func toLibraryDerivedStateInput() -> LibraryDerivedStateInput {
    let order = coldStartOrderedItemIdsBySource[selectedSource].flatMap { ids in
      !isSeriesBrowseActive && !isSelectedSourceHydrated && !ids.isEmpty
        ? LibraryOrderedItemScope(key: "coldstart:\(selectedSource.rawValue)", itemIds: ids) : nil
    }
    return LibraryDerivedStateInput(
      selectedSource: selectedSource, libraries: libraries, items: items,
      selectedLibraryFilters: selectedLibraryFilters,
      selectedLibrarySearchQuery: selectedLibrarySearchQuery,
      selectedLibrarySortMode: selectedLibrarySortMode, selectedLibrarySortReversed: selectedLibrarySortReversed,
      progressByItemId: progressByItemId,
      ratingByItemId: journalRatingByItemId(), downloadedRemoteItemIds: downloadedRemoteItemIds,
      locallyAvailableRemoteItemIds: locallyAvailableRemoteItemIds,
      downloadingRemoteItemIds: downloadingRemoteItemIds, selectedSeriesKeys: selectedSeriesKeys,
      orderedItemScope: order,
      pagedGridActive: LibraryPagingFeature.isPageable(self) && selectedLibraryFilters.isEmpty)
  }
  public func journalRatingByItemId() -> ModelStringMap<Int> {
    journalSnapshot.entryByItemId.associateNotNull { id, entry in entry.rating.map { (id, $0) } }
  }
  public func withLibraryDerivedState(_ derived: LibraryDerivedState) -> Self {
    var result = self
    result.sourceItems = derived.sourceItems
    result.selectedLibraryFilterFacets = derived.selectedLibraryFilterFacets
    result.selectedSourceLibraryTitlesById = derived.selectedSourceLibraryTitlesById
    result.displayProgressByItemId = derived.displayProgressByItemId
    result.displayRatingByItemId = derived.displayRatingByItemId
    result.displayPageCountByItemId = derived.pageCountByItemId
    result.displayReadingStatusByItemId = derived.readingStatusByItemId
    result.remoteDownloadActionAvailability = derived.remoteDownloadActionAvailability
    result.libraryHasAllBadges = derived.hasAllBadges
    result.visibleItems = derived.visibleItems
    result.libraryBrowseContextKey = derived.libraryBrowseContextKey
    return result
  }
  public func withQuickLibraryDerivedState(_ derived: LibraryDerivedState, previousState: Self)
    -> Self
  {
    var result = withLibraryDerivedState(derived)
    if previousState.libraryHasAllBadges, previousState.selectedSource == selectedSource,
      previousState.seriesKeysForPresentation == seriesKeysForPresentation
    {
      result.remoteDownloadActionAvailability = previousState.remoteDownloadActionAvailability
      result.libraryHasAllBadges = true
    }
    return result
  }
}
