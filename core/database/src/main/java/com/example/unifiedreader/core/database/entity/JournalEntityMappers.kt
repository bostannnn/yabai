package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession

fun JournalReadingEventEntity.toDomainOrNull(): JournalReadingEvent? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    return JournalReadingEvent(
        id = id,
        itemId = itemId,
        sourceType = source,
        libraryId = libraryId,
        itemTitle = itemTitle,
        coverUrl = coverUrl,
        itemKind = itemKind.toReadableItemKindOrDefault(),
        format = format.toFormatTypeOrDefault(),
        eventType = eventType.toJournalReadingEventTypeOrDefault(),
        fromPercent = fromPercent,
        toPercent = toPercent,
        fromPage = fromPage,
        toPage = toPage,
        pageCount = pageCount,
        occurredAtEpochMillis = occurredAtEpochMillis,
        remoteEventId = remoteEventId,
        remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis,
        syncState = syncState.toSyncStateOrDefault(),
    )
}

fun JournalReadingEvent.toEntity(): JournalReadingEventEntity = JournalReadingEventEntity(
    id = id,
    itemId = itemId,
    sourceType = sourceType.name,
    libraryId = libraryId,
    itemTitle = itemTitle,
    coverUrl = coverUrl,
    itemKind = itemKind.name,
    format = format.name,
    eventType = eventType.name,
    fromPercent = fromPercent,
    toPercent = toPercent,
    fromPage = fromPage,
    toPage = toPage,
    pageCount = pageCount,
    occurredAtEpochMillis = occurredAtEpochMillis,
    remoteEventId = remoteEventId,
    remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis,
    syncState = syncState.name,
)

fun JournalReadingSessionEntity.toDomainOrNull(): JournalReadingSession? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    return JournalReadingSession(
        id = id,
        itemId = itemId,
        sourceType = source,
        libraryId = libraryId,
        itemTitle = itemTitle,
        coverUrl = coverUrl,
        itemKind = itemKind.toReadableItemKindOrDefault(),
        format = format.toFormatTypeOrDefault(),
        mediaType = mediaType.toJournalMediaTypeOrDefault(),
        startedAtEpochMillis = startedAtEpochMillis,
        endedAtEpochMillis = endedAtEpochMillis,
        durationMillis = durationMillis,
        fromPercent = fromPercent,
        toPercent = toPercent,
        fromPage = fromPage,
        toPage = toPage,
        pageCount = pageCount,
        remoteSessionId = remoteSessionId,
        remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis,
        syncState = syncState.toSyncStateOrDefault(),
    )
}

fun JournalReadingSession.toEntity(): JournalReadingSessionEntity = JournalReadingSessionEntity(
    id = id,
    itemId = itemId,
    sourceType = sourceType.name,
    libraryId = libraryId,
    itemTitle = itemTitle,
    coverUrl = coverUrl,
    itemKind = itemKind.name,
    format = format.name,
    mediaType = mediaType.name,
    startedAtEpochMillis = startedAtEpochMillis,
    endedAtEpochMillis = endedAtEpochMillis,
    durationMillis = durationMillis,
    fromPercent = fromPercent,
    toPercent = toPercent,
    fromPage = fromPage,
    toPage = toPage,
    pageCount = pageCount,
    remoteSessionId = remoteSessionId,
    remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis,
    syncState = syncState.name,
)

fun ItemJournalEntryEntity.toDomainOrNull(): ItemJournalEntry? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    return ItemJournalEntry(
        itemId = itemId,
        sourceType = source,
        libraryId = libraryId,
        itemTitle = itemTitle,
        coverUrl = coverUrl,
        itemKind = itemKind.toReadableItemKindOrDefault(),
        format = format.toFormatTypeOrDefault(),
        rating = rating,
        reviewText = reviewText,
        reviewedAtEpochMillis = reviewedAtEpochMillis,
        updatedAtEpochMillis = updatedAtEpochMillis,
        remoteEntryId = remoteEntryId,
        remoteReviewNoteId = remoteReviewNoteId,
        remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis,
        syncState = syncState.toSyncStateOrDefault(),
    )
}

fun ItemJournalEntry.toEntity(): ItemJournalEntryEntity = ItemJournalEntryEntity(
    itemId = itemId,
    sourceType = sourceType.name,
    libraryId = libraryId,
    itemTitle = itemTitle,
    coverUrl = coverUrl,
    itemKind = itemKind.name,
    format = format.name,
    rating = rating,
    reviewText = reviewText,
    reviewedAtEpochMillis = reviewedAtEpochMillis,
    updatedAtEpochMillis = updatedAtEpochMillis,
    remoteEntryId = remoteEntryId,
    remoteReviewNoteId = remoteReviewNoteId,
    remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis,
    syncState = syncState.name,
)

private fun String.toSourceTypeOrNull(): SourceType? =
    SourceType.entries.firstOrNull { it.name == this }

private fun String.toFormatTypeOrDefault(): FormatType =
    FormatType.entries.firstOrNull { it.name == this } ?: FormatType.EPUB

private fun String.toReadableItemKindOrDefault(): ReadableItemKind =
    ReadableItemKind.entries.firstOrNull { it.name == this } ?: ReadableItemKind.BOOK

private fun String.toJournalReadingEventTypeOrDefault(): JournalReadingEventType =
    JournalReadingEventType.entries.firstOrNull { it.name == this } ?: JournalReadingEventType.CONTINUED

private fun String.toJournalMediaTypeOrDefault(): JournalMediaType =
    JournalMediaType.entries.firstOrNull { it.name == this } ?: JournalMediaType.BOOK

private fun String.toSyncStateOrDefault(): SyncState =
    SyncState.entries.firstOrNull { it.name == this } ?: SyncState.CLEAN
