package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType.FINISHED
import kotlin.math.abs

internal fun OrbitJournal.mergeEntry(remote: ItemJournalEntry?): ItemJournalEntry? {
    val old = entry ?: return remote
    if (old.remoteEntryId != null || old.remoteReviewNoteId != null || old.syncState != SyncState.CLEAN) return remote
    val rating = old.rating != null && old.rating != remote?.rating
    val note = old.reviewText.isNotBlank() && old.reviewText.trim() != remote?.reviewText.orEmpty().trim()
    if (!rating && !note && remote != null) return remote
    if (!rating && !note) return old.copy(syncState = SyncState.DIRTY)
    val book = old.itemId.substringAfterLast(':')
    return old.copy(
        rating = old.rating ?: remote?.rating,
        reviewText = old.reviewText.ifBlank { remote?.reviewText.orEmpty() },
        remoteEntryId = if (rating) "pending:${remote?.rating ?: 0}" else book,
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
                    abs(it.occurredAtEpochMillis - event.occurredAtEpochMillis) <= 60_000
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
    if (pending.isNotEmpty()) remote.removeAll { row ->
        row.eventType == FINISHED && row.remoteEventId?.toLongOrNull() !in claimed && pending.any {
            it.hasProgressReceipt() || row.occurredAtEpochMillis.localDay() == it.occurredAtEpochMillis.localDay()
        }
    }
    return (keep + remote).distinctBy { it.id }
}
