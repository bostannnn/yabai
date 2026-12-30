package com.example.unifiedreader.data.grimmory

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class GrimmoryRemovedJournalTest {
    @Test
    fun `Grimmory full sync keeps missing rating and failed review until their books return`() = runTest {
        val book = readableItem(sourceType = SourceType.GRIMMORY, remoteId = "88", format = FormatType.EPUB)
        val other = readableItem(sourceType = book.sourceType, remoteId = "89", format = book.format)
        val rating = journalEntry(book, rating = 8, reviewText = "")
        val review = journalEntry(other, rating = null, reviewText = "Keep it").copy(syncState = SyncState.FAILED)
        val repository = RecordingJournalRepository(dirtyEntries = listOf(review, rating))
        val api = FakeGrimmoryApi()

        suspend fun sync(items: List<ReadableItem>) = pushDirtyGrimmoryJournalEntries(
            api = api, accessToken = "", entries = items, journalRepository = repository, itemsAreWholeCatalog = true,
        )

        assertTrue(sync(emptyList()).isEmpty())
        assertEquals(SyncState.FAILED, repository.markedSyncStates[book.id])
        assertTrue(other.id !in repository.markedSyncStates)
        assertEquals(null, api.updatedRating)
        assertEquals(null, api.createdNoteContent)

        val waiting = listOf(review, rating.copy(syncState = SyncState.FAILED))
        assertEquals(waiting, repository.getDirtyJournalEntriesForSource(book.sourceType))
        repository.markedSyncStates.clear()
        assertTrue(sync(emptyList()).isEmpty())
        assertTrue(repository.markedSyncStates.isEmpty())
        assertTrue(sync(listOf(other, book)).isEmpty())
        assertTrue(repository.getDirtyJournalEntriesForSource(book.sourceType).isEmpty())
        assertEquals(8, api.updatedRating)
        assertEquals("Keep it", api.createdNoteContent)
        assertEquals(SyncState.CLEAN, repository.markedSyncStates[book.id])
        assertEquals(SyncState.CLEAN, repository.markedSyncStates[other.id])
    }
}
