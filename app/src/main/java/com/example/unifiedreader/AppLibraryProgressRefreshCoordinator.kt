package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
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
    private val readerSessionStore: ReaderSessionStore,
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
        val initial = stateProvider()
        val items = initial.items
        val pass = AppCatalogPerf.progress()
        val requestId = ++refreshRequestId
        refreshJob?.cancel()
        refreshJob = scope.launch {
            var result = sample(initial)
            // A new catalog can change a summary even if every id is still present.
            val currentItems = stateProvider().items
            val hasSameItems = currentItems === items ||
                withContext(appDispatchers.default) { currentItems.hasSameProgressInputsAs(items) }
            if (!hasSameItems || requestId != refreshRequestId || stateProvider().items !== currentItems) return@launch
            // A catalog snapshot can publish newer reader data for the very same items. Retry once.
            if (!result.isCurrent()) {
                result = sample(stateProvider())
                if (requestId != refreshRequestId || stateProvider().items !== currentItems || !result.isCurrent()) return@launch
            }
            // While a projection is pending, the reducer can already have a newer catalog than the UI.
            val pending = result.publish(currentItems, pass, updateState, refreshDownloadedRemoteItemIds)
            if (pending != null) {
                val retry = sample(pending)
                if (requestId == refreshRequestId && retry.isCurrent()) {
                    retry.publish(currentItems, pass, updateState, refreshDownloadedRemoteItemIds)
                }
            }
        }.also { job ->
            job.invokeOnCompletion {
                if (refreshJob === job) {
                    refreshJob = null
                }
            }
        }
    }

    private suspend fun sample(state: AppUiState) = withContext(appDispatchers.default) {
        ProgressSample(state, readerSessionStore, libraryStateAssembler)
    }
}

private class ProgressSample(
    state: AppUiState,
    private val reader: ReaderSessionStore,
    assembler: AppLibraryStateAssembler,
) {
    private val progress = reader.progressByItemIdFlow.value
    private val sessions = reader.sessionByItemIdFlow.value
    private val statuses: Map<String, LibraryReadingStatus> = state.setAsideByItemId
    private val summaries = assembler.buildProgressSummaries(state.items, progress, sessions, statuses)

    fun publish(
        items: List<ReadableItem>,
        pass: AppCatalogPerf?,
        updateState: AppUiStateUpdater,
        scan: (List<ReadableItem>) -> Unit,
    ): AppUiState? {
        var pending: AppUiState? = null
        var retryScan = false
        updateState { current ->
            when {
                current.items !== items -> current
                current.setAsideByItemId !== statuses -> current.also { pending = it }
                else -> {
                    retryScan = current.needsAvailabilityScan
                    pass?.refreshed(items, summaries)
                    current.copy(progressByItemId = summaries)
                }
            }
        }
        if (retryScan) scan(items)
        return pending
    }

    fun isCurrent(): Boolean = progress === reader.progressByItemIdFlow.value && sessions === reader.sessionByItemIdFlow.value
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
        old.sourceType == item.sourceType &&
            old.format == item.format && old.pageCount == item.pageCount
    }
}
