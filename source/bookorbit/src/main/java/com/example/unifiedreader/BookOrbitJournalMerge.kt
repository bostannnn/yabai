package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import kotlin.math.abs

internal fun OrbitJournal.mergeEntry(remote: ItemJournalEntry?): ItemJournalEntry? {
    val old = entry?.takeIf {
        it.remoteEntryId == null && it.remoteReviewNoteId == null && it.syncState == SyncState.CLEAN
    } ?: return remote
    return old.mergeUnlinked(remote)
}

private fun ItemJournalEntry.mergeUnlinked(remote: ItemJournalEntry?): ItemJournalEntry? {
    val ratingChanged = rating != null && rating != remote?.rating
    val note = reviewText.isNotBlank() && reviewText.trim() != remote?.reviewText.orEmpty().trim()
    if (!ratingChanged && !note) return remote ?: copy(syncState = SyncState.DIRTY)
    val book = itemId.substringAfterLast(':')
    return copy(
        rating = rating ?: remote?.rating,
        reviewText = reviewText.ifBlank { remote?.reviewText.orEmpty() },
        remoteEntryId = if (ratingChanged) "pending:${remote?.rating ?: 0}" else book,
        remoteReviewNoteId = book.takeUnless { note },
        syncState = SyncState.DIRTY,
    )
}

internal fun OrbitJournal.mergeEvents(
    incoming: List<JournalReadingEvent>, complete: Boolean,
): List<JournalReadingEvent> {
    val remote = incoming.toMutableList()
    val keep = mutableListOf<JournalReadingEvent>()
    val pending = events.filter { it.syncState == SyncState.DIRTY && it.eventType == FINISHED }
    val claimed = events.mapNotNull { it.remoteEventId?.toLongOrNull() }.toSet()
    for (event in events) {
        if (event.syncState == SyncState.LOCAL_ONLY) continue
        if (event.remoteEventId == null && event.syncState == SyncState.CLEAN) {
            val match = remote.singleOrNull {
                it.eventType == event.eventType && it.remoteEventId?.toLongOrNull() !in claimed &&
                    abs(it.occurredAtEpochMillis - event.occurredAtEpochMillis) <= JOURNAL_MATCH_WINDOW_MILLIS
            }
            if (match == null) keep.add(event.copy(syncState = SyncState.DIRTY)) else {
                remote.remove(match)
                keep.add(match.copy(id = event.id))
            }
        } else if (!complete && event.syncState == SyncState.CLEAN) {
            remote.removeAll { it.remoteEventId == event.remoteEventId }
            keep.add(event)
        }
    }
    // A provisional receipt belongs to the uploader. Do not materialize the same attempt
    // again while it is being dated or confirmed, even if a refresh races the upload.
    if (pending.isNotEmpty()) remote.removeProvisional(pending, claimed)
    return (keep + remote).distinctBy { it.id }
}

private fun MutableList<JournalReadingEvent>.removeProvisional(pending: List<JournalReadingEvent>, claimed: Set<Long>) {
    removeAll { row ->
        row.eventType == FINISHED && row.remoteEventId?.toLongOrNull() !in claimed && pending.any {
            it.hasProgressReceipt() || row.occurredAtEpochMillis.localDay() == it.occurredAtEpochMillis.localDay()
        }
    }
}
