package com.example.unifiedreader.feature.downloads

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import java.io.IOException
import java.util.UUID
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class DownloadRecoveryTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val name = "recovery-${UUID.randomUUID()}.db"

    @After
    fun removeDatabase() {
        context.deleteDatabase(name)
    }

    private suspend fun withStore(block: suspend (RoomDownloadQueueStore) -> Unit) {
        val database = Room.databaseBuilder(context, UnifiedReaderDatabase::class.java, name).build()
        try {
            block(RoomDownloadQueueStore(database.downloadQueueDao()))
        } finally {
            database.close()
        }
    }

    @Test
    fun interruptedBatchSurvivesReopeningOfflineAndOnlyResumesMissingFiles() = runBlocking {
        val entry = threeBookEntry(DownloadEntryStatus.Queued)
        val source = TestRemoteItemDownloadDataSource { item ->
            if (item.id == "book-2") throw CancellationException("Worker stopped")
        }
        withStore { store ->
            store.putEntry(entry)
            val runner = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())
            assertEquals(RemoteDownloadWorkerOutcome.Stopped, runner.runEntry(entry.id))
        }
        val scheduler = RecordingDownloadWorkScheduler()
        withStore { store ->
            val controller = RemoteDownloadQueueController(store, scheduler, listOf(source))
            assertEquals(0, controller.ensureScheduled { false })
            assertEquals(DownloadEntryStatus.PausedConnectivity, store.getEntry(entry.id)?.status)
        }
        withStore { store ->
            val reconnected = TestRemoteItemDownloadDataSource()
            val controller = RemoteDownloadQueueController(store, scheduler, listOf(reconnected))
            assertEquals(1, controller.ensureScheduled())
            assertEquals(listOf(entry.id), scheduler.scheduledEntryIds)
            val runner = RemoteDownloadWorkerRunner(store, listOf(reconnected), emptyList())
            assertEquals(RemoteDownloadWorkerOutcome.Success, runner.runEntry(entry.id))
            assertEquals(listOf("book-2", "book-3"), reconnected.downloadedItemIds)
            assertEquals(DownloadEntryStatus.Completed, store.getEntry(entry.id)?.status)
            assertEquals(entry.trackedItemIds, store.getEntry(entry.id)?.completedItemIds)
        }
    }

    @Test
    fun providerWrappingSystemStopInIOExceptionLeavesWorkQueued() = runBlocking {
        val entry = threeBookEntry(DownloadEntryStatus.Queued)
        withStore { store ->
            store.putEntry(entry)
            val source = TestRemoteItemDownloadDataSource { item ->
                if (item.id == "book-2") {
                    currentCoroutineContext().cancel()
                    throw IOException("Request interrupted")
                }
            }
            val runner = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())
            launch { runner.runEntry(entry.id) }.join()
            val saved = checkNotNull(store.getEntry(entry.id))
            assertEquals(DownloadEntryStatus.Queued, saved.status)
            assertEquals(setOf("book-1"), saved.completedItemIds)
            assertNull(saved.errorMessage)
        }
    }

    @Test
    fun offlinePauseFinishesCurrentFileWithoutStartingTheNextOne() = runBlocking {
        val entry = threeBookEntry(DownloadEntryStatus.Queued)
        withStore { store ->
            store.putEntry(entry)
            val source = TestRemoteItemDownloadDataSource {
                store.updateStatus(entryId = entry.id, status = DownloadEntryStatus.PausedConnectivity)
            }
            val runner = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())
            assertEquals(RemoteDownloadWorkerOutcome.Success, runner.runEntry(entry.id))
            assertEquals(listOf("book-1"), source.downloadedItemIds)
            assertEquals(setOf("book-1"), store.getEntry(entry.id)?.completedItemIds)
            assertEquals(DownloadEntryStatus.PausedConnectivity, store.getEntry(entry.id)?.status)
        }
    }

    @Test
    fun lateReadErrorPreservesCancellation() = lateFailure(DownloadEntryStatus.Canceling, DownloadEntryStatus.Canceled)

    @Test
    fun lateReadErrorPreservesOfflinePause() =
        lateFailure(DownloadEntryStatus.PausedConnectivity, DownloadEntryStatus.PausedConnectivity)

    @Test
    fun ordinaryFailureRemainsRetryable() = lateFailure(DownloadEntryStatus.Running, DownloadEntryStatus.Failed)

    private fun lateFailure(interruption: DownloadEntryStatus, expected: DownloadEntryStatus) = runBlocking {
        val entry = threeBookEntry(DownloadEntryStatus.Queued)
        withStore { store ->
            store.putEntry(entry)
            val source = TestRemoteItemDownloadDataSource { item ->
                if (item.id == "book-2") {
                    store.updateStatus(entryId = entry.id, status = interruption)
                    throw IOException("Disconnected")
                }
            }
            val runner = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())
            val outcome = runner.runEntry(entry.id)
            val saved = checkNotNull(store.getEntry(entry.id))
            assertEquals(expected, saved.status)
            assertEquals(setOf("book-1"), saved.completedItemIds)
            if (expected == DownloadEntryStatus.Failed) {
                assertEquals(RemoteDownloadWorkerOutcome.Failure, outcome)
                assertEquals("Disconnected", saved.errorMessage)
            } else {
                assertNull(saved.errorMessage)
                if (expected == DownloadEntryStatus.Canceled) assertEquals(RemoteDownloadWorkerOutcome.Canceled, outcome)
            }
        }
    }
}
