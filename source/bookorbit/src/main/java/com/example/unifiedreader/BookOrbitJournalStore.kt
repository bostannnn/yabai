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
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

private const val SHORT_SESSION_MILLIS = 10_000L

internal data class OrbitJournal(
    val events: List<JournalReadingEvent> = emptyList(),
    val sessions: List<JournalReadingSession> = emptyList(),
    val entry: ItemJournalEntry? = null,
    val attemptsComplete: Boolean = true,
    val archiveBindings: Map<String, String> = emptyMap(),
) {
    val pending get() = entry?.syncState?.waitingForOrbit == true || events.any { it.syncState.waitingForOrbit } ||
        sessions.any { it.syncState.waitingForOrbit }
    val unlinked get() = sessions.any { it.remoteSessionId == null && it.syncState == SyncState.CLEAN } ||
        events.any { it.remoteEventId == null && it.syncState == SyncState.CLEAN } ||
        (entry?.syncState == SyncState.CLEAN && entry.remoteEntryId == null && entry.remoteReviewNoteId == null)
}

// Run under the owner-switch upload lock. Recheck the rows inside Room before changing them.
internal suspend fun BookOrbitJournalStore.keepUnlinkedOnDevice() {
    val ids = snapshot().filterValues { it.unlinked }.keys
    val clean = SyncState.CLEAN.name
    val local = SyncState.LOCAL_ONLY.name
    if (ids.isNotEmpty()) write {
        for (id in ids) {
            val entry = getJournalEntry(id)
            if (entry?.syncState == clean && entry.remoteEntryId == null && entry.remoteReviewNoteId == null) {
                updateJournalEntrySyncState(id, local)
            }
            insertReadingEvents(getReadingEventsForItem(id).filter {
                it.syncState == clean && it.remoteEventId == null
            }.map { it.copy(syncState = local) })
            insertReadingSessions(getReadingSessionsForItem(id).filter {
                it.syncState == clean && it.remoteSessionId == null
            }.map { it.copy(syncState = local) })
        }
    }
}

/** BookOrbit returns server IDs, not client IDs. An overlap is never a receipt for a pending sitting. */
class BookOrbitJournalStore @Inject constructor(
    internal val database: UnifiedReaderDatabase,
    internal val journal: JournalRepository,
    internal val queue: BookOrbitQueue? = null,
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

    internal suspend fun write(block: JournalDao.() -> Unit) = withContext(Dispatchers.IO) {
        database.runInTransaction(Runnable { database.journalDao().block() })
    }

    internal suspend fun settle(row: JournalReadingSession, sentId: String, noContent: Boolean) = write {
        if (row.toEntity() in getReadingSessionsForItem(row.itemId)) {
            if (noContent && row.durationMillis < SHORT_SESSION_MILLIS) deleteReadingSessionsByIds(listOf(row.id))
            else insertReadingSession(row.copy(remoteSessionId = sentId, syncState = SyncState.CLEAN).toEntity())
        }
    }

    internal suspend fun mark(row: JournalReadingEvent, receipt: String?, clean: Boolean = false): JournalReadingEvent {
        val next = row.copy(remoteEventId = receipt, syncState = if (clean) SyncState.CLEAN else SyncState.DIRTY)
        write {
            requireOrbit(row.toEntity() in getReadingEventsForItem(row.itemId))
            insertReadingEvent(next.toEntity())
        }
        return next
    }

    internal suspend fun entry(id: String) = withContext(Dispatchers.IO) {
        database.journalDao().getJournalEntry(id)?.toDomainOrNull()
    }

    internal suspend fun acceptDetail(id: String, old: ItemJournalEntry?, next: ItemJournalEntry?) = write {
        if (old != null && (old.syncState != SyncState.CLEAN || old.remoteEntryId == null)) return@write
        if (getJournalEntry(id) == old?.toEntity() && old != next) {
            if (next == null) deleteJournalEntry(id) else insertJournalEntry(next.toEntity())
        }
    }

    internal suspend fun supersedeThrough(itemId: String, resetAt: Long) = write {
        val pending = getReadingEventsForItem(itemId).filter {
            it.syncState == SyncState.DIRTY.name && it.occurredAtEpochMillis <= resetAt
        }
        insertReadingEvents(pending.map { it.copy(syncState = SyncState.CLEAN.name, remoteEventId = "reset") })
    }

    // Stage every page before entering Room. Compare each group again inside the transaction
    // so a reader save or a journal edit made during the pull cannot be lost.
    internal suspend fun replace(before: Map<String, OrbitJournal>, incoming: Map<String, OrbitJournal>) {
        val run = currentCoroutineContext()[OrbitSyncRun]
        write {
            for ((id, next) in incoming) {
                val old = before[id] ?: OrbitJournal()
                if (!replaceRows(this, id, old, next, strict = false)) run?.skipped?.add(id)
            }
        }
    }

    internal suspend fun replaceChanged(id: String, old: OrbitJournal, next: OrbitJournal): Boolean {
        var saved = false
        write { saved = replaceRows(this, id, old, next, strict = true) }
        return saved
    }

    private fun replaceRows(
        dao: JournalDao, id: String, old: OrbitJournal, next: OrbitJournal, strict: Boolean,
    ): Boolean = with(dao) {
        val fields = OrbitReplacement(old, next)
        val sameEvents = !fields.checkEvents(strict) ||
            getReadingEventsForItem(id).mapNotNull { it.toDomainOrNull() }.toSet() == old.events.toSet()
        val sameSessions = !fields.checkSessions(strict) ||
            getReadingSessionsForItem(id).mapNotNull { it.toDomainOrNull() }.toSet() == old.sessions.toSet()
        val sameEntry = !fields.checkEntry(strict) || getJournalEntry(id) == old.entry?.toEntity()
        val current = sameEvents && sameSessions && sameEntry
        if (strict && !current) return@with false

        next.archiveBindings.forEach { (row, key) -> bindArchive(row, key) }
        if (sameEvents) fields.writeEvents(dao, id)
        if (sameSessions) fields.writeSessions(dao, id)
        if (sameEntry) fields.writeEntry(dao, id)
        current
    }
}

private class OrbitReplacement(old: OrbitJournal, private val next: OrbitJournal) {
    private val events = old.events.toSet() != next.events.toSet()
    private val sessions = old.sessions.filter { it.syncState == SyncState.CLEAN }.toSet() != next.sessions.toSet()
    private val entry = old.entry != next.entry && (old.entry == null || old.entry.syncState == SyncState.CLEAN)

    fun checkEvents(strict: Boolean) = strict || events
    fun checkSessions(strict: Boolean) = strict || sessions
    fun checkEntry(strict: Boolean) = strict || entry

    fun writeEvents(dao: JournalDao, id: String) {
        if (!events) return
        dao.deleteCleanReadingEventsForSourceItems(SourceType.BOOKORBIT.name, listOf(id))
        dao.insertReadingEvents(next.events.map { it.toEntity() })
    }

    fun writeSessions(dao: JournalDao, id: String) {
        if (!sessions) return
        dao.deleteCleanReadingSessionsForSourceItems(SourceType.BOOKORBIT.name, listOf(id))
        dao.insertReadingSessions(next.sessions.map { it.toEntity() })
    }

    fun writeEntry(dao: JournalDao, id: String) {
        if (!entry) return
        if (next.entry == null) dao.deleteJournalEntry(id) else dao.insertJournalEntry(next.entry.toEntity())
    }
}
