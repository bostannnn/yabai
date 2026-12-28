package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.core.model.resolveRemoteDownloadActionItems
import com.example.unifiedreader.core.model.runSuspendCatching
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

/** What a download request did, worded for a toast. [isError] when nothing was queued. */
data class DownloadQueueActionResult(
    val message: String,
    val isError: Boolean = false,
    val outcome: DownloadQueueOutcome = DownloadQueueOutcome.Queued,
    /** Only a newly inserted entry can identify this request, even if it already finished. */
    val entryId: String? = null,
    /** Files actually accepted, excluding already stored or unsupported selections. */
    val queuedItemIds: List<String> = emptyList(),
)

enum class DownloadQueueOutcome { Queued, AlreadyQueued, AlreadyAvailable, MixedSources, NothingSelected, SchedulingFailed }

interface DownloadWorkScheduler {
    /** Returns once the scheduler has accepted the work, without waiting for the transfer. */
    suspend fun scheduleEntry(
        entryId: String,
    )

    /** A worker finishing the current file may still own the unique work when connectivity returns. */
    suspend fun resumeEntry(entryId: String) = scheduleEntry(entryId)

    /** A user retry can arrive before the previous worker has finished returning its failure. */
    suspend fun retryEntry(entryId: String) = scheduleEntry(entryId)

    fun cancelEntry(
        entryId: String,
    )
}

