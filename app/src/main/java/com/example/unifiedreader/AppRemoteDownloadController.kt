package com.example.unifiedreader

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.resolveRemoteDownloadActionItems
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.downloads.DownloadEntriesSnapshot
import com.example.unifiedreader.feature.downloads.DownloadQueueActionResult
import com.example.unifiedreader.feature.downloads.DownloadQueueOutcome
import com.example.unifiedreader.feature.downloads.RemoteDownloadQueueController
import com.example.unifiedreader.feature.downloads.awaitReplacement
import com.example.unifiedreader.ui.components.AppToastMessage
import javax.inject.Inject
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.launch

class AppRemoteDownloadController @Inject constructor(
    private val libraryActionsCoordinator: AppLibraryActionsCoordinator,
    private val catalogStateCoordinator: AppCatalogStateCoordinator,
    private val remoteDownloadQueueController: RemoteDownloadQueueController,
    private val readableItemLookup: ReadableItemLookup,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    private val remoteSourceConnectivityStartupCoordinator: RemoteSourceConnectivityStartupCoordinator,
) {
    // Sources already checked for downloads that were waiting, so a check that leaves a source
    // unknown (a failed sign-in) doesn't run again on every reachability change.
    private val checkedForWaitingDownloads = mutableSetOf<SourceType>()

    fun observeEntries(): Flow<DownloadEntriesSnapshot> = remoteDownloadQueueController.observeEntries()

    fun onDownloadRemoteItem(
        stateProvider: () -> AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        item: ReadableItem,
        canScheduleSource: (SourceType) -> Boolean,
        onResult: (DownloadQueueActionResult) -> Unit = {},
    ) {
        scope.launch {
            enqueueItem(item, canScheduleSource, onResult)
        }
    }

    private suspend fun enqueueItem(
        item: ReadableItem,
        canScheduleSource: (SourceType) -> Boolean,
        onResult: (DownloadQueueActionResult) -> Unit,
    ): String? {
        // Only the selected item's series issues are needed, not the whole catalog.
        val result = remoteDownloadQueueController.enqueue(
            item = item,
            items = if (item.isSeriesContainer()) readableItemLookup.getSeriesMemberItems(item) else emptyList(),
            canScheduleSource = canScheduleSource,
        )
        onResult(result)
        if (result.outcome == DownloadQueueOutcome.Queued) checkSourceIfUnknown(item.sourceType)
        return result.entryId
    }

    fun onDownloadRemoteItems(
        stateProvider: () -> AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        items: List<ReadableItem>,
        canScheduleSource: (SourceType) -> Boolean,
        onResult: (DownloadQueueActionResult) -> Unit = {},
    ): Deferred<DownloadQueueActionResult> {
        val submission = CompletableDeferred<DownloadQueueActionResult>()
        scope.launch {
            val allItems = downloadSeriesMembers(items, readableItemLookup::getSeriesMemberItems)
            val result = remoteDownloadQueueController.enqueueBatch(
                selectedItems = items,
                allItems = allItems,
                canScheduleSource = canScheduleSource,
            )
            submission.complete(result)
            onResult(result)
            if (result.outcome == DownloadQueueOutcome.Queued) {
                items.mapTo(mutableSetOf(), ReadableItem::sourceType)
                    .forEach { sourceType -> checkSourceIfUnknown(sourceType) }
            }
        }.invokeOnCompletion { cause ->
            if (cause != null) submission.completeExceptionally(cause)
        }
        return submission
    }

    /**
     * The ViewModel owns removal and enqueue even if the reader leaves between them.
     * Only the wait for this specific replacement belongs to the reader.
     */
    suspend fun onDownloadAgain(
        stateProvider: () -> AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        item: ReadableItem,
        canScheduleSource: (SourceType) -> Boolean,
        onResult: (DownloadQueueActionResult) -> Unit,
    ): Boolean = runSuspendCatching {
        val entryId = scope.async {
            remoteDownloadQueueController.enqueueReplacement(item.id) {
                if (!deleteRemoteLocalFile(stateProvider, updateState, scope, item)) return@enqueueReplacement null
                enqueueItem(item, canScheduleSource) { queued ->
                    if (queued.outcome != DownloadQueueOutcome.AlreadyAvailable) onResult(queued)
                }
            }
        }.await()
        entryId != null && remoteDownloadQueueController.awaitReplacement(entryId, item.id)
    }.getOrDefault(false)

    fun scheduleQueuedDownloads(
        scope: CoroutineScope,
        canScheduleSource: (SourceType) -> Boolean,
    ) {
        scope.launch {
            remoteDownloadQueueController.ensureScheduled(canScheduleSource)
            remoteDownloadQueueController.waitingSourceTypes()
                .filter { sourceType -> isUnknown(sourceType) && checkedForWaitingDownloads.add(sourceType) }
                .forEach { sourceType -> checkSourceIfUnknown(sourceType) }
        }
    }

    /**
     * A download starts only once its source is known to be online, and nothing checks a source
     * at startup, so one queued before anything has reached that server this session would wait
     * until a sync. Checking the source now starts it, or shows it waiting for the server; the
     * reachability change reschedules the queue.
     */
    private suspend fun checkSourceIfUnknown(sourceType: SourceType) {
        if (!isUnknown(sourceType)) return
        remoteSourceConnectivityStartupCoordinator.retrySource(sourceType)
    }

    private fun isUnknown(sourceType: SourceType): Boolean =
        remoteSourceConnectivityPolicy.reachabilityFor(sourceType) == SourceConnectivityState.Unknown

    fun cancelDownload(
        scope: CoroutineScope,
        entryId: String,
    ) {
        scope.launch {
            remoteDownloadQueueController.cancel(entryId)
        }
    }

    fun retryDownload(
        scope: CoroutineScope,
        entryId: String,
        canScheduleSource: (SourceType) -> Boolean,
    ) {
        scope.launch {
            remoteDownloadQueueController.retry(entryId, canScheduleSource)
        }
    }

    fun removeDownload(
        scope: CoroutineScope,
        entryId: String,
    ) {
        scope.launch {
            remoteDownloadQueueController.remove(entryId)
        }
    }

    fun clearCompletedDownloads(
        scope: CoroutineScope,
    ) {
        scope.launch {
            remoteDownloadQueueController.clearCompleted()
        }
    }

    var deletionGeneration by mutableLongStateOf(0L)
        private set

    suspend fun queuedFiles(snapshot: DownloadEntriesSnapshot) = remoteDownloadQueueController.queuedFiles(snapshot)

    suspend fun resolveOpenItem(
        entryId: String,
    ): ReadableItem? = remoteDownloadQueueController.resolveOpenItem(entryId)

    /**
     * The download looks gone at once, but its files are deleted only when the toast [showToast]
     * puts up leaves, so its Undo can put the download back.
     */
    fun onDeleteRemoteLocalFile(
        stateProvider: () -> AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        item: ReadableItem,
        showToast: (AppToastMessage) -> Unit = {},
    ) {
        val before = stateProvider()
        val removedIds = resolveRemoteDownloadActionItems(selectedItem = item, items = before.items)
            .mapTo(mutableSetOf(), ReadableItem::id) + item.id
        updateState { state ->
            state.copy(
                downloadedRemoteItemIds = state.downloadedRemoteItemIds - removedIds,
                locallyAvailableRemoteItemIds = state.locallyAvailableRemoteItemIds - removedIds,
            )
        }
        showToast(
            AppToasts.removedDownload(
                item = item,
                onUndo = {
                    updateState { state ->
                        state.copy(
                            downloadedRemoteItemIds = state.downloadedRemoteItemIds +
                                (removedIds intersect before.downloadedRemoteItemIds),
                            locallyAvailableRemoteItemIds = state.locallyAvailableRemoteItemIds +
                                (removedIds intersect before.locallyAvailableRemoteItemIds),
                        )
                    }
                    // A scan under way was read without these marks and is dropped when it ends: read again.
                    catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
                        scope, stateProvider, updateState, stateProvider().items,
                    )
                },
                onGone = { scope.launch { deleteRemoteLocalFile(stateProvider, updateState, scope, item) } },
            ),
        )
    }

    private suspend fun deleteRemoteLocalFile(
        stateProvider: () -> AppUiState,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        item: ReadableItem,
    ): Boolean {
        val removed = libraryActionsCoordinator.deleteRemoteLocalFile(item, stateProvider().items)
        catalogStateCoordinator.refreshAfterDeletion(scope, stateProvider, updateState)
        // The catalog already changed when Undo appeared. Notify the sheet when disk catches up.
        deletionGeneration++
        return removed
    }
}

/** Explicit issues resolve to themselves. Only a container needs its members in the pool. */
internal suspend fun downloadSeriesMembers(
    items: List<ReadableItem>,
    members: suspend (ReadableItem) -> List<ReadableItem>,
): List<ReadableItem> = items.filter(ReadableItem::isSeriesContainer)
    .distinctBy(ReadableItem::id)
    .flatMap { members(it) }
    .distinctBy(ReadableItem::id)
