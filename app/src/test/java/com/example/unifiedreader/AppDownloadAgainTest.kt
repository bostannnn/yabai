package com.example.unifiedreader

import android.os.Looper
import androidx.lifecycle.viewModelScope
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class AppDownloadAgainTest {
    private val book = sampleItem(format = FormatType.EPUB)
    private val failures = mutableSetOf<String>()
    private val files = FakeRemoteDownloadDataSource(book.sourceType, mutableSetOf(book.id), failingItemIds = failures)
    private lateinit var viewModel: AppViewModel

    @After
    fun clear() {
        if (::viewModel.isInitialized) clearViewModel(viewModel)
    }

    @Test
    fun undeletableFileAndRemovalExceptionBothEndTheWaitWithoutEnqueue() {
        var throws = false
        open(object : RemoteItemDownloadDataSource by files {
            override suspend fun deleteStoredDocument(item: ReadableItem): Boolean {
                if (throws) error("Disk error")
                return false
            }
        })
        assertFalse(replace().result())
        throws = true
        assertFalse(replace().result())
        assertTrue(viewModel.downloadsSnapshot.entries.isEmpty())
        assertTrue(book.id in viewModel.uiState.downloadedRemoteItemIds)
    }

    @Test
    fun failedTransferCanBeRetriedWhenTheOldFileIsAlreadyGone() {
        open(files)
        failures.add(book.id)
        assertFalse(replace().result())
        assertFalse(book.id in viewModel.uiState.downloadedRemoteItemIds)
        failures.clear()
        assertTrue(replace().result())
        assertEquals(2, files.downloadToLocalStorageCalls)
    }

    @Test
    fun leavingDuringRemovalStillEnqueuesAndCompletesTheReplacement() {
        val removing = CompletableDeferred<Unit>()
        val resume = CompletableDeferred<Unit>()
        open(object : RemoteItemDownloadDataSource by files {
            override suspend fun deleteStoredDocument(item: ReadableItem): Boolean {
                removing.complete(Unit)
                resume.await()
                return files.deleteStoredDocument(item)
            }
        })
        val observer = replace()
        waitUntil { removing.isCompleted }
        observer.cancel()
        assertFalse(replace().result())
        resume.complete(Unit)
        waitUntil { viewModel.downloadsSnapshot.entries.singleOrNull()?.status == DownloadEntryStatus.Completed }
        assertTrue(observer.isCancelled)
        assertEquals(1, files.downloadToLocalStorageCalls)
    }

    @Test
    fun cancelingViewModelDuringDeletionRefreshKeepsTheReplacementWorker() {
        val refreshing = CompletableDeferred<Unit>()
        open(object : RemoteItemDownloadDataSource by files {
            override suspend fun storedDocumentItemIds(items: List<ReadableItem>): Set<String> {
                if (files.storedDocumentUri(book) == null) {
                    refreshing.complete(Unit)
                    awaitCancellation()
                }
                return files.storedDocumentItemIds(items)
            }
        })
        val observer = replace()
        waitUntil { refreshing.isCompleted }
        assertEquals(0, files.downloadToLocalStorageCalls)
        viewModel.viewModelScope.cancel()
        waitUntil { observer.isCancelled && files.storedDocumentUri(book) != null }
        assertEquals(1, files.downloadToLocalStorageCalls)
    }

    @Test
    fun rejectedOverlapDoesNotAttachToOrCancelAnExistingJob() {
        val blocking = BlockingRemoteDownloadDataSource(book.sourceType)
        open(object : RemoteItemDownloadDataSource by files {
            override suspend fun downloadToLocalStorage(item: ReadableItem): android.net.Uri? {
                files.downloadToLocalStorage(item)
                return blocking.downloadToLocalStorage(item)
            }
        })
        val observer = replace()
        waitUntil { blocking.hasStartedFirstDownload }
        assertFalse(replace().result())
        assertNotNull(files.storedDocumentUri(book))
        assertFalse(observer.isCompleted)
        val entry = viewModel.downloadsSnapshot.entries.single()
        assertEquals(DownloadEntryStatus.Running, entry.status)
        viewModel.cancelDownload(entry.id)
        assertFalse(observer.result())
    }

    private fun open(source: RemoteItemDownloadDataSource) {
        viewModel = createViewModel(sampleItems = listOf(book), remoteDownloadDataSources = listOf(source))
        waitUntil { book.id in viewModel.uiState.downloadedRemoteItemIds }
    }

    private fun replace() = viewModel.viewModelScope.async { viewModel.onDownloadAgain(book) }

    private fun Deferred<Boolean>.result(): Boolean {
        waitUntil { isCompleted }
        return runBlocking { await() }
    }

    private fun waitUntil(done: () -> Boolean) {
        repeat(200) {
            shadowOf(Looper.getMainLooper()).idle()
            if (done()) return
            Thread.sleep(10L)
        }
        fail("Timed out waiting for download state")
    }
}
