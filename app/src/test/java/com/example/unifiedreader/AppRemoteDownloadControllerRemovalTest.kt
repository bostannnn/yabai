package com.example.unifiedreader

import android.os.Looper
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.downloads.DownloadQueueOutcome
import com.example.unifiedreader.feature.downloads.RemoteDownloadQueueController
import com.example.unifiedreader.feature.downloads.RemoteDownloadWorkerRunner
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.downloads.restoreRemovedDownloads
import com.example.unifiedreader.feature.reader.core.ReaderOpenFailure
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppRemoteDownloadControllerRemovalTest {
    private val book = sampleItem(format = FormatType.CBZ).copy(remoteFileType = "series")
    private val other = book.copy(id = "other", remoteId = "other")
    private val stored = mutableSetOf(book.id)
    private val files = FakeRemoteDownloadDataSource(book.sourceType, stored)
    private val release = CompletableDeferred<Unit>()
    private val source = object : RemoteItemDownloadDataSource by files {
        override suspend fun deleteStoredDocument(item: ReadableItem): Boolean {
            release.await()
            return files.deleteStoredDocument(item)
        }
    }

    private fun TestScope.queue(dataSource: RemoteItemDownloadDataSource = source): RemoteDownloadQueueController {
        val store = TestDownloadQueueStore()
        val scheduler = ImmediateDownloadWorkScheduler(this).apply {
            runner = RemoteDownloadWorkerRunner(store, listOf(dataSource), emptyList())
        }
        return RemoteDownloadQueueController(store, scheduler, listOf(dataSource), ioDispatcher = StandardTestDispatcher(testScheduler))
    }

    @Test
    fun downloadAndFinishedEntryWaitForRemovalWhileOtherBooksProceed() = runTest {
        val queue = queue()
        stored.clear()
        val id = checkNotNull(queue.enqueue(book, emptyList()).entryId)
        runCurrent()
        assertTrue(book.id in stored)
        val removing = async { queue.removals.remove(listOf(book)) }
        val open = async { queue.resolveOpenItem(id) }
        val download = async { queue.enqueue(book, emptyList()) }
        runCurrent()
        assertFalse(open.isCompleted)
        assertFalse(download.isCompleted)
        assertEquals(DownloadQueueOutcome.Queued, queue.enqueue(other, emptyList()).outcome)

        release.complete(Unit)
        assertEquals(listOf(book), removing.await())
        assertNull(open.await())
        assertEquals(DownloadQueueOutcome.Queued, download.await().outcome)
        runCurrent()
        assertEquals(setOf(book.id, other.id), stored)
    }

    @Test
    fun batchWaitsEvenWhenTheBookIsLastInTheRemoval() = runTest {
        val queue = queue()
        stored += other.id
        val removing = async { queue.removals.remove(listOf(other, book)) }
        val next = book.copy(id = "next", remoteId = "next")
        val batch = async { queue.enqueueBatch(listOf(book, next), emptyList()) }
        runCurrent()
        assertFalse(batch.isCompleted)
        release.complete(Unit)
        removing.await()
        assertEquals(listOf(book.id, next.id), batch.await().queuedItemIds)
    }

    @Test
    fun seriesWaitsForItsRemovingIssue() = runTest {
        val queue = queue()
        val key = checkNotNull(book.seriesGroupKey())
        val series = book.copy(id = seriesContainerId(book.sourceType, key), remoteId = key)
        val removing = async { queue.removals.remove(listOf(book)) }
        val download = async { queue.enqueue(series, listOf(book, other)) }
        runCurrent()
        assertFalse(download.isCompleted)
        release.complete(Unit)
        removing.await()
        assertEquals(listOf(book.id, other.id), download.await().queuedItemIds)
    }

    @Test
    fun replacementWaitsForRemovalBeforeReserving() = runTest {
        val queue = queue()
        val removing = async { queue.removals.remove(listOf(book)) }
        val replacement = async {
            queue.enqueueReplacement(book, { true }) {
                assertNull(files.storedDocumentUri(book))
                true
            }
        }
        runCurrent()
        assertFalse(replacement.isCompleted)
        release.complete(Unit)
        removing.await()
        assertEquals(DownloadQueueOutcome.Queued, replacement.await()?.outcome)
    }

    @Test
    fun undoRestoresOtherIssuesWhileOneIsAlreadyDownloading() = runTest {
        val next = book.copy(id = "next", remoteId = "next")
        stored += listOf(other.id, next.id)
        val queue = queue(object : RemoteItemDownloadDataSource by files {
            override suspend fun downloadToLocalStorage(item: ReadableItem): android.net.Uri? {
                if (item.id == book.id) release.await()
                return files.downloadToLocalStorage(item)
            }
        })
        val removed = queue.removals.remove(listOf(book, other, next))
        val active = checkNotNull(queue.enqueue(book, emptyList()).entryId)
        val undo = async { queue.restoreRemovedDownloads(removed, { true }) { false } }
        runCurrent()

        assertTrue(undo.isCompleted)
        assertNull(undo.await())
        assertEquals(setOf(other.id, next.id), stored)
        release.complete(Unit)
        runCurrent()
        assertEquals(book.id, queue.resolveOpenItem(active)?.id)
        assertEquals(removed.size, files.downloadToLocalStorageCalls)
    }

    @Test
    fun undoReportsServerLossDiscoveredByTheWorker() = runTest {
        val missing = FakeRemoteDownloadDataSource(book.sourceType, downloadFailure = java.io.IOException("offline"))
        val message = queue(missing).restoreRemovedDownloads(listOf(book), { true }) { sourceType ->
            sourceType == book.sourceType
        }
        assertEquals("Can't reach Kavita", message)
        assertNull(missing.storedDocumentUri(book))
        assertEquals(1, missing.downloadToLocalStorageCalls)
    }

    @Test
    fun libraryOpenChecksTheMissingFileOnlyAfterRemoval() {
        val policy = RemoteSourceConnectivityPolicy().apply { markUnavailable(book.sourceType) }
        val viewModel = createViewModel(
            sampleItems = listOf(book),
            remoteDownloadDataSources = listOf(source),
            remoteSourceConnectivityPolicy = policy,
        )
        try {
            policy.markUnavailable(book.sourceType)
            viewModel.onDeleteRemoteLocalFile(book)
            viewModel.onItemSelected(book)
            shadowOf(Looper.getMainLooper()).idle()
            assertNull(viewModel.uiState.selectedItemId)
            assertNull(viewModel.uiState.readerOpenIssue)
            release.complete(Unit)
            shadowOf(Looper.getMainLooper()).idle()
            assertNull(files.storedDocumentUri(book))
            assertEquals(ReaderOpenFailure.ServerUnreachable(book.sourceType), viewModel.uiState.readerOpenIssue?.failure)
        } finally {
            clearViewModel(viewModel)
        }
    }
}
