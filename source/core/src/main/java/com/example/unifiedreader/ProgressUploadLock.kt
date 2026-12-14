package com.example.unifiedreader

import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

private class UploadTurn(val progress: ReaderProgressSnapshot) {
    val finished = CompletableDeferred<Throwable?>()
}

private val uploads = mutableMapOf<Pair<ReaderSessionStore, String>, UploadTurn>()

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
