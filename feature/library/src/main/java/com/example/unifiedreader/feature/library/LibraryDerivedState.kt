package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

data class LibraryDerivedStateInput(
    val selectedSource: SourceType,
    val libraries: List<Library>,
    val items: List<ReadableItem>,
    val selectedLibraryFilters: LibraryFilterState = LibraryFilterState(),
    val selectedLibrarySearchQuery: String = "",
    val selectedLibrarySortMode: LibrarySortMode = defaultLibrarySortMode,
    val selectedLibrarySortReversed: Boolean = false,
    val progressByItemId: Map<String, ItemProgressSummary> = emptyMap(),
    val ratingByItemId: Map<String, Int> = emptyMap(),
    val downloadedRemoteItemIds: Set<String> = emptySet(),
    val locallyAvailableRemoteItemIds: Set<String> = emptySet(),
    val downloadingRemoteItemIds: Set<String> = emptySet(),
    val selectedSeriesKeys: Map<SourceType, String> = emptyMap(),
    val orderedItemScope: LibraryOrderedItemScope? = null,
    // When true, the grid is served by Room paging, so the in-memory last-read/date-added sort for
    // `visibleItems` is redundant (Room already sorts the window). The computer then leaves
    // `visibleItems` as the unsorted source set — same membership, no per-progress-update re-sort.
    // A pure function of the other keyed inputs (source/sort/filters/search/scope), so it doesn't
    // affect cache identity.
    val pagedGridActive: Boolean = false,
)

// A saved grid order can be partial and contain synthetic series ids. The index already
// holds the full roots (or the open series' issues), even before hydration finishes.
internal fun LibraryDerivedStateInput.searchCatalogForOrderedGrid(index: LibrarySourceIndex): LibrarySearchCatalog? =
    if (orderedItemScope == null) null else LibrarySearchCatalog(index.sourceItems(selectedSource, selectedSeriesKeys))

data class LibraryDerivedState(
    val sourceItems: List<ReadableItem> = emptyList(),
    val orderedGridSearchCatalog: LibrarySearchCatalog? = null,
    val selectedLibraryFilterFacets: LibraryFilterFacets = LibraryFilterFacets(),
    val selectedSourceLibraryTitlesById: Map<String, String> = emptyMap(),
    val displayProgressByItemId: Map<String, ItemProgressSummary> = emptyMap(),
    val displayRatingByItemId: Map<String, LibraryRatingBadgeState> = emptyMap(),
    // Each grid item's length in pages (a series tile's is all its issues); unknown ones are left out.
    val pageCountByItemId: Map<String, Int> = emptyMap(),
    // Each grid item's reading status (a series tile's is worked out from all its issues), as filtered and counted.
    val readingStatusByItemId: Map<String, LibraryReadingStatus> = emptyMap(),
    val remoteDownloadActionAvailability: RemoteDownloadActionAvailability = RemoteDownloadActionAvailability(),
    val visibleItems: List<ReadableItem> = emptyList(),
    val libraryBrowseContextKey: String = "",
    // False from [LibraryDerivedStateComputer.computeQuick], which leaves the download availability out:
    // until a full compute lands, the paged grid fills the on-screen badges from bounded sources.
    val hasAllBadges: Boolean = true,
)
