package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.toJournalEntry
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeParseException
import kotlin.math.roundToInt
import kotlinx.serialization.SerializationException

internal fun ReadableItem.orbitEntry(book: BookOrbitBook, cardRating: Double?): ItemJournalEntry? {
    val stars = if (book.hasRating) book.personalRating else cardRating?.takeIf { it > 0 }
    val note = book.personalNote.orEmpty().trim()
    if (stars == null && note.isBlank()) return null
    val time = book.personalNoteUpdatedAt.toServerEpochMillisOrNull()
    return toJournalEntry(
        rating = stars?.times(2)?.roundToInt(),
        reviewText = note,
        reviewedAtEpochMillis = time?.takeIf { note.isNotEmpty() },
        updatedAtEpochMillis = time ?: book.readStatus?.updatedAt.toServerEpochMillisOrNull() ?: 0L,
    ).copy(remoteEntryId = remoteId, remoteReviewNoteId = remoteId, remoteUpdatedAtEpochMillis = time)
}

private fun String.day() = try {
    LocalDate.parse(this)
} catch (_: DateTimeParseException) {
    throw SerializationException("Invalid BookOrbit attempt date.")
}

private fun LocalDate.midnight() = atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()

internal fun ReadableItem.orbitEvents(
    attempts: List<BookOrbitReadingAttempt>,
    status: BookOrbitReadStatus?,
    sessions: List<JournalReadingSession>,
    remote: List<BookOrbitSession>,
): List<JournalReadingEvent> = buildList {
    val links = remote.associate { it.id?.toString() to it.attemptId }
    val completed = attempts.filter { it.completed }
    for (attempt in completed) {
        requireOrbit(attempt.id != null)
        val day = checkNotNull(attempt.endedOn).day()
        val key = "attempt:${attempt.id}"
        val last = sessions.lastFinish(day, attempt.id, links)
        val time = last ?: day.midnight()
        val evidence = last != null || (attempt.totalSessions ?: 0) > 0 || (attempt.totalSeconds ?: 0L) > 0L
        attempt.startedOn?.day()?.takeIf { it != day || evidence }?.let {
            val start = event("$key:start", it.midnight(), false)
            // Journal breaks ties by local ID. Keep the remote receipt stable.
            add(if (start.occurredAtEpochMillis == time) start.copy(id = "$id:attempt-start:${attempt.id}") else start)
        }
        add(event(key, time, true, attempt.id, attempt.updatedAt.toServerEpochMillisOrNull()))
    }
    attempts.currentStart(status, completed)?.let { add(event("start", it.midnight(), false)) }
}

private fun List<BookOrbitReadingAttempt>.currentStart(
    status: BookOrbitReadStatus?,
    completed: List<BookOrbitReadingAttempt>,
): LocalDate? {
    val open = firstOrNull { it.outcome == null && it.endedOn == null }
    val start = open?.startedOn?.day() ?: status?.startedAt ?: return null
    val active = status?.status == BookOrbitStatus.REREADING.value || status?.status == BookOrbitStatus.READING.value
    val distinct = active || completed.none { it.startedOn == start.toString() }
    return start.takeIf { status?.status != BookOrbitStatus.UNREAD.value && distinct }
}

private fun List<JournalReadingSession>.lastFinish(day: LocalDate, attempt: Long?, links: Map<String?, Long?>): Long? {
    val sameDay = filter { it.endedAtEpochMillis.localDay() == day }
    fun last(id: Long?) = sameDay.filter { links[it.remoteSessionId] == id }.maxOfOrNull { it.endedAtEpochMillis }
    return last(attempt) ?: last(null)
}

private fun ReadableItem.event(
    key: String,
    time: Long,
    finished: Boolean,
    attempt: Long? = null,
    updated: Long? = null,
) = JournalReadingEvent(
    id = "$id:$key",
    itemId = id,
    sourceType = sourceType,
    libraryId = libraryId,
    itemTitle = title,
    coverUrl = coverUrl,
    itemKind = kind,
    format = format,
    eventType = if (finished) JournalReadingEventType.FINISHED else JournalReadingEventType.STARTED,
    // Attempt status does not measure movement. Leave the endpoint to the recorded sitting.
    fromPercent = if (finished) null else 0.0,
    toPercent = if (finished) null else 0.0,
    fromPage = null,
    toPage = null,
    pageCount = pageCount,
    occurredAtEpochMillis = time,
    remoteEventId = attempt?.toString() ?: key,
    remoteUpdatedAtEpochMillis = updated,
)
