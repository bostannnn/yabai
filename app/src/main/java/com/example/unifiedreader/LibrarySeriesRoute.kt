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
import com.example.unifiedreader.feature.library.LibrarySeriesKind
import com.example.unifiedreader.feature.library.LibrarySeriesPage
import com.example.unifiedreader.feature.library.librarySeriesGrid
import com.example.unifiedreader.feature.library.librarySeriesKind
import com.example.unifiedreader.feature.library.librarySeriesMissing
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Only the list follows the search and the filters. The pile and the batch always see the whole series. */
@Composable
internal fun rememberLibrarySeriesPage(
    state: AppUiState,
    download: (List<ReadableItem>) -> Unit,
    sizeOf: suspend (List<ReadableItem>) -> Long?,
    openQueue: (() -> Unit)?,
): LibrarySeriesPage? {
    if (!state.isSeriesBrowseActive) return null
    val issues = state.sourceItems
    val visible = state.visibleItems
    val progress = state.displayProgressByItemId
    val unreadFirst = state.librarySeriesUnreadFirst
    val searching = state.selectedLibrarySearchQuery.isNotBlank()
    var kind by remember(issues) { mutableStateOf(LibrarySeriesKind.Issues) }
    LaunchedEffect(issues) {
        kind = withContext(Dispatchers.Default) { librarySeriesKind(issues) }
    }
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
        downloads = rememberSeriesDownloads(state, download, sizeOf, openQueue),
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
            items to items.any { it.id in queued || it.id in active }
        }
        remaining = missing
        busy = running
    }
    return remaining?.let { LibrarySeriesDownloads(it, busy, download, ::downloadSizeLabel, sizeOf, openQueue) }
}
