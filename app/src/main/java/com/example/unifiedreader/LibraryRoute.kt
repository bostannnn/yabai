package com.example.unifiedreader

import android.animation.ValueAnimator
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.paging.PagingData
import com.example.unifiedreader.core.model.LibraryAlphabetSection
import com.example.unifiedreader.core.model.LibraryBrowseChip
import com.example.unifiedreader.core.model.filterPanel
import com.example.unifiedreader.core.model.filteringBy
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.feature.library.LocalLibraryPileReturn
import com.example.unifiedreader.feature.library.LibraryFilterListMode
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryItemListMembership
import com.example.unifiedreader.feature.library.LibraryReadingOrderCard
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryScrollPosition
import com.example.unifiedreader.feature.library.LibrarySourcePush
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.LibraryWindowBadges
import com.example.unifiedreader.feature.library.libraryCatalogKind
import com.example.unifiedreader.feature.library.rememberPreviousLibrary
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.journal.readingTimeLeftMillis
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import kotlinx.coroutines.flow.Flow

@Suppress("LongMethod") // The existing detekt exemption for this route is tied to its old signature.
@Composable
internal fun LibraryRoute(
    uiState: AppUiState,
    viewMode: LibraryViewMode,
    pagedGridFlow: Flow<PagingData<ReadableItem>>? = null, seriesStackResolver: SeriesStackResolver? = null,
    pagedWindowBadgeResolver: (suspend (List<ReadableItem>) -> LibraryWindowBadges)? = null,
    pagedAlphabetSectionsProvider: ((LibrarySortMode) -> Flow<List<LibraryAlphabetSection>>)? = null,
    browseContextKey: String,
    initialScrollPosition: LibraryScrollPosition,
    scrollToTopRequest: Long,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onPrepareCoverSource: (SourceType) -> Unit,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onCoverViewportScrollingChanged: (Boolean) -> Unit,
    onScrollPositionChanged: (LibraryScrollPosition) -> Unit,
    isDownloadSelectionMode: Boolean,
    selectedDownloadItemIds: List<String>,
    onDownloadSelectionModeChanged: (Boolean) -> Unit,
    onSelectedDownloadItemIdsChanged: (List<String>) -> Unit,
    onSelectableDownloadItemsChanged: (List<ReadableItem>) -> Unit,
    onItemSelected: (ReadableItem) -> Unit,
    seriesReadingDirectionFor: (ReadableItem) -> ComicReadingDirection?,
    onSeriesDirectionSelected: (ReadableItem, ComicReadingDirection) -> Unit,
    seriesReaderModeFor: (ReadableItem) -> ComicReaderMode?,
    onSeriesReaderModeSelected: (ReadableItem, ComicReaderMode) -> Unit,
    onDeleteImportedItem: (ReadableItem) -> Unit,
    onDownloadRemoteItem: (ReadableItem) -> Unit,
    onDownloadSeries: (List<ReadableItem>) -> Unit = {},
    sizeOf: suspend (List<ReadableItem>) -> Long? = { null },
    onDeleteRemoteLocalFile: (ReadableItem) -> Unit,
    onSetReadStatus: (ReadableItem, Boolean) -> Unit,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
    // Null when that screen leaves, so the bar falls back to the default for the next one.
    onScrolledChanged: (browseContextKey: String, scrolled: Boolean?) -> Unit,
    onImportLocalFile: () -> Unit,
    // Connect on an empty library: that server's connect page, or every choice from Local (null).
    onConnectSource: (SourceType?) -> Unit,
    onRetrySourceConnection: () -> Unit,
    onSyncLibrary: () -> Unit,
    onSortModeChanged: (LibrarySortMode) -> Unit,
    onViewModeChanged: (LibraryViewMode) -> Unit,
    onGridCellSizeDpChanged: (Int) -> Unit,
    onFadeReadItemsChanged: (Boolean) -> Unit,
    onCoverAsPrintedChanged: (Boolean) -> Unit = {},
    showSortControl: Boolean,
    // The library's search, cleared when a tag it names becomes a filter.
    onLibrarySearchQueryChanged: (String) -> Unit = {},
    // A book page asked for from elsewhere (the journal), opened once the book is in this library.
    // The book page's Add to list; null where there are no lists.
    onAddToList: ((ReadableItem) -> Unit)? = null,
    // The book page's In your lists, and opening one of them.
    listsContaining: (ReadableItem) -> List<LibraryItemListMembership> = { emptyList() },
    onOpenList: (String) -> Unit = {},
    // The pile puts the reading order's next book first.
    readingOrderCard: LibraryReadingOrderCard? = null,
    // Save as list in Filters.
    onSaveFiltersAsList: ((LibraryFilterState) -> Unit)? = null,
    // The library opened for a list: Filters' own title and buttons, a request to open them, any book pickable.
    filterListMode: LibraryFilterListMode? = null,
    filterPanelRequest: Int = 0,
    selectAnyItem: Boolean = false,
    bookPageRequest: String? = null,
    onBookPageRequestHandled: () -> Unit = {},
    contentTopInset: Dp = 0.dp,
    modifier: Modifier = Modifier,
    onOpenDownloads: (() -> Unit)? = null,
) {
    val pileReturn = LocalLibraryPileReturn.current
    // A series has filters of its own, which are no view of the library.
    val leavesView = { filters: LibraryFilterState ->
        if (!uiState.isSeriesBrowseActive) pileReturn?.picked(uiState.selectedSource, uiState.selectedLibraryFilters, filters)
    }
    val pickFilters = { filters: LibraryFilterState ->
        leavesView(filters)
        onFilterStateChanged(filters)
    }
    LaunchedEffect(uiState.selectedSource) {
        onPrepareCoverSource(uiState.selectedSource)
    }
    // The book page opened by a cover's "•••" or the pile's Details, with the pages opened
    // from its rows of covers on top: Back returns to the book before, × closes them all.
    var bookPageStack by rememberSaveable { mutableStateOf<List<String>>(emptyList()) }
    val bookPageItemId = bookPageStack.lastOrNull()
    LaunchedEffect(bookPageRequest, uiState.sourceItems, uiState.items) {
        val requested = bookPageRequest ?: return@LaunchedEffect
        if (uiState.sourceItems.any { it.id == requested } || uiState.items.any { it.id == requested }) {
            bookPageStack = listOf(requested)
            onBookPageRequestHandled()
        }
    }
    val sourceUnreachable = rememberSourceUnreachable(uiState)
    fun itemActionContextFor(state: AppUiState) = LibraryItemActionContext(
        progressByItemId = state.displayProgressByItemId,
        locallyAvailableItemIds = state.locallyAvailableRemoteItemIds,
        downloadableItemIds = state.remoteDownloadActionAvailability.downloadableItemIds,
        deletableDownloadedItemIds = state.remoteDownloadActionAvailability.deletableDownloadedItemIds,
        downloadingItemIds = state.remoteDownloadActionAvailability.activeDownloadingItemIds,
        sourceUnreachable = sourceUnreachable,
        seriesReadingDirectionFor = seriesReadingDirectionFor,
        onSeriesDirectionSelected = onSeriesDirectionSelected,
        seriesReaderModeFor = seriesReaderModeFor,
        onSeriesReaderModeSelected = onSeriesReaderModeSelected,
        onDownloadItem = onDownloadRemoteItem,
        onDeleteDownloadedItem = onDeleteRemoteLocalFile,
        onSetReadStatus = onSetReadStatus,
        onOpenItemPage = { item -> bookPageStack = listOf(item.id) },
        onAddToList = onAddToList,
        listsContaining = listsContaining,
        onOpenList = onOpenList,
        onOpenDownloads = onOpenDownloads?.let { show ->
            {
                bookPageStack = emptyList()
                show()
            }
        },
    )
    val screen = libraryScreenKey(uiState)
    val previous = rememberPreviousLibrary(screen.source)
    val currentFrame = LibraryRouteFrame(
        uiState = uiState,
        viewMode = viewMode,
        pagedGridFlow = pagedGridFlow,
        browseContextKey = browseContextKey,
        initialScrollPosition = initialScrollPosition,
        scrollToTopRequest = scrollToTopRequest,
        isDownloadSelectionMode = isDownloadSelectionMode,
        selectedDownloadItemIds = selectedDownloadItemIds,
        showSortControl = showSortControl,
    )
    AppScreenHost(
        screen = screen,
        frame = currentFrame,
        transitionFor = { from, to -> libraryScreenTransition(from, to, ValueAnimator.areAnimatorsEnabled()) },
        modifier = modifier.fillMaxSize(),
    ) { shownScreen, frame -> LibraryPage { listSlidesUp ->
        LibrarySourcePush(previous, screen.source, uiState.sourceOrder, listSlidesUp) {
            val journalSnapshot = frame.uiState.journalSnapshot
            val readingTimeLeftMillis = remember(journalSnapshot) {
                { item: ReadableItem, progress: ItemProgressSummary ->
                    journalSnapshot.readingTimeLeftMillis(item.id, progress.fraction)
                }
            }
            val catalogKind = remember(
                frame.uiState.isSeriesBrowseActive,
                frame.uiState.sourceItems,
            ) { frame.uiState.libraryCatalogKind() }
            val series = rememberLibrarySeriesPage(frame.uiState, onDownloadSeries, sizeOf, onOpenDownloads)
            val pile = rememberLibraryPile(frame.uiState, readingOrderCard, readingTimeLeftMillis)
            DisposableEffect(frame.browseContextKey) {
                onDispose { onScrolledChanged(frame.browseContextKey, null) }
            }
            LibraryScreen(
                contentTopInset = contentTopInset,
                series = series,
                onScrolledChanged = { scrolled -> onScrolledChanged(frame.browseContextKey, scrolled) },
                selectedSource = frame.uiState.selectedSource,
                browseContextKey = frame.browseContextKey,
                gridIdentityKey = shownScreen,
                items = frame.uiState.visibleItems,
                viewMode = frame.viewMode,
                progressByItemId = frame.uiState.displayProgressByItemId,
                ratingByItemId = frame.uiState.displayRatingByItemId,
                pageCountByItemId = frame.uiState.displayPageCountByItemId,
                readingStatusByItemId = frame.uiState.displayReadingStatusByItemId,
                fadeReadItems = frame.uiState.libraryFadeReadItems,
                locallyAvailableItemIds = frame.uiState.locallyAvailableRemoteItemIds,
                downloadableItemIds = frame.uiState.remoteDownloadActionAvailability.downloadableItemIds,
                deletableDownloadedItemIds = frame.uiState.remoteDownloadActionAvailability.deletableDownloadedItemIds,
                downloadingItemIds = frame.uiState.remoteDownloadActionAvailability.activeDownloadingItemIds,
                isLoadingSource = series?.loading == true || !frame.uiState.isSelectedSourceHydrated ||
                    frame.uiState.isSelectedLibraryLocalAvailabilityPending || frame.uiState.isEmptyCatalogSyncing(),
                filterState = frame.uiState.selectedLibraryFilters,
                filterPanels = frame.uiState.selectedLibraryFilterPanels,
                filterFacets = frame.uiState.selectedLibraryFilterFacets,
                filterPool = if (catalogKind != null) frame.uiState.sourceItems else emptyList(),
                libraryTitlesById = frame.uiState.selectedSourceLibraryTitlesById,
                totalItemCount = frame.uiState.sourceItems.size,
                catalogKind = catalogKind,
                // At a cold start the items are the grid's first rows until the catalog has loaded.
                catalogCountKnown = frame.uiState.isSelectedSourceHydrated,
                searchQuery = frame.uiState.selectedLibrarySearchQuery,
                sortMode = frame.uiState.selectedLibrarySortMode,
                sortReversed = frame.uiState.selectedLibrarySortReversed,
                gridCellSizeDp = frame.uiState.libraryGridCellSizeDp,
                showSortControl = frame.showSortControl,
                preferIssueLabels = frame.uiState.isSeriesBrowseActive,
                coverImageUrlProvider = coverImageUrlProvider,
                coverPrefetchKeyProvider = coverPrefetchKeyProvider,
                onCoverVisible = onCoverVisible,
                onCoverViewportScrollingChanged = onCoverViewportScrollingChanged,
                pile = pile,
                pileBeside = !listSlidesUp,
                onFilterStateChanged = pickFilters,
                onClearFilters = {
                    leavesView(LibraryFilterState())
                    onClearFilters()
                },
                onClearSearch = { onLibrarySearchQueryChanged("") },
                onSaveFiltersAsList = onSaveFiltersAsList,
                filterListMode = filterListMode,
                filterPanelRequest = filterPanelRequest,
                selectAnyItem = selectAnyItem,
                sourceUnreachable = sourceUnreachable,
                sourceNotConnected = !frame.uiState.hasStoredSessionFor(frame.uiState.selectedSource),
                onImportLocalFile = onImportLocalFile,
                onConnectServer = { onConnectSource(frame.uiState.selectedSource.takeIf { it != SourceType.LOCAL }) },
                onRetrySource = onRetrySourceConnection,
                onSyncLibrary = frame.uiState.availableLibrarySync(onSyncLibrary),
                onSortModeChanged = onSortModeChanged,
                onViewModeChanged = onViewModeChanged,
                onGridCellSizeDpChanged = onGridCellSizeDpChanged,
                onFadeReadItemsChanged = onFadeReadItemsChanged,
                onCoverAsPrintedChanged = onCoverAsPrintedChanged,
                initialScrollPosition = frame.initialScrollPosition,
                scrollToTopRequest = frame.scrollToTopRequest,
                onScrollPositionChanged = onScrollPositionChanged,
                isDownloadSelectionMode = frame.isDownloadSelectionMode,
                selectedDownloadItemIds = frame.selectedDownloadItemIds,
                onDownloadSelectionModeChanged = onDownloadSelectionModeChanged,
                onSelectedDownloadItemIdsChanged = onSelectedDownloadItemIdsChanged,
                onSelectableDownloadItemsChanged = onSelectableDownloadItemsChanged,
                onItemSelected = onItemSelected,
                seriesReadingDirectionFor = seriesReadingDirectionFor,
                onSeriesDirectionSelected = onSeriesDirectionSelected,
                seriesReaderModeFor = seriesReaderModeFor,
                onSeriesReaderModeSelected = onSeriesReaderModeSelected,
                onOpenItemPage = { item -> bookPageStack = listOf(item.id) },
                searchPool = frame.uiState.sourceItems,
                // A tag the search names becomes a filter on the library, and the search makes way.
                onFilterByTag = { chip: LibraryBrowseChip ->
                    if (chip.filterPanel in frame.uiState.selectedLibraryFilterPanels) {
                        pickFilters(frame.uiState.selectedLibraryFilters.filteringBy(chip))
                        onLibrarySearchQueryChanged("")
                    }
                }.takeUnless { frame.uiState.isSeriesBrowseActive },
                onDownloadItem = onDownloadRemoteItem,
                onDeleteDownloadedItem = onDeleteRemoteLocalFile,
                onSetReadStatus = onSetReadStatus,
                onAddToList = onAddToList,
                onOpenDownloads = onOpenDownloads,
                pagedGridItems = frame.pagedGridFlow,
                pagedWindowBadgeResolver = pagedWindowBadgeResolver, seriesStackResolver = seriesStackResolver,
                pagedAlphabetSectionsProvider = pagedAlphabetSectionsProvider,
                // Series browse is non-paged but bounded (one series' issues); resolve its badges early
                // too so download status commits with the grid instead of waiting for the async recompute.
                resolveWindowBadgesForVisibleItems = frame.uiState.isSeriesBrowseActive,
                windowBadgesNeeded = !frame.uiState.libraryHasAllBadges,
            )
        }
    } }
    bookPageItemId?.let { itemId ->
        LibraryBookPageHost(
            uiState = uiState,
            itemId = itemId,
            actionContext = itemActionContextFor(uiState).copy(seriesStackResolver = seriesStackResolver),
            coverImageUrlProvider = coverImageUrlProvider,
            onItemSelected = onItemSelected,
            onShowItem = { item -> bookPageStack = bookPageStack + item.id },
            onBack = { bookPageStack = bookPageStack.dropLast(1) }.takeIf { bookPageStack.size > 1 },
            onDeleteImportedItem = onDeleteImportedItem,
            onFilterStateChanged = pickFilters,
            onShowWholeSeries = { series ->
                pickFilters(series)
                onLibrarySearchQueryChanged("")
            },
            onDismiss = { bookPageStack = emptyList() },
        )
    }
}

