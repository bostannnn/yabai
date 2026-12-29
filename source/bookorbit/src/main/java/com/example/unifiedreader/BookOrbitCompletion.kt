package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingAttempt
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import java.time.LocalDate

internal fun List<BookOrbitReadingAttempt>.match(day: LocalDate, claimed: Set<Long>): Long? =
    firstOrNull { it.completed && it.endedOn == day.toString() && it.id !in claimed }?.id

internal fun JournalReadingEvent.hasProgressReceipt() =
    remoteEventId?.substringBefore(':') in setOf("put", "auto", "repair")

// A progress PUT can close an existing open attempt. Snapshot only completed ids.
// Persist the baseline on the DIRTY event before sending so a lost response is recoverable.
internal suspend fun BookOrbitJournalStore.beforeCompletion(
    api: BookOrbitApi, item: ReadableItem, journal: OrbitJournal?, status: BookOrbitReadStatus?,
): JournalReadingEvent? {
    val event = journal?.events?.filter { it.eventType == FINISHED && it.syncState == SyncState.DIRTY }
        ?.maxByOrNull { it.occurredAtEpochMillis } ?: return null
    if (event.hasProgressReceipt() && !event.remoteEventId.orEmpty().startsWith("put:")) return event
    if (status.newerThan(event.occurredAtEpochMillis) && !journal.openedReread(status, event)) {
        mark(event, "superseded", clean = true)
        return null
    }
    val attempts = api.confirmedAttempts(item.bookId)
    // A previous PUT with no response is not proof of ownership of another device's
    // completion. Rebase the receipt on a fresh list before retrying.
    val ids = attempts.filter { it.completed }.mapNotNull { it.id }
    return mark(event, "put:" + ids.joinToString(","))
}

internal suspend fun BookOrbitJournalStore.reconcileCompletion(
    api: BookOrbitApi, book: Long, event: JournalReadingEvent, start: LocalDate, claimed: Set<Long>,
): Long? {
    val day = event.occurredAtEpochMillis.localDay()
    val receipt = checkNotNull(event.remoteEventId)
    val attempts = api.confirmedAttempts(book)
    val baseline = receipt.substringAfterLast(':').split(',').mapNotNull { it.toLongOrNull() }.toSet()
    val repair = receipt.startsWith("repair:")
    val additions = attempts.filter { it.completed && it.id !in baseline && it.id !in claimed }
    val status = api.catalog.getBook(book).readStatus
    var pending = event
    val current = if (repair) receipt.substringAfter(':').substringBefore(':').toLong() else {
        if (additions.size > 1) return null
        additions.singleOrNull()?.id
    }
    val added = attempts.singleOrNull { it.id == current }
    if (added != null && added.endedOn == day.toString()) {
        mark(event, current.toString(), clean = true)
        return current
    }
    if (current != null) {
        // The recorded contract has DELETE and POST, no attempt edit. Never delete an
        // unrelated manual completion or one present before the write.
        if (added != null) {
            if (receipt.startsWith("put:")) return null
            if (!repair && (added.origin == "manual" || status?.finishedAt?.toString() != added.endedOn)) return null
            pending = mark(event, "repair:$current:" + baseline.joinToString(","))
            api.sessions.deleteAttempt(book, current)
        } else {
            additions.match(day, claimed)?.let {
                mark(event, it.toString(), clean = true)
                return it
            }
        }
        api.sessions.createAttempt(book, start, day, "completed")
    } else {
        attempts.match(day, claimed)?.let {
            mark(event, it.toString(), clean = true)
            return it
        }
        if (receipt.startsWith("put:") || status?.status == BookOrbitStatus.READ.value) return null
        api.reading.updateStatus(book, BookOrbitStatus.READ, start, day)
    }
    val waiting = mark(pending, "await")
    val confirmed = api.confirmedAttempts(book).match(day, claimed + baseline) ?: return null
    mark(waiting, confirmed.toString(), clean = true)
    return confirmed
}
