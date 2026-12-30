package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

private class UploadTurn(val progress: ReaderProgressSnapshot) {
    val finished = CompletableDeferred<Throwable?>()
    var removed = false
}

private val uploads = mutableMapOf<Pair<ReaderSessionStore, String>, UploadTurn>()

// Only a live upload needs to remember removal. A return before settlement cancels cleanup.
internal fun ReaderSessionStore.markUploadRemoved(itemId: String, removed: Boolean) {
    synchronized(uploads) {
        if (uploads.isNotEmpty()) uploads[this to itemId]?.removed = removed
    }
}

internal fun ReaderSessionStore.clearIfRemovedDuringUpload(itemId: String) {
    val turn = synchronized(uploads) { uploads[this to itemId]?.takeIf { it.removed } } ?: return
    clearAcknowledgedItem(itemId) { synchronized(uploads) { turn.removed } }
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
        val active = synchronized(uploads) { uploads.putIfAbsent(key, turn) } ?: break
        val failure = active.finished.await()
        if (failure != null && plan is ProgressPushPlan.Push && active.progress == progress) return failure
    }
    var failure: Throwable? = null
    try {
        failure = send()
        return failure
    } finally {
        synchronized(uploads) { uploads.remove(key) }
        turn.finished.complete(failure)
    }
}
