package com.example.unifiedreader.core.database

import com.example.unifiedreader.core.database.entity.ItemJournalEntryEntity
import com.example.unifiedreader.core.database.entity.JournalReadingEventEntity
import com.example.unifiedreader.core.database.entity.JournalReadingSessionEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class JournalSourceGuardTest {
    @Test
    fun `all journal mappers preserve known rows and reject unknown sources`() {
        SourceType.entries.forEach { source ->
            val event = event(source.name)
            val session = session(source.name)
            val entry = entry(source.name)
            assertEquals(event, checkNotNull(event.toDomainOrNull()).toEntity())
            assertEquals(session, checkNotNull(session.toDomainOrNull()).toEntity())
            assertEquals(entry, checkNotNull(entry.toDomainOrNull()).toEntity())
            assertNull(event.copy(sourceType = "FUTURE_SERVER").toDomainOrNull())
            assertNull(session.copy(sourceType = "FUTURE_SERVER").toDomainOrNull())
            assertNull(entry.copy(sourceType = "FUTURE_SERVER").toDomainOrNull())
        }
    }

    @Test
    fun `other enum defaults still apply to known journal rows`() {
        val event = event("LOCAL").copy(itemKind = "BOOK", format = "EPUB", eventType = "CONTINUED", syncState = "CLEAN")
        val session = session("LOCAL").copy(itemKind = "BOOK", format = "EPUB", mediaType = "BOOK", syncState = "CLEAN")
        val entry = entry("LOCAL").copy(itemKind = "BOOK", format = "EPUB", syncState = "CLEAN")
        assertEquals(event, checkNotNull(event.copy(
            itemKind = "FUTURE", format = "FUTURE", eventType = "FUTURE", syncState = "FUTURE",
        ).toDomainOrNull()).toEntity())
        assertEquals(session, checkNotNull(session.copy(
            itemKind = "FUTURE", format = "FUTURE", mediaType = "FUTURE", syncState = "FUTURE",
        ).toDomainOrNull()).toEntity())
        assertEquals(entry, checkNotNull(entry.copy(
            itemKind = "FUTURE", format = "FUTURE", syncState = "FUTURE",
        ).toDomainOrNull()).toEntity())
    }
}

private fun event(source: String) = JournalReadingEventEntity(
    id = "event", itemId = "item", sourceType = source, libraryId = "library", itemTitle = "Title", coverUrl = "cover",
    itemKind = "COMIC", format = "CBZ", eventType = "FINISHED", fromPercent = 0.1, toPercent = 1.0,
    fromPage = 1, toPage = 10, pageCount = 10, occurredAtEpochMillis = 123L,
    remoteEventId = "remote-event", remoteUpdatedAtEpochMillis = 456L, syncState = "DIRTY",
)

private fun session(source: String) = JournalReadingSessionEntity(
    id = "session", itemId = "item", sourceType = source, libraryId = "library", itemTitle = "Title", coverUrl = "cover",
    itemKind = "COMIC", format = "CBZ", mediaType = "COMIC", startedAtEpochMillis = 123L, endedAtEpochMillis = 456L,
    durationMillis = 333L, fromPercent = 0.1, toPercent = 1.0, fromPage = 1, toPage = 10, pageCount = 10,
    remoteSessionId = "remote-session", remoteUpdatedAtEpochMillis = 789L, syncState = "FAILED",
)

private fun entry(source: String) = ItemJournalEntryEntity(
    itemId = "item", sourceType = source, libraryId = "library", itemTitle = "Title", coverUrl = "cover",
    itemKind = "COMIC", format = "CBZ", rating = 7, reviewText = "Review", reviewedAtEpochMillis = 123L,
    updatedAtEpochMillis = 456L, remoteEntryId = "remote-entry", remoteReviewNoteId = "note",
    remoteUpdatedAtEpochMillis = 789L, syncState = "DIRTY",
)
