package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile

// Independent fields share a row. Keep the acknowledged half-star value in the rating
// receipt while it is pending, including through a second edit or process restart.
internal fun ItemJournalEntry.forLocalEdit(
    previous: ItemJournalEntry?, editRating: Boolean = true, editReview: Boolean = true,
): ItemJournalEntry {
    val profile = sourceType.profile
    val edit = copy(
        remoteEntryId = previous?.remoteEntryId,
        remoteReviewNoteId = previous?.remoteReviewNoteId,
        remoteUpdatedAtEpochMillis = previous?.remoteUpdatedAtEpochMillis,
        syncState = profile.localJournalWriteSyncState,
    )
    if (!profile.independentJournalFields) return edit
    val book = itemId.substringAfterLast(':')
    val pending = previous?.syncState == SyncState.DIRTY
    val changedRating = editRating && rating != previous?.rating
    val changedText = editReview && reviewText.trim() != previous?.reviewText.orEmpty().trim()
    if (!changedRating && !changedText && previous != null) return previous
    val ratingReceipt = when {
        pending && previous?.remoteEntryId?.startsWith("pending:") == true -> previous.remoteEntryId
        changedRating -> "pending:${previous?.rating ?: 0}"
        else -> book
    }
    return edit.copy(
        syncState = if (changedRating || changedText) SyncState.DIRTY else SyncState.CLEAN,
        rating = if (changedRating) rating else previous?.rating,
        reviewText = if (changedText) reviewText else previous?.reviewText.orEmpty(),
        reviewedAtEpochMillis = if (changedText) updatedAtEpochMillis else previous?.reviewedAtEpochMillis,
        remoteEntryId = ratingReceipt,
        remoteReviewNoteId = book.takeUnless { changedText || pending && previous?.remoteReviewNoteId == null },
    )
}

internal fun JournalReadingEvent.forLocalProgress(previous: JournalReadingEvent?): JournalReadingEvent {
    if (!sourceType.profile.syncReadingAttempts) return this
    // A same-day continuation can reuse a pulled start row. Only a transition needs a status write.
    val changed = eventType != JournalReadingEventType.CONTINUED &&
        (previous?.id != id || eventType != previous.eventType)
    return if (changed) copy(syncState = SyncState.DIRTY, remoteEventId = null, remoteUpdatedAtEpochMillis = null) else this
}

// Keep a distinct start when a whole attempt happens offline on a single day.
internal fun JournalReadingEvent.canCombineWith(input: JournalProgressInput): Boolean =
    localDateKey(occurredAtEpochMillis) == localDateKey(input.occurredAtEpochMillis) &&
        eventType != JournalReadingEventType.FINISHED &&
        !(sourceType.profile.syncReadingAttempts && input.isFinished && eventType == JournalReadingEventType.STARTED)

// Day-only attempts may start and finish at the same instant. A restart needs to see the finish.
internal fun List<JournalReadingEvent>.latestForProgress(): JournalReadingEvent? = maxWithOrNull(
    compareBy<JournalReadingEvent> { it.occurredAtEpochMillis }.thenBy {
        it.sourceType.profile.syncReadingAttempts && it.eventType == JournalReadingEventType.FINISHED
    },
)
