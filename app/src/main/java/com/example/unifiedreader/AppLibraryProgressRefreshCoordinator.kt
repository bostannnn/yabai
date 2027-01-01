package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import dagger.hilt.android.scopes.ViewModelScoped
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@ViewModelScoped
class AppLibraryProgressRefreshCoordinator @Inject constructor(
    private val libraryStateAssembler: AppLibraryStateAssembler,
    private val readerSessionStore: com.example.unifiedreader.feature.reader.core.ReaderSessionStore,
    private val appDispatchers: AppDispatchers,
) {
    private var refreshRequestId: Long = 0L
    private var refreshJob: Job? = null

    fun refresh(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        refreshDownloadedRemoteItemIds: (List<ReadableItem>) -> Unit,
    ) {
        val items = stateProvider().items
        val pass = AppCatalogPerf.progress()
        val requestId = ++refreshRequestId
        refreshJob?.cancel()
        refreshJob = scope.launch {
            val progressByItemId = withContext(appDispatchers.default) {
                libraryStateAssembler.buildProgressSummaries(
                    items = items,
                    progressByItemId = readerSessionStore.progressByItemIdFlow.value,
                    sessionByItemId = readerSessionStore.sessionByItemIdFlow.value,
                )
            }
            if (requestId != refreshRequestId) return@launch
            // A new catalog can change a summary even if every id is still present.
            val currentItems = stateProvider().items
            val hasSameItems = currentItems === items ||
                withContext(appDispatchers.default) { currentItems.hasSameProgressInputsAs(items) }
            if (!hasSameItems || requestId != refreshRequestId || stateProvider().items !== currentItems) return@launch
            // While a projection is pending, the reducer can already have a newer catalog than the UI.
            var applied = false
            updateState { state ->
                applied = state.items === currentItems
                if (applied) {
                    pass?.refreshed(currentItems, progressByItemId)
                    state.copy(progressByItemId = progressByItemId)
                } else state
            }
            if (applied) refreshDownloadedRemoteItemIds(currentItems)
        }.also { job ->
            job.invokeOnCompletion {
                if (refreshJob === job) {
                    refreshJob = null
                }
            }
        }
    }
}

/**
 * A sync saves the catalog first and the progress of its books after it, one by one, so the library can be read
 * in between and would show the progress of the first few only. It is read again when the sync ends, and when a
 * catalog arrives after that.
 */
internal suspend fun refreshAfterSyncs(states: Flow<AppUiState>, refresh: () -> Unit) {
    var hasSynced = false
    states.map { state -> SyncedCatalog(state.isAnySourceSyncing(), state.items) }
        .distinctUntilChanged { old, new -> old.isSyncing == new.isSyncing && old.items === new.items }
        .collect { catalog ->
            if (catalog.isSyncing) hasSynced = true else if (hasSynced) refresh()
        }
}

private class SyncedCatalog(val isSyncing: Boolean, val items: List<ReadableItem>)

private fun List<ReadableItem>.hasSameProgressInputsAs(other: List<ReadableItem>): Boolean {
    if (size != other.size) return false
    val previous = other.associateBy(ReadableItem::id)
    return all { item ->
        val old = previous[item.id] ?: return@all false
        old.setAside == item.setAside && old.sourceType == item.sourceType &&
            old.format == item.format && old.pageCount == item.pageCount
    }
}
