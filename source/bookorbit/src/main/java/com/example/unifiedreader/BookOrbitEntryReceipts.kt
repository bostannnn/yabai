package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.ItemJournalEntry

// Rating and note share a row. A concurrent edit keeps its desired values and all unrelated receipts.
internal suspend fun BookOrbitJournalStore.settle(
    sent: ItemJournalEntry, next: ItemJournalEntry, raced: (ItemJournalEntry) -> ItemJournalEntry,
): Boolean {
    var unchanged = false
    write {
        val current = getJournalEntry(sent.itemId) ?: return@write
        unchanged = current == sent.toEntity()
        if (unchanged) {
            insertJournalEntry(next.toEntity())
        } else if (current.syncState == SyncState.DIRTY.name) {
            val edit = current.toDomainOrNull() ?: return@write
            val updated = raced(edit)
            if (updated != edit) insertJournalEntry(updated.toEntity())
        }
    }
    return unchanged
}
