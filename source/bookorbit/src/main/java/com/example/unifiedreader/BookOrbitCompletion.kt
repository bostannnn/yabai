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
    return when {
        event.hasProgressReceipt() && !event.remoteEventId.orEmpty().startsWith("put:") -> event
        status.newerThan(event.occurredAtEpochMillis) && !journal.openedReread(status, event) -> {
            mark(event, "superseded", clean = true)
            null
        }
        else -> snapshotCompletion(api, item, event)
    }
}

private suspend fun BookOrbitJournalStore.snapshotCompletion(
    api: BookOrbitApi, item: ReadableItem, event: JournalReadingEvent,
): JournalReadingEvent {
    val attempts = api.confirmedAttempts(item.bookId)
    // A previous PUT with no response is not proof of ownership of another device's
    // completion. Rebase the receipt on a fresh list before retrying.
    val ids = attempts.filter { it.completed }.mapNotNull { it.id }
    return mark(event, "put:" + ids.joinToString(","))
}

internal suspend fun BookOrbitJournalStore.reconcileCompletion(
    api: BookOrbitApi, book: Long, event: JournalReadingEvent, start: LocalDate, claimed: Set<Long>,
): Long? {
    return Completion(this, api, book, event, start, claimed).reconcile()
}

private class Completion(
    private val rows: BookOrbitJournalStore,
    private val api: BookOrbitApi,
    private val book: Long,
    private val event: JournalReadingEvent,
    private val start: LocalDate,
    private val claimed: Set<Long>,
) {
    private val day = event.occurredAtEpochMillis.localDay()
    private val receipt = checkNotNull(event.remoteEventId)
    private val baseline = receipt.substringAfterLast(':').split(',').mapNotNull { it.toLongOrNull() }.toSet()
    private val repair = receipt.startsWith("repair:")

    suspend fun reconcile(): Long? {
        val attempts = api.confirmedAttempts(book)
        val additions = attempts.filter { it.completed && it.id !in baseline && it.id !in claimed }
        val status = api.catalog.getBook(book).readStatus
        if (!repair && additions.size > 1) return null
        val current = if (repair) receipt.substringAfter(':').substringBefore(':').toLong() else additions.singleOrNull()?.id
        val added = attempts.singleOrNull { it.id == current }
        return when {
            added != null && added.endedOn == day.toString() -> accept(current)
            current == null -> update(attempts, status)
            added == null -> recreate(additions)
            else -> repairDate(current, added, status)
        }
    }

    private suspend fun accept(id: Long?): Long? {
        rows.mark(event, id.toString(), clean = true)
        return id
    }

    private suspend fun update(attempts: List<BookOrbitReadingAttempt>, status: BookOrbitReadStatus?): Long? {
        val match = attempts.match(day, claimed)
        return when {
            match != null -> accept(match)
            receipt.startsWith("put:") || status?.status == BookOrbitStatus.READ.value -> null
            else -> {
                api.reading.updateStatus(book, BookOrbitStatus.READ, start, day)
                confirm(event)
            }
        }
    }

    private suspend fun recreate(additions: List<BookOrbitReadingAttempt>): Long? {
        val match = additions.match(day, claimed)
        if (match != null) return accept(match)
        api.sessions.createAttempt(book, start, day, "completed")
        return confirm(event)
    }

    private suspend fun repairDate(current: Long, added: BookOrbitReadingAttempt, status: BookOrbitReadStatus?): Long? {
        // Never delete an unrelated manual completion or one present before the write.
        if (receipt.startsWith("put:") || !canRepair(added, status)) return null
        val pending = rows.mark(event, "repair:$current:" + baseline.joinToString(","))
        api.sessions.deleteAttempt(book, current)
        api.sessions.createAttempt(book, start, day, "completed")
        return confirm(pending)
    }

    private fun canRepair(added: BookOrbitReadingAttempt, status: BookOrbitReadStatus?) =
        repair || (added.origin != "manual" && status?.finishedAt?.toString() == added.endedOn)

    private suspend fun confirm(pending: JournalReadingEvent): Long? {
        val waiting = rows.mark(pending, "await")
        val confirmed = api.confirmedAttempts(book).match(day, claimed + baseline) ?: return null
        rows.mark(waiting, confirmed.toString(), clean = true)
        return confirmed
    }
}