class RemoteDownloadQueueController(
    private val store: DownloadQueueStore,
    private val scheduler: DownloadWorkScheduler,
    private val remoteDownloadDataSources: List<RemoteItemDownloadDataSource>,
    private val timeProvider: () -> Long = System::currentTimeMillis,
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
) {
    private val submissions = DownloadSubmissions()
    private val replacing = ConcurrentHashMap.newKeySet<String>()

    fun observeEntries() = store.observeEntries()

    val removals = DownloadRemovals(remoteDownloadDataSources)

    suspend fun enqueueReplacement(
        item: ReadableItem,
        canScheduleSource: (SourceType) -> Boolean,
        afterRemoval: suspend () -> Unit = {},
        removeCopy: suspend () -> Boolean,
    ): DownloadQueueActionResult? {
        if (!replacing.add(item.id)) return null
        return try {
            removals.removing(listOf(item.id)) {
                if (remoteDownloadDataSources.downloadDataSourceFor(item) == null) return@removing null
                val entry = newDownloadEntry(item.id, item.libraryDisplayLabel(), listOf(item), listOf(item), timeProvider())
                submissions.forEntry(entry.id) {
                    store.reserveReplacement(entry, scheduler, canScheduleSource, removeCopy, afterRemoval)
                }
            }
        } finally {
            replacing.remove(item.id)
        }
    }

    suspend fun enqueue(
        item: ReadableItem,
        items: List<ReadableItem>,
        canScheduleSource: (SourceType) -> Boolean = { true },
    ): DownloadQueueActionResult = enqueueResolvedSelection(
        selectedItems = listOf(item),
        allItems = items,
        selectedItemId = item.id,
        selectedItemTitle = item.libraryDisplayLabel(),
        alreadyAvailableMessage = "${item.libraryDisplayLabel()} is already on this device",
        alreadyQueuedMessage = "${item.libraryDisplayLabel()} is already downloading",
        canScheduleSource = canScheduleSource,
    )

    suspend fun enqueueBatch(
        selectedItems: List<ReadableItem>,
        allItems: List<ReadableItem>,
        canScheduleSource: (SourceType) -> Boolean = { true },
    ): DownloadQueueActionResult {
        val distinctSelectedItems = selectedItems.distinctBy(ReadableItem::id)
        if (distinctSelectedItems.isEmpty()) {
            return DownloadQueueActionResult(
                message = "Nothing selected to download",
                isError = true,
                outcome = DownloadQueueOutcome.NothingSelected,
            )
        }
        if (distinctSelectedItems.size == 1) {
            return enqueue(
                item = distinctSelectedItems.single(),
                items = allItems,
                canScheduleSource = canScheduleSource,
            )
        }
        return enqueueResolvedSelection(
            selectedItems = distinctSelectedItems,
            allItems = allItems,
            selectedItemId = distinctSelectedItems.first().id,
            selectedItemTitle = "${distinctSelectedItems.size} selected items",
            alreadyAvailableMessage = "These are already on this device",
            alreadyQueuedMessage = "Some of these are already downloading",
            canScheduleSource = canScheduleSource,
        )
    }

    private suspend fun enqueueResolvedSelection(
        selectedItems: List<ReadableItem>,
        allItems: List<ReadableItem>,
        selectedItemId: String,
        selectedItemTitle: String,
        alreadyAvailableMessage: String,
        alreadyQueuedMessage: String,
        canScheduleSource: (SourceType) -> Boolean,
    ): DownloadQueueActionResult {
        val resolvedActionItems = selectedItems
            .flatMap { selectedItem ->
                resolveRemoteDownloadActionItems(
                    selectedItem = selectedItem,
                    items = allItems,
                )
            }
            .distinctBy(ReadableItem::id)
        val actionItems = withContext(ioDispatcher) {
            resolvedActionItems.filter { actionItem ->
                removals.await(actionItem.id)
                val dataSource = remoteDownloadDataSources.downloadDataSourceFor(actionItem)
                dataSource != null && dataSource.storedDocumentUri(actionItem) == null
            }
        }
        if (actionItems.isEmpty()) {
            return DownloadQueueActionResult(
                message = alreadyAvailableMessage,
                outcome = DownloadQueueOutcome.AlreadyAvailable,
            )
        }
        val sourceType = actionItems.first().sourceType
        if (actionItems.any { actionItem -> actionItem.sourceType != sourceType }) {
            return DownloadQueueActionResult(
                message = "Pick books from one source to download them together",
                isError = true,
                outcome = DownloadQueueOutcome.MixedSources,
            )
        }
        val entry = newDownloadEntry(selectedItemId, selectedItemTitle, selectedItems, actionItems, timeProvider())
        var waitingForServer = false
        val maySubmit: (SourceType) -> Boolean = { source ->
            canScheduleSource(source).also { waitingForServer = !it }
        }
        val rejection = submissions.forEntry(entry.id) {
            when {
                !store.putEntryIfNoActiveTrackedItems(entry) ->
                    DownloadQueueActionResult(alreadyQueuedMessage, true, DownloadQueueOutcome.AlreadyQueued)
                !store.schedulePendingEntry(entry, maySubmit, scheduler::scheduleEntry) ->
                    DownloadQueueActionResult(SchedulingFailureMessage, true, DownloadQueueOutcome.SchedulingFailed)
                else -> null
            }
        }
        if (rejection != null) return rejection
        return DownloadQueueActionResult(
            entryId = entry.id,
            queuedItemIds = entry.actionItemIds,
            message = if (waitingForServer) {
                "Waiting for ${sourceType.displayName()}"
            } else if (actionItems.size == 1 && selectedItems.size == 1) {
                "Downloading $selectedItemTitle"
            } else if (actionItems.size == 1) {
                "Downloading 1 file"
            } else {
                "Downloading ${actionItems.size} files"
            },
        )
    }

    suspend fun cancel(
        entryId: String,
    ) {
        val canceledQueued = store.updateStatusIfCurrentStatusIn(
            entryId = entryId,
            expectedStatuses = setOf(DownloadEntryStatus.Queued, DownloadEntryStatus.PausedConnectivity),
            status = DownloadEntryStatus.Canceled,
            completedAtEpochMillis = timeProvider(),
        )
        if (!canceledQueued) {
            store.updateStatusIfCurrentStatusIn(
                entryId = entryId,
                expectedStatuses = setOf(DownloadEntryStatus.Running),
                status = DownloadEntryStatus.Canceling,
            )
        }
        scheduler.cancelEntry(entryId)
    }

    suspend fun retry(
        entryId: String,
        canScheduleSource: (SourceType) -> Boolean = { true },
    ) {
        submissions.forEntry(entryId) {
            if (!store.retryEntryIfNoOtherActiveTrackedItems(entryId)) return@forEntry
            val entry = store.getEntry(entryId) ?: return@forEntry
            if (entry.status == DownloadEntryStatus.Queued) {
                store.schedulePendingEntry(entry, canScheduleSource, scheduler::retryEntry)
            }
        }
    }

    suspend fun remove(
        entryId: String,
    ): Boolean {
        val entry = store.getEntry(entryId) ?: return false
        if (entry.status != DownloadEntryStatus.Failed && entry.status != DownloadEntryStatus.Canceled) {
            return false
        }
        val completedItems = entry.actionItems
            .asSequence()
            .filter { actionItem -> actionItem.id in entry.completedItemIds }
            .map(QueuedDownloadItem::toReadableItem)
            .toList()
        val remainingCompletedItemIds = entry.completedItemIds.toMutableSet()
        for (item in completedItems) {
            val dataSource = remoteDownloadDataSources.downloadDataSourceFor(item)
            if (dataSource == null) {
                store.updateProgress(
                    entryId = entryId,
                    completedItemIds = remainingCompletedItemIds,
                    currentItemId = entry.currentItemId,
                    currentItemTitle = entry.currentItemTitle,
                )
                return false
            }
            val storedDocumentUri = dataSource.storedDocumentUri(item)
            if (storedDocumentUri == null) {
                remainingCompletedItemIds -= item.id
                continue
            }
            if (!dataSource.deleteStoredDocument(item)) {
                store.updateProgress(
                    entryId = entryId,
                    completedItemIds = remainingCompletedItemIds,
                    currentItemId = entry.currentItemId,
                    currentItemTitle = entry.currentItemTitle,
                )
                return false
            }
            remainingCompletedItemIds -= item.id
        }
        return store.deleteEntry(entryId) > 0
    }

    // Clearing only tidies the list: files a canceled batch already downloaded stay downloaded.
    // Remove on a single entry is the action that deletes them.
    suspend fun clearCompleted(): Int = store.getEntries()
        .filter { entry ->
            entry.status == DownloadEntryStatus.Completed || entry.status == DownloadEntryStatus.Canceled
        }
        .count { entry ->
            // Only a canceled row can be retried. Recheck it under the same lock as retry.
            if (entry.status == DownloadEntryStatus.Completed) {
                store.deleteEntry(entry.id) > 0
            } else {
                submissions.forEntry(entry.id) {
                    store.getEntry(entry.id)?.status == DownloadEntryStatus.Canceled && store.deleteEntry(entry.id) > 0
                }
            }
        }

    /** A missing result means unknown. Only a successful check can establish that a file is gone. */
    suspend fun queuedFiles(snapshot: DownloadEntriesSnapshot): Map<String, Set<String>> = withContext(ioDispatcher) {
        val checked = mutableMapOf<QueuedDownloadItem, Boolean>()
        val results = mutableMapOf<String, Set<String>>()
        for (entry in snapshot.entries) {
            if (entry.status != DownloadEntryStatus.Completed || entry.actionItems.isEmpty()) continue
            runSuspendCatching {
                entry.actionItems.filter { queued ->
                    ensureActive()
                    check(queued.id in entry.completedItemIds)
                    removals.await(queued.id)
                    checked.getOrPut(queued) {
                        val item = queued.toReadableItem()
                        checkNotNull(remoteDownloadDataSources.downloadDataSourceFor(item)).storedDocumentUri(item) != null
                    }
                }.mapTo(mutableSetOf(), QueuedDownloadItem::id)
            }.onSuccess { results[entry.id] = it }
        }
        results
    }

    suspend fun resolveOpenItem(
        entryId: String,
    ): ReadableItem? {
        val entry = store.getEntry(entryId) ?: return null
        if (entry.status != DownloadEntryStatus.Completed) return null
        return withContext(ioDispatcher) {
            for (queued in entry.actionItems) {
                if (queued.id !in entry.completedItemIds) continue
                removals.await(queued.id)
                val item = queued.toReadableItem()
                if (remoteDownloadDataSources.downloadDataSourceFor(item)?.storedDocumentUri(item) != null) {
                    return@withContext item
                }
            }
            null
        }
    }

    /** The sources of downloads that haven't started: queued, or paused until their server answers. */
    suspend fun waitingSourceTypes(): Set<SourceType> = store.getEntries()
        .filter { entry -> entry.status in WaitingDownloadStatuses }
        .mapTo(mutableSetOf(), DownloadEntry::sourceType)

    suspend fun ensureScheduled(
        canScheduleSource: (SourceType) -> Boolean = { true },
    ): Int {
        val entries = store.getEntries()
        entries.filter { entry ->
            entry.status == DownloadEntryStatus.Canceling
        }.forEach { entry ->
            store.updateStatusIfCurrentStatusIn(
                entryId = entry.id,
                expectedStatuses = setOf(DownloadEntryStatus.Canceling),
                status = DownloadEntryStatus.Canceled,
                completedAtEpochMillis = timeProvider(),
            )
        }
        entries.filter { entry ->
            entry.status in ConnectivityPausableDownloadStatuses && !canScheduleSource(entry.sourceType)
        }.forEach { entry ->
            store.updateStatusIfCurrentStatusIn(
                entryId = entry.id,
                expectedStatuses = ConnectivityPausableDownloadStatuses,
                status = DownloadEntryStatus.PausedConnectivity,
                currentItemId = entry.currentItemId,
                currentItemTitle = entry.currentItemTitle,
            )
        }
        val pendingEntries = entries.filter { entry ->
            entry.status in SchedulableDownloadStatuses && canScheduleSource(entry.sourceType)
        }
        return pendingEntries.count { entry ->
            submissions.forEntry(entry.id) {
                // Earlier submissions suspend. A later entry may have finished or gone offline.
                val current = store.getEntry(entry.id) ?: return@forEntry false
                current.status in SchedulableDownloadStatuses && canScheduleSource(current.sourceType) &&
                    store.schedulePendingEntry(current, canScheduleSource) { id ->
                        if (current.status == DownloadEntryStatus.PausedConnectivity) scheduler.resumeEntry(id)
                        else scheduler.scheduleEntry(id)
                    }
            }
        }
    }
}

