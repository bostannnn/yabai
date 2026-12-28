package com.example.unifiedreader.journal

import com.example.unifiedreader.core.model.runSuspendCatching
import java.util.WeakHashMap
import java.util.logging.Logger
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async

/** The app's repository shares one queue across all its recorders, including the reader's last flush. */
interface JournalWriteOwner {
    val journalWrites: JournalWriteQueue? get() = null
}

class JournalWriteQueue(private val scope: CoroutineScope) {
    private val tails = mutableMapOf<String, CompletableDeferred<Unit>>()
    private val deletedAt = WeakHashMap<String, Long>()
    private var order = 0L

    // Replace even an equal key so the live reader's item keeps its own book's state reachable.
    fun startVisit(itemId: String): Long = synchronized(tails) {
        val deleted = deletedAt.remove(itemId) ?: 0L
        deletedAt[itemId] = deleted
        ++order
    }

    fun submitVisit(
        itemId: String,
        operation: String,
        started: Long?,
        write: suspend () -> Unit,
    ): Deferred<Result<Unit>> {
        return submit(itemId, operation) {
            // Check after waiting: a delete ahead of us may have failed or succeeded.
            if (started != null) {
                val deleted = synchronized(tails) { deletedAt[itemId] } ?: return@submit
                if (started < deleted) return@submit
            }
            write()
        }
    }

    fun submitDelete(itemId: String, delete: suspend () -> Unit): Deferred<Result<Unit>> =
        enqueue(itemId, "delete journal entry") { reserved ->
            delete()
            synchronized(tails) { if (itemId in deletedAt) deletedAt[itemId] = reserved }
        }

    fun <T> submit(itemId: String, operation: String, write: suspend () -> T): Deferred<Result<T>> =
        enqueue(itemId, operation) { write() }

    private fun <T> enqueue(itemId: String, operation: String, write: suspend (Long) -> T): Deferred<Result<T>> {
        // Reserve before dispatch. Two dispatchers can start the coroutines in the opposite order.
        val done = CompletableDeferred<Unit>()
        val (previous, reserved) = synchronized(tails) { tails.put(itemId, done) to ++order }
        val result = scope.async {
            previous?.await()
            runSuspendCatching { write(reserved) }.onFailure { error ->
                Logger.getLogger("Journal").warning("Could not $operation (${error.javaClass.simpleName})")
            }
        }
        fun release() {
            synchronized(tails) {
                if (tails[itemId] === done) tails.remove(itemId)
            }
            done.complete(Unit)
        }
        result.invokeOnCompletion {
            // Cancellation can finish this coroutine before it even reaches await().
            if (previous == null || previous.isCompleted) release() else previous.invokeOnCompletion { release() }
        }
        return result
    }
}
