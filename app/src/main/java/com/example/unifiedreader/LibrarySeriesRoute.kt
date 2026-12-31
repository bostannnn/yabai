package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibrarySeriesDownloads
import com.example.unifiedreader.feature.library.LibrarySeriesOffers
import com.example.unifiedreader.feature.library.LibrarySeriesPage
import com.example.unifiedreader.feature.library.LibraryStatusActions
import com.example.unifiedreader.feature.library.LibraryStatusScope
import com.example.unifiedreader.feature.library.librarySeriesDownloadOffer
import com.example.unifiedreader.feature.library.librarySeriesGrid
import com.example.unifiedreader.feature.library.librarySeriesKind
import com.example.unifiedreader.feature.library.librarySeriesRead
import com.example.unifiedreader.feature.library.sortedInCanonicalSeriesIssueOrder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Only the list follows the search and the filters. Reading on and the batch always see the whole series. */
@Composable
internal fun rememberLibrarySeriesPage(
    state: AppUiState,
    download: (List<ReadableItem>) -> Unit,
    sizeOf: suspend (List<ReadableItem>) -> Long?,
    openQueue: (() -> Unit)?,
    onRead: (ReadableItem) -> Unit,
    statusActions: LibraryStatusActions,
): LibrarySeriesPage? {
    if (!state.isSeriesBrowseActive) return null
    val issues = state.sourceItems
    val visible = state.visibleItems
    val progress = state.displayProgressByItemId
    val pages = state.displayPageCountByItemId
    val unreadFirst = state.librarySeriesUnreadFirst
    val searching = state.selectedLibrarySearchQuery.isNotBlank()
    // One series is short enough to look through here, and the heading must not change its word a moment later.
    val kind = remember(issues) { librarySeriesKind(issues) }
    val read = remember(issues, progress, pages) { librarySeriesRead(issues.sortedInCanonicalSeriesIssueOrder(), progress, pages) }
    // A sort or a new finish keeps the same keyed grid until the covers can move together.
    var ordered by remember(visible) { mutableStateOf<List<ReadableItem>?>(null) }
    val grid = if (searching || !unreadFirst) visible else {
        LaunchedEffect(visible, progress) {
            ordered = withContext(Dispatchers.Default) { librarySeriesGrid(visible, progress, unreadFirst, searching) }
        }
        ordered
    }
    return LibrarySeriesPage(
        title = state.selectedLibraryContextTitle ?: kind.plural,
        kind = kind,
        grid = grid.orEmpty(),
        unreadFirst = unreadFirst,
        loading = grid == null,
        offers = LibrarySeriesOffers(
            read, onRead, rememberSeriesDownloads(state, download, sizeOf, openQueue),
            status = remember(issues, progress, statusActions) { LibraryStatusScope.series(issues, progress) to statusActions },
        ),
    )
}

internal fun AppUiState.seriesFilesKnown(): Boolean =
    selectedSource != SourceType.LOCAL && isSelectedSourceHydrated && sourceItems.isNotEmpty() &&
        (isRemoteItemLocalStateKnown || sourceItems.all {
            it.remoteItemLocalStateSourceLibraryScopeId() in remoteItemLocalStateKnownSourceLibraryScopeIds
        })

@Composable
private fun rememberSeriesDownloads(
    state: AppUiState,
    download: (List<ReadableItem>) -> Unit,
    sizeOf: suspend (List<ReadableItem>) -> Long?,
    openQueue: (() -> Unit)?,
): LibrarySeriesDownloads? {
    val issues = state.sourceItems
    if (!state.seriesFilesKnown()) return null
    val progress = state.displayProgressByItemId
    val local = state.locallyAvailableRemoteItemIds
    val queued = state.downloadingRemoteItemIds
    val active = state.remoteDownloadActionAvailability.activeDownloadingItemIds
    var offer by remember(issues) { mutableStateOf<Pair<List<ReadableItem>, Boolean>?>(null) }
    LaunchedEffect(issues, progress, local, queued, active) {
        offer = withContext(Dispatchers.Default) { librarySeriesDownloadOffer(issues, progress, local, queued, active) }
    }
    return offer?.let { (missing, busy) -> LibrarySeriesDownloads(missing, busy, download, ::downloadSizeLabel, sizeOf, openQueue) }
}