private val SchedulableDownloadStatuses = setOf(
    DownloadEntryStatus.Queued,
    DownloadEntryStatus.PausedConnectivity,
    DownloadEntryStatus.Running,
)

internal val WaitingDownloadStatuses = setOf(
    DownloadEntryStatus.Queued,
    DownloadEntryStatus.PausedConnectivity,
)

private val ConnectivityPausableDownloadStatuses = setOf(
    DownloadEntryStatus.Queued,
    DownloadEntryStatus.Running,
)

private fun newDownloadEntry(
    selectedItemId: String,
    selectedItemTitle: String,
    selectedItems: List<ReadableItem>,
    actionItems: List<ReadableItem>,
    now: Long,
): DownloadEntry {
    val trackedItemIds = buildSet {
        addAll(selectedItems.map(ReadableItem::id))
        addAll(actionItems.map(ReadableItem::id))
    }
    return DownloadEntry(
        id = UUID.randomUUID().toString(),
        selectedItemId = selectedItemId,
        selectedItemTitle = selectedItemTitle,
        sourceType = actionItems.first().sourceType,
        actionItems = actionItems.map(ReadableItem::toQueuedDownloadItem),
        trackedItemIds = trackedItemIds,
        completedItemIds = emptySet(),
        status = DownloadEntryStatus.Queued,
        createdAtEpochMillis = now,
        updatedAtEpochMillis = now,
    )
}

private fun ReadableItem.toQueuedDownloadItem(): QueuedDownloadItem = QueuedDownloadItem(
    id = id,
    sourceType = sourceType,
    libraryId = libraryId,
    remoteId = remoteId,
    remoteFileId = remoteFileId,
    remoteFileType = remoteFileType,
    title = libraryDisplayLabel(),
    formatName = format.name,
    pageCount = pageCount,
    coverUrl = coverUrl,
    comicSeries = comicMetadata?.series,
    comicIssueTitle = comicMetadata?.issueTitle,
    comicVolume = comicMetadata?.volume,
    comicIssueNumber = comicMetadata?.issueNumber,
)
