package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.dao.JournalDao
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalRepository
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

internal data class OrbitJournal(
    val events: List<JournalReadingEvent> = emptyList(),
    val sessions: List<JournalReadingSession> = emptyList(),
    val entry: ItemJournalEntry? = null,
)

/** BookOrbit returns server IDs, not client IDs. An overlap is never a receipt for a pending sitting. */
class BookOrbitJournalStore @Inject constructor(
    private val database: UnifiedReaderDatabase,
    private val journal: JournalRepository,
) {
    internal suspend fun snapshot(): Map<String, OrbitJournal> = withContext(Dispatchers.IO) {
        val rows = journal.observeWriteState().first()
        val events = rows.events.filter { it.sourceType == SourceType.BOOKORBIT }.groupBy { it.itemId }
        val sessions = rows.sessions.filter { it.sourceType == SourceType.BOOKORBIT }.groupBy { it.itemId }
        val entries = rows.entries.filter { it.sourceType == SourceType.BOOKORBIT }.associateBy { it.itemId }
        (events.keys + sessions.keys + entries.keys).associateWith {
            OrbitJournal(events[it].orEmpty(), sessions[it].orEmpty(), entries[it])
        }
    }

    private suspend fun write(block: JournalDao.() -> Unit) = withContext(Dispatchers.IO) {
        database.runInTransaction(Runnable { database.journalDao().block() })
    }

    internal suspend fun settle(row: JournalReadingSession, sentId: String) = write {
        if (row.toEntity() in getReadingSessionsForItem(row.itemId)) {
            insertReadingSession(row.copy(remoteSessionId = sentId, syncState = SyncState.CLEAN).toEntity())
        }
    }

    internal suspend fun settle(row: JournalReadingEvent, attemptId: Long?) = write {
        if (row.toEntity() in getReadingEventsForItem(row.itemId)) {
            insertReadingEvent(row.copy(remoteEventId = attemptId?.toString(), syncState = SyncState.CLEAN).toEntity())
        }
    }

    internal suspend fun settle(row: ItemJournalEntry, next: ItemJournalEntry) = write {
        if (row.toEntity() == getJournalEntry(row.itemId)) insertJournalEntry(next.toEntity())
    }

    internal suspend fun settleStartsThrough(itemId: String, resetAt: Long) = write {
        val starts = getReadingEventsForItem(itemId).filter {
            it.eventType == "STARTED" && it.syncState == SyncState.DIRTY.name && it.occurredAtEpochMillis <= resetAt
        }
        insertReadingEvents(starts.map { it.copy(syncState = SyncState.CLEAN.name) })
    }

    internal suspend fun removeGone(serverIds: Set<String>) {
        val gone = snapshot().keys - serverIds
        if (gone.isNotEmpty()) write { gone.forEach { deleteItemJournal(it) } }
    }

    // Stage every page before entering Room. Compare each group again inside the transaction
    // so a reader save or a journal edit made during the pull cannot be lost.
    internal suspend fun replace(before: Map<String, OrbitJournal>, incoming: Map<String, OrbitJournal>) = write {
        for ((id, next) in incoming) {
            val old = before[id] ?: OrbitJournal()
            if (old.events.toSet() != next.events.toSet() && old.events.all { it.syncState == SyncState.CLEAN } &&
                getReadingEventsForItem(id).mapNotNull { it.toDomainOrNull() }.toSet() == old.events.toSet()
            ) {
                deleteCleanReadingEventsForSourceItems(SourceType.BOOKORBIT.name, listOf(id))
                insertReadingEvents(next.events.map { it.toEntity() })
            }
            val clean = old.sessions.filter { it.syncState == SyncState.CLEAN }
            if (clean.toSet() != next.sessions.toSet() &&
                getReadingSessionsForItem(id).mapNotNull { it.toDomainOrNull() }.toSet() == old.sessions.toSet()
            ) {
                deleteCleanReadingSessionsForSourceItems(SourceType.BOOKORBIT.name, listOf(id))
                insertReadingSessions(next.sessions.map { it.toEntity() })
            }
            val replaceable = old.entry == null || old.entry.syncState == SyncState.CLEAN
            if (old.entry != next.entry && replaceable &&
                getJournalEntry(id) == old.entry?.toEntity()
            ) {
                if (next.entry == null) deleteJournalEntry(id) else insertJournalEntry(next.entry.toEntity())
            }
        }
    }
}
