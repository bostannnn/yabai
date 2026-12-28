package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.runSuspendCatching
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

/** Register every issue before deleting the first one. Unrelated books never wait for the batch. */
class DownloadRemovals internal constructor(private val sources: List<RemoteItemDownloadDataSource>) {
    private val pending = ConcurrentHashMap<String, CompletableDeferred<Unit>>()

    suspend fun await(itemId: String) {
        while (true) {
            val removal = pending[itemId] ?: break
            removal.await()
        }
    }

    internal suspend fun <T> removing(ids: List<String>, action: suspend () -> T): T {
        val done = CompletableDeferred<Unit>()
        val held = mutableListOf<String>()
        try {
            // Always acquire overlapping series in the same order.
            for (id in ids.distinct().sorted()) {
                while (true) {
                    val previous = pending.putIfAbsent(id, done) ?: break
                    previous.await()
                }
                held.add(id)
            }
            return action()
        } finally {
            held.forEach { pending.remove(it, done) }
            done.complete(Unit)
        }
    }

    /** Undo should restore only the issues actually removed from a partly downloaded series. */
    suspend fun remove(items: List<ReadableItem>): List<ReadableItem> = removing(items.map(ReadableItem::id)) {
        items.filter { item ->
            runSuspendCatching { sources.downloadDataSourceFor(item)?.deleteStoredDocument(item) == true }
                .getOrDefault(false)
        }
    }
}

/** A server last seen online can go away before the worker starts. Follow only entries created by Undo. */
suspend fun RemoteDownloadQueueController.restoreRemovedDownloads(
    items: List<ReadableItem>,
    canSchedule: (SourceType) -> Boolean,
    serverUnavailable: suspend (SourceType) -> Boolean,
): String? {
    val source = items.first().sourceType
    val offline = "Can't reach ${source.displayName()}"
    if (!canSchedule(source)) return offline
    val batch = enqueueBatch(items, emptyList(), canSchedule)
    val results = if (batch.outcome == DownloadQueueOutcome.AlreadyQueued && items.size > 1) {
        // A list may have claimed one issue. Submit the rest before waiting for any transfer.
        items.map { enqueue(it, emptyList(), canSchedule) }
    } else {
        listOf(batch)
    }
    return results.firstNotNullOfOrNull { result ->
        val status = result.entryId?.let { id ->
            observeEntries().map { snapshot -> snapshot.entries.firstOrNull { it.id == id }?.status }
                .first { it != DownloadEntryStatus.Queued && it != DownloadEntryStatus.Running }
        }
        when {
            status == DownloadEntryStatus.PausedConnectivity -> offline
            status == DownloadEntryStatus.Failed && serverUnavailable(source) -> offline
            result.isError && result.outcome != DownloadQueueOutcome.AlreadyQueued -> result.message
            else -> null
        }
    }
}
