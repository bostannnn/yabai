package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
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
            current.readOnlyKey -> listOf(BookOrbitMessage(READ_ONLY_KEY))
            else -> listOfNotNull(runSuspendCatching {
                queue.run(current) { api -> push(api, selected, artifacts) }
            }.exceptionOrNull())
        }
    }

    internal suspend fun push(
        api: BookOrbitApi,
        items: List<ReadableItem>,
        artifacts: Set<RemoteSyncArtifact> = supportedArtifacts,
    ): Set<String> {
        val edited = mutableSetOf<String>()
        val snapshot = rows.snapshot()
        for (item in items) {
            val journal = snapshot[item.id] ?: continue
            queue.forBook(item) {
                if (RemoteSyncArtifact.JOURNAL_ENTRY in artifacts) {
                    attempts.startAgain(api, item, journal)
                    attempts.push(api, item, journal)
                    if (journal.entry?.syncState == SyncState.DIRTY) {
                        pushEntry(api, item, journal)
                        edited.add(item.id)
                    }
                }
                if (RemoteSyncArtifact.READING_SESSION in artifacts) {
                    for (row in journal.sessions.sortedBy { it.startedAtEpochMillis }) {
                        if (row.syncState != SyncState.DIRTY) continue
                        val write = row.orbitWrite()
                        api.sessions.createSession(item.fileId, write)
                        rows.settle(row, write.sessionId)
                    }
                }
            }
        }
        return edited
    }

    private suspend fun pushEntry(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal) {
        var entry = journal.entry?.takeIf { it.syncState == SyncState.DIRTY } ?: return
        val id = item.bookId.toString()
        if (entry.remoteEntryId == null) {
            api.reading.updateRating(item.bookId, entry.rating?.div(2.0))
            // A failed note must never cause a retry of an already accepted rating.
            val state = if (entry.remoteReviewNoteId == null) SyncState.DIRTY else SyncState.CLEAN
            val rated = entry.copy(remoteEntryId = id, syncState = state)
            rows.settle(entry, rated)
            entry = rated
        }
        if (entry.remoteReviewNoteId == null) {
            api.reading.updateNote(item.bookId, entry.reviewText.ifBlank { null })
            rows.settle(entry, entry.copy(remoteReviewNoteId = id, syncState = SyncState.CLEAN))
        }
        if (entry.syncState == SyncState.DIRTY && entry.remoteReviewNoteId != null) {
            rows.settle(entry, entry.copy(syncState = SyncState.CLEAN))
        }
    }
}
