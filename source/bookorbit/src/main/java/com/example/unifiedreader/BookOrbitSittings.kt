package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.toReadableFormatTypeOrNull
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitSessionWrite
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.journalMediaType
import java.time.Instant
import kotlinx.serialization.SerializationException

private const val ID_LIMIT = 64
internal const val PERCENT_SCALE = 100.0
private const val SECOND = 1000L

internal fun JournalReadingSession.orbitWrite(): BookOrbitSessionWrite {
    val key = if (id.length <= ID_LIMIT) id else id.sha256Hex()
    return BookOrbitSessionWrite(
        sessionId = key,
        startedAt = Instant.ofEpochMilli(startedAtEpochMillis).toString(),
        endedAt = Instant.ofEpochMilli(endedAtEpochMillis).toString(),
        durationSeconds = (durationMillis / SECOND).toInt(),
        endProgress = toPercent?.times(PERCENT_SCALE),
        progressDelta = toPercent?.let { end -> fromPercent?.let { (end - it) * PERCENT_SCALE } },
    )
}

internal fun String?.orbitTime(): Long = toServerEpochMillisOrNull()
    ?: throw SerializationException("Missing BookOrbit time.")

internal fun BookOrbitSession.fileFormat(item: ReadableItem): FormatType =
    if (format.equals("cb7", ignoreCase = true)) FormatType.CBZ else format.toReadableFormatTypeOrNull() ?: item.format

internal fun ReadableItem.orbitSessions(
    remote: List<BookOrbitSession>,
    previous: List<JournalReadingSession>,
    counts: Map<Long, Int> = emptyMap(),
): List<JournalReadingSession> {
    val local = previous.filter {
        it.syncState != SyncState.LOCAL_ONLY && it.remoteSessionId?.toLongOrNull() == null
    }.toMutableList()
    val known = previous.filter { it.syncState != SyncState.LOCAL_ONLY }.associateBy { it.remoteSessionId }
    val listed = remote.filter { it.bookId == bookId }.distinctBy { it.id }
    val result = listed.map { row ->
        val actual = row.fileFormat(this)
        val length = when {
            actual.isComicReaderFormat() -> row.bookFileId?.let(counts::get)
            row.bookFileId != null && row.bookFileId != fileId -> null
            else -> pageCount
        }
        copy(format = actual, pageCount = length).toSitting(row, local, known, listed)
    }
    return result + local.filter { it.remoteSessionId == null }.map {
        if (it.syncState == SyncState.CLEAN) it.copy(syncState = SyncState.DIRTY) else it
    }
}

internal const val JOURNAL_MATCH_WINDOW_MILLIS = 60_000L

private fun ReadableItem.toSitting(
    row: BookOrbitSession,
    local: MutableList<JournalReadingSession>,
    known: Map<String?, JournalReadingSession>,
    listed: List<BookOrbitSession>,
): JournalReadingSession {
    val start = row.startedAt.orbitTime()
    val end = row.endedAt.orbitTime()
    val seconds = row.durationSeconds ?: throw SerializationException("Missing BookOrbit duration.")
    requireOrbit(row.id != null && end >= start && seconds >= 0)
    val remoteId = row.id.toString()
    val existing = known[remoteId] ?: local.matchSitting(start, listed)
    if (existing != null) local.remove(existing)
    if (existing?.syncState?.waitingForOrbit == true) return existing
    val to = row.endProgress ?: row.progressTo
    return JournalReadingSession(
        id = existing?.id ?: "$id:file:${row.bookFileId ?: "unknown"}:session:$remoteId",
        itemId = id,
        sourceType = sourceType,
        libraryId = libraryId,
        itemTitle = title,
        coverUrl = coverUrl,
        itemKind = kind,
        format = format,
        mediaType = journalMediaType(),
        startedAtEpochMillis = start,
        endedAtEpochMillis = end,
        durationMillis = seconds * SECOND,
        fromPercent = row.startFraction(to, existing),
        toPercent = if (row.hasEnd) to.fraction() else existing?.toPercent,
        fromPage = null,
        toPage = null,
        pageCount = pageCount?.takeIf { it > 0 },
        remoteSessionId = remoteId,
        remoteUpdatedAtEpochMillis = end,
    )
}

private fun Double?.fraction() = this?.div(PERCENT_SCALE)?.coerceIn(0.0, 1.0)

private fun BookOrbitSession.startFraction(end: Double?, previous: JournalReadingSession?): Double? {
    if (!hasStart && !(hasEnd && end == null)) return previous?.fromPercent
    val start = progressFrom ?: end?.let { value -> progressDelta?.let { value - it } }
    return start.fraction()
}

private fun List<JournalReadingSession>.matchSitting(start: Long, listed: List<BookOrbitSession>) =
    singleOrNull { it.startedAtEpochMillis == start }
        ?: singleOrNull { kotlin.math.abs(it.startedAtEpochMillis - start) <= JOURNAL_MATCH_WINDOW_MILLIS }
            ?.takeIf { candidate ->
                listed.count {
                    kotlin.math.abs(it.startedAt.orbitTime() - candidate.startedAtEpochMillis) <= JOURNAL_MATCH_WINDOW_MILLIS
                } == 1
            }
