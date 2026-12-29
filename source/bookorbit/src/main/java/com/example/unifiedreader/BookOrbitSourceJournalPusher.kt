package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.journal.ItemJournalEntry
import kotlin.math.roundToInt
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import javax.inject.Inject

class BookOrbitSourceJournalPusher @Inject constructor(
    private val queue: BookOrbitQueue,
    private val rows: BookOrbitJournalStore,
    private val attempts: BookOrbitAttempts,
) : SourceRemoteJournalPusher {
    override val sourceType = SourceType.BOOKORBIT
    override val supportedArtifacts = setOf(RemoteSyncArtifact.JOURNAL_ENTRY, RemoteSyncArtifact.READING_SESSION)

    // The registry holds JournalUploadLocks for this call.
    override suspend fun pushPendingJournalEntries(
        items: List<ReadableItem>,
        artifacts: Set<RemoteSyncArtifact>,
    ): List<Throwable> {
        val current = queue.session ?: return emptyList()
        val selected = items.filter { it.sourceType == sourceType && current.canUpload(it) }
        return when {
            selected.isEmpty() || current.queueHeld -> emptyList()
            current.readOnlyKey -> emptyList()
            else -> listOfNotNull(runSuspendCatching {
                val failures = OrbitFailures(queue)
                queue.run(current) { api -> push(api, selected, artifacts, OrbitJournalSync(failures)) }
                failures.problem()?.let { throw it }
            }.exceptionOrNull())
        }
    }

    internal suspend fun push(
        api: BookOrbitApi,
        items: List<ReadableItem>,
        artifacts: Set<RemoteSyncArtifact> = supportedArtifacts,
        sync: OrbitJournalSync,
        cards: Map<String, BookOrbitCatalogEntry> = emptyMap(),
    ) {
        val snapshot = rows.snapshot()
        for (item in items) {
            val journal = snapshot[item.id] ?: continue
            sync.failures.attempt(item) {
                if (RemoteSyncArtifact.JOURNAL_ENTRY in artifacts) {
                    val opened = attempts.startAgain(api, item, journal)
                    attempts.push(api, item, opened)
                    if (journal.entry?.syncState == SyncState.DIRTY) {
                        pushEntry(api, item, journal, cards[item.id])
                        if (journal.entry.remoteEntryId?.startsWith("pending:") != false) sync.edited.add(item.id)
                    }
                }
                if (RemoteSyncArtifact.READING_SESSION in artifacts) {
                    for (row in journal.sessions.sortedBy { it.startedAtEpochMillis }) {
                        if (row.syncState != SyncState.DIRTY) continue
                        val write = row.orbitWrite()
                        val noContent = api.sessions.createSession(item.fileId, write)
                        rows.settle(row, write.sessionId, noContent)
                    }
                }
            }
        }
    }

    private suspend fun pushEntry(
        api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal, card: BookOrbitCatalogEntry?,
    ) {
        var entry = journal.entry ?: return
        val id = item.bookId.toString()
        val book = api.catalog.getBook(item.bookId)
        requireOrbit(book.id == item.bookId)
        val receipt = entry.remoteEntryId
        if (receipt == null || receipt.startsWith("pending:")) {
            val acknowledged = receipt?.substringAfter(':')?.toIntOrNull()?.takeIf { it > 0 }
            requireOrbit(book.hasRating || card != null)
            val stars = if (book.hasRating) book.personalRating else card?.personalRating
            val remote = stars?.times(2)?.roundToInt()?.takeIf { it > 0 }
            val changedElsewhere = remote != acknowledged
            if (!changedElsewhere && remote != entry.rating) api.reading.updateRating(item.bookId, entry.rating?.div(2.0))
            val rated = entry.copy(
                remoteEntryId = id, rating = if (changedElsewhere) remote else entry.rating,
                syncState = if (entry.remoteReviewNoteId == null) SyncState.DIRTY else SyncState.CLEAN,
            )
            rows.settle(entry, rated)
            entry = rated
        }
        if (entry.remoteReviewNoteId == null) pushNote(api, item, entry, book)
    }

    private suspend fun pushNote(api: BookOrbitApi, item: ReadableItem, entry: ItemJournalEntry, book: BookOrbitBook) {
        val time = book.personalNoteUpdatedAt.toServerEpochMillisOrNull()
        val newer = time != null && time > (entry.reviewedAtEpochMillis ?: entry.updatedAtEpochMillis)
        val note = book.personalNote.orEmpty().trim()
        if (!newer && note != entry.reviewText.trim()) api.reading.updateNote(item.bookId, entry.reviewText.trim().ifBlank { null })
        val text = if (newer) note else entry.reviewText
        rows.settle(entry, entry.copy(
            remoteReviewNoteId = item.bookId.toString(), syncState = SyncState.CLEAN, reviewText = text,
            reviewedAtEpochMillis = (if (newer) time else entry.reviewedAtEpochMillis)?.takeIf { text.isNotBlank() },
            remoteUpdatedAtEpochMillis = time,
        ))
    }
}
