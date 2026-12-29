package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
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
    val stars = book.personalRating ?: cardRating
    val note = book.personalNote.orEmpty()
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
): List<JournalReadingEvent> = buildList {
    val completed = attempts.filter { it.completed }
    for (attempt in completed) {
        requireOrbit(attempt.id != null)
        val day = checkNotNull(attempt.endedOn).day()
        val key = "attempt:${attempt.id}"
        attempt.startedOn?.let { add(event("$key:start", it.day().midnight(), false)) }
        val time = sessions.lastFinish(day) ?: day.midnight()
        add(event(key, time, true, attempt.id, attempt.updatedAt.toServerEpochMillisOrNull()))
    }
    attempts.currentStart(status, completed)?.let { add(event("start", it.midnight(), false)) }
    val finish = status?.finishedAt
    if (status?.status == BookOrbitStatus.READ.value && finish != null && completed.none { it.endedOn == finish.toString() }) {
        add(event("finish", sessions.lastFinish(finish) ?: finish.midnight(), true))
    }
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

private fun List<JournalReadingSession>.lastFinish(day: LocalDate) =
    filter { it.endedAtEpochMillis.localDay() == day }.maxOfOrNull { it.endedAtEpochMillis }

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
    // Each completed attempt is a separate read, even when both were recorded on the same day.
    fromPercent = 0.0,
    toPercent = if (finished) 1.0 else 0.0,
    fromPage = null,
    toPage = if (finished) pageCount else null,
    pageCount = pageCount,
    occurredAtEpochMillis = time,
    remoteEventId = attempt?.toString(),
    remoteUpdatedAtEpochMillis = updated,
)
