package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import java.time.LocalDate
import kotlinx.coroutines.flow.first

internal fun List<BookOrbitReadingAttempt>.match(day: LocalDate, claimed: Set<Long>): Long? =
    firstOrNull { it.completed && it.endedOn == day.toString() && it.id !in claimed }?.id

internal fun JournalReadingEvent.hasProgressReceipt() =
    remoteEventId?.substringBefore(':') in setOf("put", "auto", "repair")

// A progress PUT can close an existing open attempt. Snapshot only completed ids.
// Persist the baseline on the DIRTY event before sending so a lost response is recoverable.
internal suspend fun BookOrbitJournalStore.beforeCompletion(
    api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal?, status: BookOrbitReadStatus?, editedAt: Long,
): JournalReadingEvent? {
    val event = journal?.events?.filter { it.eventType == FINISHED && it.syncState == SyncState.DIRTY }
        ?.maxByOrNull { it.occurredAtEpochMillis } ?: return null
    return when {
        event.hasProgressReceipt() && !event.remoteEventId.orEmpty().startsWith("put:") -> event
        status.newerThan(event.occurredAtEpochMillis) && !journal.openedReread(status, event) -> {
            mark(event, "superseded", clean = true)
            null
        }
        else -> snapshotCompletion(api, item, event, editedAt)
    }
}

private suspend fun BookOrbitJournalStore.snapshotCompletion(
    api: BookOrbitApi, item: ReadableItem, event: JournalReadingEvent, editedAt: Long,
): JournalReadingEvent {
    val attempts = api.confirmedAttempts(item.bookId)
    // A previous PUT with no response is not proof of ownership of another device's
    // completion. Rebase the receipt on a fresh list before retrying.
    val ids = attempts.filter { it.completed }.mapNotNull { it.id }
    return mark(event, "put:$editedAt:" + ids.joinToString(","))
}

internal fun BookOrbitReadStatus?.needsFinish() = when (this?.status) {
    BookOrbitStatus.UNREAD.value, BookOrbitStatus.WANT_TO_READ.value, BookOrbitStatus.READING.value -> true
    else -> false
}

internal suspend fun BookOrbitApi.finishStatus(
    book: Long, event: JournalReadingEvent?, journal: OrbitJournal?, editedAt: Long,
): BookOrbitReadStatus? {
    val day = (event?.occurredAtEpochMillis ?: editedAt).localDay()
    val start = event?.let { startedOn(it, checkNotNull(journal)) }
    val receipt = reading.updateStatus(book, BookOrbitStatus.READ, start, day)
    val confirmed = receipt?.takeIf { it.status != null } ?: catalog.getBook(book).readStatus
    requireOrbit(confirmed?.status != null && !confirmed.needsFinish())
    return confirmed
}

// Only the progress uploader can complete the status transition. A same-day attempt
// may predate an unread reset and cannot confirm that a pending PATCH succeeded.
internal suspend fun BookOrbitJournalStore.reconcileCompletion(
    api: BookOrbitApi, book: Long, event: JournalReadingEvent, claimed: Set<Long>, waitForAttempt: Boolean = true,
): Long? {
    val receipt = checkNotNull(event.remoteEventId)
    if (receipt.startsWith("put:") && api.catalog.getBook(book).readStatus.needsFinish()) return null
    val day = event.occurredAtEpochMillis.localDay()
    val baseline = receipt.substringAfterLast(':').split(',').mapNotNull { it.toLongOrNull() }.toSet()
    val attempts = api.confirmedAttempts(book)
    val additions = attempts.filter { it.completed && it.id !in baseline && it.id !in claimed }
    val match = when {
        additions.isNotEmpty() -> additions.match(day, claimed)
        receipt.startsWith("repair:") -> null
        else -> attempts.match(day, claimed)
    }
    if (match != null) {
        mark(event, match.toString(), clean = true)
    } else if (!waitForAttempt || additions.isNotEmpty() || receipt.startsWith("repair:")) {
        mark(event, "superseded", clean = true)
    }
    return match
}

// A crash or page turn can leave the journal receipt behind after the finishing position is gone.
// Release it to ordinary attempt matching, which checks for an existing completion before writing.
internal suspend fun BookOrbitJournalStore.recoverFinish(
    item: ReadableItem, event: JournalReadingEvent, reader: ReaderSessionStore,
): JournalReadingEvent {
    val receipt = event.remoteEventId?.takeIf { it.startsWith("put:") } ?: return event
    reader.isHydratedFlow.first { it }
    val position = reader.getProgress(item)
    val putTime = receipt.removePrefix("put:").substringBefore(':', "").toLongOrNull()
    val waiting = position != null && position.syncState.waitingForOrbit
    val same = putTime == null || putTime == position?.updatedAtEpochMillis
    val finishing = position?.orbitWrite(item, reader.getSession(item)?.pageCount ?: item.pageCount)?.percentage
    return if (waiting && same && (finishing ?: 0.0) >= FINISHED_PERCENT) event else mark(event, null)
}
