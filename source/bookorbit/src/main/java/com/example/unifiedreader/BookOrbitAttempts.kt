package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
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

class BookOrbitAttempts @Inject constructor(
    private val rows: BookOrbitJournalStore,
) {
    // Open the new attempt before posting the position or sitting that belongs to it.
    internal suspend fun startAgain(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal) {
        val start = journal.events.filter { it.eventType == STARTED }.maxByOrNull { it.occurredAtEpochMillis }
        if (start?.syncState != SyncState.DIRTY || !start.isRestart(journal.events)) return
        val latest = journal.events.maxBy { it.occurredAtEpochMillis }
        val status = api.catalog.getBook(item.bookId).readStatus
        if (status.protectedStatus != null || status?.status == BookOrbitStatus.REREADING.value) return
        val attempts = api.sessions.getAttempts(item.bookId).items
        val known = journal.events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
        val finished = latest.eventType == FINISHED && attempts.any {
            it.completed && it.endedOn == latest.occurredAtEpochMillis.localDay().toString() && it.id !in known
        }
        if (!finished && attempts.none { it.endedOn == null && it.outcome == null }) api.sessions.startReread(item.bookId)
    }

    private fun JournalReadingEvent.isRestart(events: List<JournalReadingEvent>) =
        events.any { it.eventType == FINISHED && it.occurredAtEpochMillis < occurredAtEpochMillis }

    internal suspend fun push(api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal) {
        val events = journal.events.sortedBy { it.occurredAtEpochMillis }
        val pending = events.filter { it.syncState == SyncState.DIRTY }
        if (pending.isEmpty()) return
        val book = item.bookId
        val status = api.catalog.getBook(book).readStatus
        val attempts = api.sessions.getAttempts(book).items
        val claimed = events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toMutableSet()
        for (event in pending) {
            val day = event.occurredAtEpochMillis.localDay()
            val past = events.any {
                it.occurredAtEpochMillis > event.occurredAtEpochMillis && (it.eventType == FINISHED || it.eventType == STARTED)
            }
            val attempt = when (event.eventType) {
                FINISHED -> api.finish(book, Finish(day, startedOn(event, journal), past), status, attempts, claimed)
                STARTED -> {
                    if (!past && status.needsStart(day)) {
                        api.reading.updateStatus(book, BookOrbitStatus.READING, startedAt = day)
                    }
                    null
                }
                else -> null
            }
            if (attempt != null) claimed.add(attempt)
            rows.settle(event, attempt)
        }
    }

    private data class Finish(val day: LocalDate, val start: LocalDate, val past: Boolean)

    private fun BookOrbitReadStatus?.needsStart(day: LocalDate): Boolean = when {
        protectedStatus != null || this?.status == BookOrbitStatus.REREADING.value -> false
        this?.status == BookOrbitStatus.READ.value -> false
        else -> this?.status != BookOrbitStatus.READING.value || startedAt != day
    }

    private suspend fun BookOrbitApi.finish(
        book: Long,
        finish: Finish,
        status: BookOrbitReadStatus?,
        attempts: List<BookOrbitReadingAttempt>,
        claimed: Set<Long>,
    ): Long? {
        val (day, start, past) = finish
        val matching = attempts.firstOrNull { it.completed && it.endedOn == day.toString() && it.id !in claimed }
        if (matching != null || status?.status == BookOrbitStatus.READ.value && status.finishedAt == day) return matching?.id
        val laterRead = listOfNotNull(status?.startedAt, status?.finishedAt).any { it > day }
        if (past || status.protectedStatus != null || laterRead) {
            sessions.createAttempt(book, start, day, "completed")
        } else {
            reading.updateStatus(book, BookOrbitStatus.READ, status?.startedAt?.takeUnless { it > day } ?: start, day)
        }
        return sessions.getAttempts(book).items.firstOrNull {
            it.completed && it.endedOn == day.toString() && it.id !in claimed
        }?.id
    }

    private fun startedOn(event: JournalReadingEvent, journal: OrbitJournal): LocalDate {
        val end = event.occurredAtEpochMillis
        val previous = journal.events.filter { it.eventType == FINISHED && it.occurredAtEpochMillis < end }
            .maxOfOrNull { it.occurredAtEpochMillis } ?: Long.MIN_VALUE
        val first = journal.events.filter { it.eventType == STARTED }.map { it.occurredAtEpochMillis } +
            journal.sessions.map { it.startedAtEpochMillis }
        return (first.filter { it > previous && it <= end }.minOrNull() ?: end).localDay()
    }
}
