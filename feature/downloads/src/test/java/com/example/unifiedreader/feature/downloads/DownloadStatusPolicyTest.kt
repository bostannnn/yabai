package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.Canceled
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.Canceling
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.Completed
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.Failed
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.PausedConnectivity
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.Queued
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus.Running
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class DownloadStatusPolicyTest {
    private val schedulable = setOf(Queued, PausedConnectivity, Running)
    private val waiting = setOf(Queued, PausedConnectivity)

    @Test
    fun `queue checks waiting scheduling pausing and cancellation for every status`() = runTest {
        for (status in DownloadEntryStatus.entries) {
            val entry = threeBookEntry(status).copy(errorMessage = "Original")
            val store = InMemoryDownloadQueueStore(listOf(entry))
            val scheduler = RecordingDownloadWorkScheduler()
            val queue = RemoteDownloadQueueController(store, scheduler, emptyList())
            assertEquals(status.name, status in waiting, entry.sourceType in queue.waitingSourceTypes())
            assertEquals(status.name, if (status in schedulable) 1 else 0, queue.ensureScheduled())
            assertEquals(status.name, status in schedulable, entry.id in scheduler.scheduledEntryIds)
            val settled = if (status == Canceling) Canceled else status
            assertEquals(status.name, settled, store.entries.single().status)

            store.putEntry(entry)
            assertEquals(status.name, 0, queue.ensureScheduled { false })
            val offline = if (status == Queued || status == Running) PausedConnectivity else settled
            assertEquals(status.name, offline, store.entries.single().status)
            // An already paused row must not be rewritten by the controller.
            if (status == PausedConnectivity) assertEquals(entry, store.entries.single())

            store.putEntry(entry)
            queue.cancel(entry.id)
            val canceled = when (status) {
                in waiting -> Canceled
                Running -> Canceling
                else -> status
            }
            assertEquals(status.name, canceled, store.entries.single().status)
        }
    }

    @Test
    fun `sheet grouping and active work differ from scheduling during cancellation`() {
        for (status in DownloadEntryStatus.entries) {
            val entry = threeBookEntry(status)
            val section = when (status) {
                Running, Canceling -> DownloadsSheetSection.Downloading
                Queued, PausedConnectivity -> DownloadsSheetSection.Waiting
                Failed -> DownloadsSheetSection.Failed
                Completed, Canceled -> DownloadsSheetSection.Finished
            }
            assertEquals(status.name, section, entry.sheetSection())
            assertEquals(status.name, if (status == Canceling) DownloadsSheetSection.Waiting else section, entry.rowSection())
            assertEquals(status.name, status in schedulable, entry.canCancel)
            assertEquals(status.name, status in schedulable || status == Canceling, status.blocksTrackedItemOverlap())
        }
    }

    @Test
    fun `worker checks the current status before pausing or finalizing a cancellation`() = runTest {
        for (status in DownloadEntryStatus.entries) {
            val current = threeBookEntry(status).copy(currentItemId = "book-2")
            val paused = if (status in schedulable) current.copy(status = PausedConnectivity, currentItemId = null) else current
            assertEquals(status.name, paused, afterWorkerRead(Queued, current))
            val canceled = if (status in schedulable || status == Canceling) {
                current.copy(status = Canceled, currentItemId = null, completedAtEpochMillis = 2L)
            } else {
                current
            }
            assertEquals(status.name, canceled, afterWorkerRead(Canceling, current))
        }
    }

    private suspend fun afterWorkerRead(initial: DownloadEntryStatus, current: DownloadEntry): DownloadEntry {
        // Change the row after the worker reads it, so even terminal states reach the conditional write.
        val lastRead = if (initial == Canceling) 2 else 1
        val store = InMemoryDownloadQueueStore(listOf(threeBookEntry(initial))) { _, count, queue ->
            if (count == lastRead) queue.putEntry(current)
        }
        val worker = RemoteDownloadWorkerRunner(store, emptyList(), emptyList(), canRunSource = { false }, timeProvider = { 2L })
        worker.runEntry(current.id)
        return store.entries.single()
    }
}
