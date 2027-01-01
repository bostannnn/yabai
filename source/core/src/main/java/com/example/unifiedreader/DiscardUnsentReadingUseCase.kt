package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.isPendingUploadState
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingSession
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Resolve one displayed book. A new edit can have the same timestamp as the one in the dialog. */
class DiscardUnsentReadingUseCase @Inject constructor(
    private val database: UnifiedReaderDatabase,
    private val reader: ReaderSessionStore,
    private val locks: JournalUploadLocks,
) {
    suspend operator fun invoke(id: String, shown: List<Any>) {
        val source = remoteItemSourceType(id)?.takeIf { it == SourceType.GRIMMORY || it == SourceType.KAVITA } ?: return
        withContext(Dispatchers.IO) {
            if (shown.any { it is ReaderProgressSnapshot }) reader.flushPendingWrites()
            locks.withLock(source) {
                database.runInTransaction(Runnable {
                    if (database.remoteCatalogDao().getLibraryItemById(id) != null) return@Runnable
                    discardJournal(id, source, shown)
                    discardPlace(id, shown)
                })
            }
        }
    }

    private fun discardJournal(id: String, source: SourceType, shown: List<Any>) {
        val journal = database.journalDao()
        val sessions = shown.filterIsInstance<JournalReadingSession>().mapTo(hashSetOf()) { it.toEntity() }
        if (sessions.isNotEmpty()) {
            journal.getReadingSessionsForItem(id)
                .filter { it.sourceType == source.name && it.syncState.isPendingUploadState && it in sessions }
                .map { it.id }.chunked(BatchSize).forEach { journal.deleteReadingSessionsByIds(it) }
        }
        val entry = shown.filterIsInstance<ItemJournalEntry>().singleOrNull()?.toEntity() ?: return
        if (entry.sourceType == source.name && entry.syncState.isPendingUploadState && entry == journal.getJournalEntry(id)) {
            // Even a successful upload can leave no remote IDs. Room keeps no previous rating or review.
            journal.updateJournalEntrySyncState(id, SyncState.CLEAN.name)
        }
    }

    private fun discardPlace(id: String, shown: List<Any>) {
        val expected = shown.filterIsInstance<ReaderProgressSnapshot>().singleOrNull() ?: return
        if (expected.itemId != id || expected.syncState == SyncState.CLEAN) return
        val stored = database.readingProgressDao().getByItemId(id)
        reader.beginProgressPull().use { guard ->
            guard.applyIfCurrent(id) {
                if (reader.progressByItemIdFlow.value[id] == expected && stored == expected.toEntity()) {
                    // clearItem guards against late reader saves, but its own disk writes are asynchronous.
                    database.readingProgressDao().deleteByItemId(id)
                    database.readerSessionStateDao().deleteByItemId(id)
                    reader.clearItem(id)
                }
            }
        }
    }
}

private const val BatchSize = 500
