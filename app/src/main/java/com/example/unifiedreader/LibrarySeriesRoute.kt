package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isStreamOnly
import com.example.unifiedreader.feature.library.LibrarySeriesDownloads
import com.example.unifiedreader.feature.library.LibrarySeriesOffers
import com.example.unifiedreader.feature.library.LibrarySeriesPage
import com.example.unifiedreader.feature.library.librarySeriesDownloadBatch
import com.example.unifiedreader.feature.library.librarySeriesGrid
import com.example.unifiedreader.feature.library.librarySeriesKind
import com.example.unifiedreader.feature.library.librarySeriesMissing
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
        offers = LibrarySeriesOffers(read, onRead, rememberSeriesDownloads(state, download, sizeOf, openQueue)),
    )
}

/** A series belongs to one source library. Its files can be known before the rest of the catalog. */
internal fun AppUiState.seriesFilesKnown(): Boolean {
    val first = sourceItems.firstOrNull() ?: return false
    return selectedSource != SourceType.LOCAL && isSelectedSourceHydrated &&
        (isRemoteItemLocalStateKnown || first.remoteItemLocalStateSourceLibraryScopeId() in remoteItemLocalStateKnownSourceLibraryScopeIds)
}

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
    var remaining by remember(issues) { mutableStateOf<List<ReadableItem>?>(null) }
    var busy by remember(issues) { mutableStateOf(false) }
    LaunchedEffect(issues, progress, local, queued, active) {
        val (missing, running) = withContext(Dispatchers.Default) {
            val items = librarySeriesMissing(issues, progress, local)
            librarySeriesDownloadBatch(items, queued, active)
        }
        remaining = missing
        busy = running
    }
    if (remaining?.isEmpty() == true && issues.any(ReadableItem::isStreamOnly)) return null
    return remaining?.let { LibrarySeriesDownloads(it, busy, download, ::downloadSizeLabel, sizeOf, openQueue) }
}