/** Which library screen is up. Each level of depth is one thing opened from the level above. */
internal data class LibraryScreenKey(
    val source: SourceType,
    val seriesKey: String?,
) {
    val depth: Int
        get() = if (seriesKey == null) 0 else 1
}

internal fun libraryScreenKey(uiState: AppUiState): LibraryScreenKey =
    LibraryScreenKey(uiState.selectedSource, uiState.selectedSeriesKeys[uiState.selectedSource])

internal fun libraryScreenTransition(
    from: LibraryScreenKey,
    to: LibraryScreenKey,
    motion: Boolean = true,
): AppScreenTransition = when {
    from.source != to.source -> if (motion) AppScreenTransition.Within else AppScreenTransition.FadeThrough
    to.depth > from.depth -> AppScreenTransition.Forward
    to.depth < from.depth -> AppScreenTransition.Backward
    else -> AppScreenTransition.FadeThrough
}

/** Everything one library screen draws from, kept per screen while it animates out. */
private class LibraryRouteFrame(
    val uiState: AppUiState,
    val viewMode: LibraryViewMode,
    val pagedGridFlow: Flow<PagingData<ReadableItem>>?,
    val browseContextKey: String,
    val initialScrollPosition: LibraryScrollPosition,
    val scrollToTopRequest: Long,
    val isDownloadSelectionMode: Boolean,
    val selectedDownloadItemIds: List<String>,
    val showSortControl: Boolean,
)

internal fun AppUiState.libraryCatalogKind(): LibraryCatalogKind? =
    if (isSeriesBrowseActive) null else libraryCatalogKind(sourceItems)

private fun AppUiState.availableLibrarySync(sync: () -> Unit): (() -> Unit)? {
    val refresh = libraryRefreshTopBarState()
    return sync.takeIf { refresh.isVisible && refresh.isEnabled }
}

/** Whether the shown source's server is away. A new check keeps the last answer until it has one, so covers don't blink. */
@Composable
private fun rememberSourceUnreachable(state: AppUiState): Boolean {
    var unreachable by remember(state.selectedSource) { mutableStateOf(false) }
    if (state.selectedSourceConnectivity != SourceConnectivityState.Checking) {
        unreachable = state.selectedSource != SourceType.LOCAL &&
            state.selectedSourceConnectivity == SourceConnectivityState.Offline
    }
    return unreachable
}
