package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import com.example.unifiedreader.journal.JournalReadingEventType.STARTED
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import javax.inject.Inject
import kotlinx.coroutines.flow.first

internal fun Long.localDay(zone: ZoneId = ZoneId.systemDefault()): LocalDate =
    Instant.ofEpochMilli(this).atZone(zone).toLocalDate()

internal val BookOrbitReadingAttempt.completed get() = outcome == "completed" && endedOn != null

internal fun BookOrbitReadStatus?.newerThan(time: Long) =
    (this?.updatedAt.toServerEpochMillisOrNull() ?: Long.MIN_VALUE) > time

class BookOrbitAttempts @Inject constructor(
    private val rows: BookOrbitJournalStore,
    private val reader: ReaderSessionStore,
    private val wanted: BookOrbitWantToRead? = null,
) {
    internal suspend fun startAgain(api: BookOrbitApi, items: List<ReadableItem>, failures: OrbitFailures) {
        val requests = rows.rereads()
        for (item in items) {
            val tap = requests[item.id] ?: continue
            val reset = reader.getProgress(item)?.takeIf { it.isExplicitUnreadReset }?.updatedAtEpochMillis
            failures.attempt(item) { rows.sendReread(api, item, tap, reset) }
        }
    }

    private fun waitingForPosition(item: ReadableItem, pending: List<JournalReadingEvent>): Boolean {
        val position = reader.getProgress(item) ?: return false
        return position.syncState.waitingForOrbit && pending.any {
            it.eventType == FINISHED && (position.isFinished || it.occurredAtEpochMillis == position.updatedAtEpochMillis)
        }
    }

    internal suspend fun push(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal) {
        reader.isHydratedFlow.first { it }
        val events = journal.events.sortedBy { it.occurredAtEpochMillis }
        val pending = events.filter { it.syncState == SyncState.DIRTY }
        if (pending.isEmpty() || waitingForPosition(item, pending)) return
        val batch = OrbitAttemptBatch(rows, wanted, api, item, journal, events)
        // Reserve the one completion attributable to the position PUT before matching earlier reads.
        val automatic = pending.filter { it.eventType == FINISHED && it.hasProgressReceipt() }
        for (auto in automatic) {
            if (!batch.reserve(auto)) return
        }
        for (event in pending) {
            if (event !in automatic && !batch.send(event)) break
        }
    }
}

internal fun BookOrbitReadStatus?.hasStarted() = when (this?.status) {
    BookOrbitStatus.READING.value, BookOrbitStatus.REREADING.value, BookOrbitStatus.READ.value -> true
    else -> false
}

internal fun startedOn(event: JournalReadingEvent, journal: OrbitJournal): LocalDate {
    val end = event.occurredAtEpochMillis
    val previous = journal.events.filter { it.eventType == FINISHED && it.occurredAtEpochMillis < end }
        .maxOfOrNull { it.occurredAtEpochMillis } ?: Long.MIN_VALUE
    val first = journal.events.filter { it.eventType == STARTED }.map { it.occurredAtEpochMillis } +
        journal.sessions.map { it.startedAtEpochMillis }
    return (first.filter { it > previous && it <= end }.minOrNull() ?: end).localDay()
}

internal fun OrbitJournal.openedReread(status: BookOrbitReadStatus?, event: JournalReadingEvent) =
    status?.status == BookOrbitStatus.REREADING.value && events.filter {
        it.eventType == STARTED && it.occurredAtEpochMillis <= event.occurredAtEpochMillis
    }.maxByOrNull { it.occurredAtEpochMillis }?.remoteEventId == "reread"
