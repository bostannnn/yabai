package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import com.example.unifiedreader.journal.JournalReadingEventType.STARTED
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import javax.inject.Inject

internal fun Long.localDay(zone: ZoneId = ZoneId.systemDefault()): LocalDate =
    Instant.ofEpochMilli(this).atZone(zone).toLocalDate()

internal val BookOrbitReadingAttempt.completed get() = outcome == "completed" && endedOn != null

internal fun BookOrbitReadStatus?.newerThan(time: Long) =
    (this?.updatedAt.toServerEpochMillisOrNull() ?: Long.MIN_VALUE) > time

class BookOrbitAttempts @Inject constructor(
    private val rows: BookOrbitJournalStore,
    private val wanted: BookOrbitWantToRead? = null,
) {
    // Open the new attempt before posting the position or sitting that belongs to it.
    internal suspend fun startAgain(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal): OrbitJournal {
        val start = journal.events.filter { it.eventType == STARTED }.maxByOrNull { it.occurredAtEpochMillis }
        if (start?.syncState != SyncState.DIRTY || !start.isRestart(journal.events)) return journal
        val latest = journal.events.maxBy { it.occurredAtEpochMillis }
        val status = rows.forReading(item.bookId, api.catalog.getBook(item.bookId).readStatus)
        if (status.newerThan(start.occurredAtEpochMillis) || status?.status == BookOrbitStatus.REREADING.value) return journal
        val attempts = api.confirmedAttempts(item.bookId)
        val known = journal.events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
        val finished = latest.eventType == FINISHED && attempts.match(latest.occurredAtEpochMillis.localDay(), known) != null
        if (finished || attempts.any { it.endedOn == null && it.outcome == null }) return journal
        api.sessions.startReread(item.bookId)
        if (status?.status == BookOrbitStatus.WANT_TO_READ.value) {
            val confirmed = api.catalog.getBook(item.bookId).readStatus
            if (!confirmed.hasStarted()) return journal
            rows.queue?.session?.let { wanted?.observe(it, item, confirmed) }
        }
        val opened = rows.mark(start, "reread", clean = true)
        return journal.copy(events = journal.events.map { if (it == start) opened else it })
    }

    private fun JournalReadingEvent.isRestart(events: List<JournalReadingEvent>) =
        events.any { it.eventType == FINISHED && it.occurredAtEpochMillis < occurredAtEpochMillis }

    internal suspend fun push(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal) {
        val events = journal.events.sortedBy { it.occurredAtEpochMillis }
        val pending = events.filter { it.syncState == SyncState.DIRTY }
        if (pending.isEmpty()) return
        val book = item.bookId
        val claimed = events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toMutableSet()
        // Reserve the one completion attributable to the position PUT before matching earlier reads.
        val automatic = pending.filter { it.eventType == FINISHED && it.hasProgressReceipt() }
        for (auto in automatic) {
            val receipt = rows.reconcileCompletion(api, book, auto, startedOn(auto, journal), claimed) ?: return
            claimed.add(receipt)
        }
        for (event in pending) {
            if (event in automatic) continue
            val day = event.occurredAtEpochMillis.localDay()
            val past = events.any {
                it.occurredAtEpochMillis > event.occurredAtEpochMillis && (it.eventType == FINISHED || it.eventType == STARTED)
            }
            val status = rows.forReading(book, api.catalog.getBook(book).readStatus)
            val newer = status.newerThan(event.occurredAtEpochMillis) && !journal.openedReread(status, event)
            if (event.eventType == FINISHED) {
                val attempts = api.confirmedAttempts(book)
                val match = attempts.match(day, claimed)
                val receipt = when {
                    match != null -> match
                    event.remoteEventId == "await" && !(newer && status?.status == BookOrbitStatus.UNREAD.value) -> return
                    newer && !past -> {
                        rows.mark(event, "superseded", clean = true)
                        continue
                    }
                    else -> {
                        val later = listOfNotNull(status?.startedAt, status?.finishedAt).any { it > day }
                        val start = startedOn(event, journal)
                        if (past || later || status?.status == BookOrbitStatus.READ.value) {
                            api.sessions.createAttempt(book, start, day, "completed")
                        } else {
                            api.reading.updateStatus(book, BookOrbitStatus.READ, start, day)
                        }
                        val waiting = rows.mark(event, "await")
                        val result = api.confirmedAttempts(book).match(day, claimed) ?: return
                        rows.mark(waiting, result.toString(), clean = true)
                        claimed.add(result)
                        continue
                    }
                }
                claimed.add(receipt)
                rows.mark(event, receipt.toString(), clean = true)
            } else {
                if (event.eventType == STARTED && status?.status == BookOrbitStatus.WANT_TO_READ.value) {
                    if (newer || past) continue
                    val receipt = api.reading.updateStatus(book, BookOrbitStatus.READING, startedAt = day)
                    val confirmed = receipt?.takeIf { it.status != null } ?: api.catalog.getBook(book).readStatus
                    if (!confirmed.hasStarted()) continue
                    rows.queue?.session?.let { wanted?.observe(it, item, confirmed) }
                } else if (event.eventType == STARTED && !past && !newer && status.needsStart(day)) {
                    api.reading.updateStatus(book, BookOrbitStatus.READING, startedAt = day)
                }
                rows.mark(event, "status", clean = true)
            }
        }
    }

    private fun BookOrbitReadStatus?.hasStarted() = when (this?.status) {
        BookOrbitStatus.READING.value, BookOrbitStatus.REREADING.value, BookOrbitStatus.READ.value -> true
        else -> false
    }

    private fun BookOrbitReadStatus?.needsStart(day: LocalDate): Boolean = when (this?.status) {
        BookOrbitStatus.REREADING.value, BookOrbitStatus.READ.value -> false
        BookOrbitStatus.READING.value -> startedAt != day
        else -> true
    }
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
