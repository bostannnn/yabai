package com.example.unifiedreader.data.kavita

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class KavitaRemovedJournalTest {
    @Test
    fun `Kavita full sync keeps missing rating and failed review until their books return`() = runTest {
        val book = readableItem(sourceType = SourceType.KAVITA, remoteId = "42")
        val other = readableItem(sourceType = book.sourceType, remoteId = "89", format = book.format)
        val rating = journalEntry(book, rating = 8, reviewText = "")
        val review = journalEntry(other, rating = null, reviewText = "Keep it").copy(syncState = SyncState.FAILED)
        val repository = RecordingJournalRepository(dirtyEntries = listOf(review, rating))
        val api = FakeKavitaApi(chapterInfo = KavitaChapterInfoDto(seriesId = 77))

        suspend fun sync(items: List<ReadableItem>) = pushDirtyKavitaJournalEntries(
            api = api, accessToken = "", entries = items, journalRepository = repository, itemsAreWholeCatalog = true,
        )

        assertTrue(sync(emptyList()).isEmpty())
        assertEquals(SyncState.FAILED, repository.markedSyncStates[book.id])
        assertTrue(other.id !in repository.markedSyncStates)
        assertEquals(null, api.updatedRating)
        assertEquals(null, api.updatedReviewBody)

        val waiting = listOf(review, rating.copy(syncState = SyncState.FAILED))
        assertEquals(waiting, repository.getDirtyJournalEntriesForSource(book.sourceType))
        repository.markedSyncStates.clear()
        assertTrue(sync(emptyList()).isEmpty())
        assertTrue(repository.markedSyncStates.isEmpty())
        assertTrue(sync(listOf(other, book)).isEmpty())
        assertTrue(repository.getDirtyJournalEntriesForSource(book.sourceType).isEmpty())
        assertEquals(4f, api.updatedRating ?: -1f, 0.0001f)
        assertEquals("Keep it", api.updatedReviewBody)
        assertEquals(SyncState.CLEAN, repository.markedSyncStates[book.id])
        assertEquals(SyncState.CLEAN, repository.markedSyncStates[other.id])
    }
}
