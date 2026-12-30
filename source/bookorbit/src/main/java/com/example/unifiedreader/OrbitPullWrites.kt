package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncLocator
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

// The app store joins jobs without propagating their errors. Check the actual Room rows,
// including deletions. The full pull has concurrent detail loaders, then one write barrier.
internal class OrbitPullWrites(private val delegate: ProgressSyncStore) : ProgressSyncStore by delegate {
    private class Expected(val row: ReaderProgressSnapshot?, val pages: Int?)
    private val writes = ConcurrentHashMap<String, Expected>()

    override fun saveProgress(
        item: ReadableItem, locator: ProgressSyncLocator, isFinished: Boolean, isExplicitUnreadReset: Boolean,
        syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Long,
    ) {
        val row = ReaderProgressSnapshot(
            item.id, locator.locatorType, locator.page, locator.cfi, locator.percent,
            isFinished, isExplicitUnreadReset, syncState, updatedAtEpochMillis,
        )
        writes[item.id] = Expected(row, pageCount)
        delegate.saveProgress(item, locator, isFinished, isExplicitUnreadReset, syncState, pageCount, updatedAtEpochMillis)
    }

    override fun clearProgress(itemId: String) {
        writes[itemId] = Expected(null, null)
        delegate.clearProgress(itemId)
    }

    // A previous failed write can be visible in memory, making the retry look like a no-op.
    fun expectCurrent(id: String, row: ReaderProgressSnapshot?) {
        writes.putIfAbsent(id, Expected(row, null))
    }

    suspend fun unconfirmed(reader: ReaderSessionStore, rows: BookOrbitJournalStore): Set<String> = withContext(Dispatchers.IO) {
        reader.flushPendingWrites()
        val missing = mutableSetOf<String>()
        val db = rows.database
        for (ids in writes.keys.toList().chunked(LIST_BATCH_SIZE)) {
            val positions = db.readingProgressDao().getByItemIds(ids).associate { it.itemId to it.toSnapshot() }
            val counted = ids.filter { writes[it]?.pages != null }
            val counts = if (counted.isEmpty()) emptyMap() else
                db.readerSessionStateDao().getByItemIds(counted).associate { it.itemId to it.pageCount }
            for (id in ids) {
                val expected = writes.getValue(id)
                if (positions[id] != expected.row || counts[id] != expected.pages) missing.add(id)
            }
        }
        missing
    }
}
