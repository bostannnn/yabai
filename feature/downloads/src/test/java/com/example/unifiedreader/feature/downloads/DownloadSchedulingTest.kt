package com.example.unifiedreader.feature.downloads

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class DownloadSchedulingTest {
    private val database = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(),
        UnifiedReaderDatabase::class.java,
    ).build()
    private val store = RoomDownloadQueueStore(database.downloadQueueDao())
    private val scheduled = mutableListOf<String>()
    private var onSchedule: suspend (String) -> Unit = {}
    private val scheduler = object : DownloadWorkScheduler {
        override suspend fun scheduleEntry(entryId: String) {
            scheduled += entryId
            onSchedule(entryId)
        }

        override fun cancelEntry(entryId: String) = Unit
    }
    private val queue = RemoteDownloadQueueController(store, scheduler, listOf(TestRemoteItemDownloadDataSource()))
    private val batch = threeBookEntry(DownloadEntryStatus.Queued)

    @After
    fun closeDatabase() = database.close()

    @Test
    fun onlyFailedAndCanceledEntriesCanBeRetried() = runBlocking {
        for (status in DownloadEntryStatus.entries) {
            val entry = batch.copy(status = status, completedItemIds = setOf("book-1"))
            store.putEntry(entry)
            scheduled.clear()
            queue.retry(entry.id)
            queue.retry(entry.id)
            val after = checkNotNull(store.getEntry(entry.id))
            assertEquals(status.name, if (entry.canRetry) 1 else 0, scheduled.size)
            assertEquals(if (entry.canRetry) DownloadEntryStatus.Queued else status, after.status)
            assertEquals(entry.completedItemIds, after.completedItemIds)
        }
    }

    @Test
    fun lateEnqueueErrorDoesNotReplaceConnectivityPauseWithFailure() = runBlocking {
        onSchedule = { id ->
            store.updateStatus(id, DownloadEntryStatus.PausedConnectivity)
            error("Late rejection")
        }
        val result = queue.enqueueBatch(batch.actionItems.map { it.toReadableItem() }, emptyList())
        assertEquals(DownloadEntryStatus.PausedConnectivity, store.getEntries().single().status)
        assertEquals(DownloadQueueOutcome.Queued, result.outcome)
        onSchedule = {}
        assertEquals(1, queue.ensureScheduled())
    }

    @Test
    fun schedulingPassDoesNotReviveAnEntryThatFailedWhileAwaitingThePreviousOne() = runBlocking {
        store.putEntry(batch)
        val later = batch.copy(id = "later", createdAtEpochMillis = 0)
        store.putEntry(later)
        onSchedule = { store.updateStatus(later.id, DownloadEntryStatus.Failed) }
        assertEquals(1, queue.ensureScheduled())
        assertEquals(listOf(batch.id), scheduled)
    }

    @Test
    fun lateRejectionCannotFailANewerRetryAndOtherBooksCanStillStart() = runBlocking {
        val started = CompletableDeferred<String>()
        val release = CompletableDeferred<Unit>()
        onSchedule = { id ->
            if (started.complete(id)) {
                release.await()
                error("Rejected after cancellation")
            }
        }
        withTimeout(5_000) {
            val pending = async { queue.enqueue(batch.actionItems.first().toReadableItem(), emptyList()) }
            val id = started.await()
            queue.cancel(id)
            val retry = async(start = CoroutineStart.UNDISPATCHED) { queue.retry(id) }
            val other = queue.enqueue(batch.actionItems.last().toReadableItem(), emptyList())
            assertEquals(DownloadQueueOutcome.Queued, other.outcome)
            assertFalse(retry.isCompleted)
            release.complete(Unit)
            pending.await()
            retry.await()
            assertEquals(DownloadEntryStatus.Queued, store.getEntry(id)?.status)
            assertEquals(listOf(id, other.entryId, id), scheduled)
        }
    }

    @Test
    fun rejectedRetryPreservesBatchProgressAndCanBeRetriedOffline() = runBlocking {
        val entry = batch.copy(status = DownloadEntryStatus.Failed, completedItemIds = setOf("book-1"))
        store.putEntry(entry)
        onSchedule = { error("Cannot enqueue") }
        queue.retry(entry.id)
        val failed = checkNotNull(store.getEntry(entry.id))
        assertTrue(failed.canRetry)
        assertEquals(entry.completedItemIds, failed.completedItemIds)
        queue.retry(entry.id) { false }
        val waiting = checkNotNull(store.getEntry(entry.id))
        assertEquals(DownloadEntryStatus.PausedConnectivity, waiting.status)
        assertEquals(entry.completedItemIds, waiting.completedItemIds)
        onSchedule = {}
        assertEquals(1, queue.ensureScheduled())
        assertEquals(listOf(entry.id, entry.id), scheduled)
    }
}
