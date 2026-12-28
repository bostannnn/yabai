package com.example.unifiedreader.feature.downloads

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ReplacementDownloadTest {
    private val database = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(),
        UnifiedReaderDatabase::class.java,
    ).build()
    private val store = RoomDownloadQueueStore(database.downloadQueueDao())
    private val source = TestRemoteItemDownloadDataSource()
    private val queue = RemoteDownloadQueueController(store, RecordingDownloadWorkScheduler(), listOf(source))
    private val book = threeBookEntry(DownloadEntryStatus.Completed).actionItems.first().toReadableItem()

    @After
    fun closeDatabase() = database.close()

    @Test
    fun schedulerFailureDoesNotBlockAnotherAttempt() = runBlocking {
        val brokenScheduler = object : DownloadWorkScheduler {
            override suspend fun scheduleEntry(entryId: String) = error("Cannot schedule")
            override fun cancelEntry(entryId: String) = Unit
        }
        val broken = RemoteDownloadQueueController(store, brokenScheduler, listOf(source))
        val result = broken.enqueue(book, emptyList())

        assertEquals(DownloadQueueOutcome.SchedulingFailed, result.outcome)
        assertNull(result.entryId)
        assertEquals(DownloadEntryStatus.Failed, store.getEntries().single().status)
        assertEquals(DownloadQueueOutcome.Queued, queue.enqueue(book, emptyList()).outcome)
    }

    @Test
    fun rejectedReplacementLeavesTheOldCopyAndNoReservation() = runBlocking {
        source.downloadToLocalStorage(book)
        val scheduler = object : DownloadWorkScheduler {
            override suspend fun scheduleEntry(entryId: String) = error("Schedule rejected")
            override fun cancelEntry(entryId: String) = Unit
        }
        val controller = RemoteDownloadQueueController(store, scheduler, listOf(source))
        val result = controller.enqueueReplacement(book, { true }) { source.deleteStoredDocument(book) }

        assertEquals(DownloadQueueOutcome.SchedulingFailed, result?.outcome)
        assertTrue(store.getEntries().isEmpty())
        assertTrue(source.storedDocumentUri(book) != null)
    }

    @Test
    fun replacementIsReservedAndScheduledBeforeDeletionAndWorkerWaits() = runBlocking {
        source.downloadToLocalStorage(book)
        val worker = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())
        val scheduler = RecordingDownloadWorkScheduler()
        val controller = RemoteDownloadQueueController(store, scheduler, listOf(source))
        val result = controller.enqueueReplacement(book, { true }) {
            val id = scheduler.scheduledEntryIds.single()
            assertEquals(DownloadEntryStatus.Queued, store.getEntry(id)?.status)
            val work = async(start = kotlinx.coroutines.CoroutineStart.UNDISPATCHED) { worker.runEntry(id) }
            assertFalse(work.isCompleted)
            source.deleteStoredDocument(book)
        }

        val id = checkNotNull(result?.entryId)
        withTimeout(5_000) { assertTrue(controller.awaitReplacement(id, book.id)) }
        assertEquals(listOf(book.id, book.id), source.downloadedItemIds)
    }

    @Test
    fun activeBatchAndOfflineSourceBothProtectTheStoredCopy() = runBlocking {
        source.downloadToLocalStorage(book)
        val offline = queue.enqueueReplacement(book, { false }) { source.deleteStoredDocument(book) }
        assertEquals(DownloadQueueOutcome.SchedulingFailed, offline?.outcome)
        val batch = threeBookEntry(DownloadEntryStatus.Running)
        store.putEntry(batch)
        assertNull(queue.enqueueReplacement(book, { true }) { source.deleteStoredDocument(book) })
        assertEquals(batch.id, store.getEntries().single().id)
        assertTrue(source.storedDocumentUri(book) != null)
    }

    @Test
    fun lateSchedulerFailureDoesNotOverwriteRunningWork() = runBlocking {
        val scheduler = object : DownloadWorkScheduler {
            override suspend fun scheduleEntry(entryId: String) {
                store.updateStatus(entryId, DownloadEntryStatus.Running)
                error("Late failure")
            }
            override fun cancelEntry(entryId: String) = Unit
        }
        val controller = RemoteDownloadQueueController(store, scheduler, listOf(source))
        val result = controller.enqueue(book, emptyList())
        assertEquals(store.getEntries().single().id, result.entryId)
        assertEquals(DownloadEntryStatus.Running, store.getEntries().single().status)
    }

    @Test
    fun fastCompletionBeforeObservationRequiresTheRightStoredBook() = runBlocking {
        val id = checkNotNull(queue.enqueue(book, emptyList()).entryId)
        val worker = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())
        assertEquals(RemoteDownloadWorkerOutcome.Success, worker.runEntry(id))
        withTimeout(5_000) {
            assertTrue(queue.awaitReplacement(id, book.id))
            assertFalse(queue.awaitReplacement(id, "other"))
            source.deleteStoredDocument(book)
            assertFalse(queue.awaitReplacement(id, book.id))
        }
    }

    @Test
    fun staleSuccessAndUnrelatedJobsCannotMaskFailureCancellationOrRemoval() = runBlocking {
        val old = threeBookEntry(DownloadEntryStatus.Completed)
        store.putEntry(old.copy(completedItemIds = old.trackedItemIds))
        store.putEntry(old.copy(id = "other", status = DownloadEntryStatus.Failed))
        withTimeout(5_000) {
            val id = checkNotNull(queue.enqueue(book, emptyList()).entryId)
            assertNull(queue.enqueue(book, emptyList()).entryId)
            val waiting = async { queue.awaitReplacement(id, book.id) }
            store.updateStatus(id, DownloadEntryStatus.PausedConnectivity)
            queue.cancel(id)
            assertFalse(waiting.await())
            val nextId = checkNotNull(queue.enqueue(book, emptyList()).entryId)
            store.updateStatus(nextId, DownloadEntryStatus.Failed)
            assertFalse(queue.awaitReplacement(nextId, book.id))
            store.deleteEntry(nextId)
            assertFalse(queue.awaitReplacement(nextId, book.id))
        }
    }
}
