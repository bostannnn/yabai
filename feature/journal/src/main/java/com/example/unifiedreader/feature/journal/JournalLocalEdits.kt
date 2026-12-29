package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile

// For independent book fields, a missing acknowledgement on a pending entry means that
// field changed. Preserve an earlier outstanding change across a second edit or a restart.
internal fun ItemJournalEntry.forLocalEdit(previous: ItemJournalEntry?): ItemJournalEntry {
    val profile = sourceType.profile
    val edit = copy(
        remoteEntryId = previous?.remoteEntryId,
        remoteReviewNoteId = previous?.remoteReviewNoteId,
        remoteUpdatedAtEpochMillis = previous?.remoteUpdatedAtEpochMillis,
        syncState = profile.localJournalWriteSyncState,
    )
    if (!profile.independentJournalFields) return edit
    val book = previous?.remoteEntryId ?: previous?.remoteReviewNoteId ?: itemId.substringAfterLast(':')
    val pending = previous?.syncState == SyncState.DIRTY
    return edit.copy(
        remoteEntryId = book.takeUnless { rating != previous?.rating || pending && previous?.remoteEntryId == null },
        remoteReviewNoteId = book.takeUnless {
            reviewText != previous?.reviewText.orEmpty() || pending && previous?.remoteReviewNoteId == null
        },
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
