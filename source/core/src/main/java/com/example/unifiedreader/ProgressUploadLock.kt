package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.isPendingUpload
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

private class UploadTurn(val progress: ReaderProgressSnapshot) {
    val finished = CompletableDeferred<Throwable?>()
}

private class QueuedUpload {
    var batches = 0
    var active: UploadTurn? = null
    var removed = false
}

private val uploads = mutableMapOf<Pair<ReaderSessionStore, String>, QueuedUpload>()

// Register the snapshot before planning or suspending on the first book. Overlapping batches
// share the same removal flag until the last sender settles, fails or is cancelled.
internal suspend fun <T> ReaderSessionStore.withProgressUploadBatch(
    send: suspend (List<ReaderProgressSnapshot>) -> T,
): T {
    val pending = synchronized(uploads) {
        progressByItemIdFlow.value.values.filter { it.syncState.isPendingUpload }
            .onEach { uploads.getOrPut(this to it.itemId) { QueuedUpload() }.batches++ }
    }
    try {
        return send(pending.sortedBy(ReaderProgressSnapshot::updatedAtEpochMillis))
    } finally {
        synchronized(uploads) {
            for (progress in pending) {
                val key = this to progress.itemId
                val queued = uploads.getValue(key)
                queued.batches--
                if (queued.batches == 0) uploads.remove(key)
            }
        }
    }
}

internal fun ReaderSessionStore.uploadRemoved(itemId: String): Boolean =
    synchronized(uploads) { uploads[this to itemId]?.removed == true }

// A return before settlement cancels cleanup.
internal fun ReaderSessionStore.markUploadRemoved(itemId: String, removed: Boolean) {
    synchronized(uploads) {
        if (uploads.isNotEmpty()) uploads[this to itemId]?.removed = removed
    }
}

internal fun ReaderSessionStore.clearIfRemovedDuringUpload(itemId: String) {
    if (uploadRemoved(itemId)) clearAcknowledgedItem(itemId) { uploadRemoved(itemId) }
}

// Use a fresh guard: the position may already have settled since the catalog snapshot.
// The state check and clear still run under the same reader lock as a new page turn.
internal fun ReaderSessionStore.clearAcknowledgedItem(itemId: String, stillRemoved: () -> Boolean = { true }) {
    beginProgressPull().use { guard ->
        guard.applyIfCurrent(itemId) {
            val position = progressByItemIdFlow.value[itemId]
            if (stillRemoved() && (position == null || position.syncState == SyncState.CLEAN)) clearItem(itemId)
        }
    }
}

/**
 * Catalog and exit have different service instances but share a store. Serialize one book through
 * settlement. A failed retry can leave exactly the same FAILED snapshot, so overlapping senders
 * must see the rejection too. Cancellation releases the next sender to recheck the queue.
 */
internal suspend fun withProgressUploadLock(
    store: ReaderSessionStore,
    progress: ReaderProgressSnapshot,
    plan: ProgressPushPlan,
    send: suspend () -> Throwable?,
): Throwable? {
    val key = store to progress.itemId
    val turn = UploadTurn(progress)
    while (true) {
        currentCoroutineContext().ensureActive()
        val active = synchronized(uploads) {
            val queued = uploads.getValue(key)
            queued.active.also { if (it == null) queued.active = turn }
        } ?: break
        val failure = active.finished.await()
        if (failure != null && plan is ProgressPushPlan.Push && active.progress == progress) return failure
    }
    var failure: Throwable? = null
    try {
        failure = send()
        return failure
    } finally {
        synchronized(uploads) { uploads.getValue(key).active = null }
        turn.finished.complete(failure)
    }
}
