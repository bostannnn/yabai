package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.launch

/** Reopen retained list snapshots when an account or its persisted cache owner changes. */
interface ListCacheOwner {
    val activeOwner: String?
    val cacheOwners: Flow<String?>
}

/** A status-based mirror needs the actual local delta, including undo, in the same commit. */
interface QueuedWantToRead {
    fun enqueue(entry: UserListEntryEntity, wanted: Boolean, at: Long): Boolean
    suspend fun flush()
    fun visibleEntries(rows: Flow<List<UserListEntryEntity>>): Flow<List<UserListEntryEntity>> = rows
}

class WantToReadChanges(
    private val database: UnifiedReaderDatabase,
    private val mirrors: Set<QueuedWantToRead>,
    private val scope: CoroutineScope,
) {
    private val running = mutableSetOf<QueuedWantToRead>()
    private val again = mutableSetOf<QueuedWantToRead>()

    internal fun visibleEntries(rows: Flow<List<UserListEntryEntity>>) =
        mirrors.fold(rows) { current, mirror -> mirror.visibleEntries(current) }

    internal suspend fun applyEdit(at: Long, edit: () -> Unit) {
        val changed = mutableSetOf<QueuedWantToRead>()
        fun snapshot() = database.userListDao().getEntries(UserListIds.WantToRead).associateBy { it.itemId }
        fun enqueue(entry: UserListEntryEntity, wanted: Boolean) {
            mirrors.filterTo(changed) { it.enqueue(entry, wanted, at) }
        }
        database.runInTransaction(Runnable {
            val before = snapshot()
            edit()
            val after = snapshot()
            before.forEach { (id, row) -> if (id !in after) enqueue(row, false) }
            after.forEach { (id, row) -> if (id !in before) enqueue(row, true) }
        })
        // A failed push leaves the edit durable. Pulls bypass this hook.
        changed.forEach(::schedule)
    }

    // One worker per mirror, at most one more pass for edits that arrived during a write.
    // The application job owns cancellation. The editor and other mirrors don't wait for it.
    private fun schedule(mirror: QueuedWantToRead) {
        synchronized(running) {
            if (!running.add(mirror)) {
                again.add(mirror)
                return
            }
        }
        scope.launch {
            do {
                currentCoroutineContext().ensureActive()
                runSuspendCatching { mirror.flush() }
                val more = synchronized(running) {
                    again.remove(mirror).also { if (!it) running.remove(mirror) }
                }
            } while (more)
        }
    }
}
