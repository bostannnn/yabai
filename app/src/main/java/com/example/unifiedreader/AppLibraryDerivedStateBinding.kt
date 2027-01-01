package com.example.unifiedreader

import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.LibraryDerivedState
import com.example.unifiedreader.feature.library.LibraryDerivedStateInput
import com.example.unifiedreader.feature.library.LibraryOrderedItemScope

/** Only the landing grid uses the saved order. Search and an open series have their own membership. */
internal fun AppUiState.coldStartGridOrder(): List<String>? {
    if (isSelectedSourceHydrated || isSeriesBrowseActive || selectedLibrarySearchQuery.isNotBlank()) return null
    return coldStartOrderedItemIdsBySource[selectedSource]?.takeIf { it.isNotEmpty() && items.isNotEmpty() }
}

internal fun AppUiState.toLibraryDerivedStateInput(): LibraryDerivedStateInput = LibraryDerivedStateInput(
    selectedSource = selectedSource,
    libraries = libraries,
    items = items,
    selectedLibraryFilters = selectedLibraryFilters,
    selectedLibrarySearchQuery = selectedLibrarySearchQuery,
    selectedLibrarySortMode = selectedLibrarySortMode,
    selectedLibrarySortReversed = selectedLibrarySortReversed,
    progressByItemId = progressByItemId,
    ratingByItemId = journalRatingByItemId(),
    downloadedRemoteItemIds = downloadedRemoteItemIds,
    locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds,
    downloadingRemoteItemIds = downloadingRemoteItemIds,
    selectedSeriesKeys = selectedSeriesKeys,
    // When the grid pages from Room AND there's no filter, skip the redundant in-memory sort for
    // `visibleItems` (M2). A filtered paged view still pages its grid from Room, but keeps `visibleItems`
    // as the filtered in-memory set (computed async) so its consumers stay correct.
    pagedGridActive = LibraryPagingFeature.isPageable(this) && selectedLibraryFilters.isEmpty,
    orderedItemScope = coldStartGridOrder()?.let { LibraryOrderedItemScope.coldStart(selectedSource, it) },
)

/** Per-item ratings drawn from the journal — the rating badge source for both the in-memory recompute
 *  and the paged-window badge resolver. */
internal fun AppUiState.journalRatingByItemId(): Map<String, Int> =
    journalSnapshot.entryByItemId.mapNotNull { (itemId, entry) ->
        entry.rating?.let { rating -> itemId to rating }
    }.toMap()

// Only a database-paged grid can show books beyond the startup projection.
internal val AppUiState.hasPagedSeed: Boolean
    get() = selectedSource.profile.libraryGridPagesFromDatabase && !isSelectedSourceHydrated

internal fun AppUiState.withLibraryDerivedState(
    derivedState: LibraryDerivedState,
): AppUiState = copy(
    sourceItems = derivedState.sourceItems,
    orderedGridSearchCatalog = derivedState.orderedGridSearchCatalog,
    selectedLibraryFilterFacets = derivedState.selectedLibraryFilterFacets,
    selectedSourceLibraryTitlesById = derivedState.selectedSourceLibraryTitlesById,
    displayProgressByItemId = derivedState.displayProgressByItemId,
    displayRatingByItemId = derivedState.displayRatingByItemId,
    displayPageCountByItemId = derivedState.pageCountByItemId,
    displayReadingStatusByItemId = derivedState.readingStatusByItemId,
    remoteDownloadActionAvailability = derivedState.remoteDownloadActionAvailability,
    libraryHasAllBadges = derivedState.hasAllBadges && !hasPagedSeed,
    visibleItems = derivedState.visibleItems,
    libraryBrowseContextKey = derivedState.libraryBrowseContextKey,
)

// A sparse change outside the startup seed leaves both projected maps unchanged.
internal fun AppUiState.windowReadingStatuses() =
    if (!hasPagedSeed || setAsideByItemId.isEmpty()) displayReadingStatusByItemId
    else setAsideByItemId + displayReadingStatusByItemId

/** Only reconcile the visible projection. Speculative warmup also uses withLibraryDerivedState. */
internal fun AppUiState.withPublishedLibraryDerivedState(derived: LibraryDerivedState): AppUiState =
    withLibraryDerivedState(derived).also(acceptedReadingStatuses::reconcile)

/**
 * [withLibraryDerivedState] for a quick compute, which leaves the download availability out. When
 * [previousState] showed the same server and series with all its badges, its availability (over every
 * item of the server, whatever the filters) is kept until the full compute lands, so the download
 * badges neither drop out nor need the paged grid's bounded lookup meanwhile.
 */
internal fun AppUiState.withQuickLibraryDerivedState(
    derivedState: LibraryDerivedState,
    previousState: AppUiState,
): AppUiState {
    val keepsAvailability = previousState.libraryHasAllBadges &&
        previousState.selectedSource == selectedSource &&
        previousState.selectedSeriesKeys == selectedSeriesKeys
    if (!keepsAvailability) return withPublishedLibraryDerivedState(derivedState)
    return withPublishedLibraryDerivedState(
        derivedState.copy(
            remoteDownloadActionAvailability = previousState.remoteDownloadActionAvailability,
            hasAllBadges = true,
        ),
    )
}
