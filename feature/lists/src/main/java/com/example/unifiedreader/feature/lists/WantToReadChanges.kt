package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.core.model.runSuspendCatching

/** A status-based mirror needs the actual local delta, including undo, in the same commit. */
interface QueuedWantToRead {
    fun enqueue(entry: UserListEntryEntity, wanted: Boolean, at: Long): Boolean
    suspend fun flush()
}

class WantToReadChanges(
    private val database: UnifiedReaderDatabase,
    private val mirrors: Set<QueuedWantToRead>,
) {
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
        changed.forEach { runSuspendCatching { it.flush() } }
    }
}
