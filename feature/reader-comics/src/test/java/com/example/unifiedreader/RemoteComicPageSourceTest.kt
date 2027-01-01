package com.example.unifiedreader

import android.graphics.Bitmap
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewOptions
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewResult
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.comics.comicItem
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executor
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class RemoteComicPageSourceTest {
    @get:Rule val folder = TemporaryFolder()

    private var afterStoreIo: () -> Unit = {}
    private val store by lazy {
        // Invalidate after the real disk operation, before the loader gets control back.
        val io = Executor { task ->
            task.run()
            afterStoreIo()
        }
        PersistentComicPagePreviewStore(folder.root, io.asCoroutineDispatcher())
    }

    private val item = comicItem().copy(pageCount = 8)

    @Test
    fun `preview waiting behind a visible load cannot publish after the source is cleared`() = runTest {
        val coordinator = ReaderWorkCoordinator()
        val source = DedicatedSource(this, store, coordinator)
        val page = source.getPages(item).first()
        source.previewGate.complete(Unit)
        val preview = coordinator.runVisiblePageLoad(item.id) {
            val pending = async { source.loadPagePreview(item, page) }
            runCurrent()
            assertTrue(source.previews.isEmpty())
            source.clear()
            pending
        }
        assertEquals(ComicPagePreviewResult.Unavailable, preview.await())
        assertTrue(source.previews.isEmpty())
        assertTrue(folder.root.listFiles().orEmpty().isEmpty())
        assertEquals(0L, source.version(item))
        assertTrue(source.loadPagePreview(item, page) is ComicPagePreviewResult.Success)
        assertEquals(listOf(0), source.previews)
        assertEquals(1L, source.version(item))
    }

    @Test
    fun `a persistent hit cleared during a foreground read cannot repopulate remote memory`() = runTest {
        checkClearedPersistentHit(warming = false)
    }

    @Test
    fun `a persistent hit cleared during warming cannot repopulate remote memory`() = runTest {
        checkClearedPersistentHit(warming = true)
    }

    private suspend fun TestScope.checkClearedPersistentHit(warming: Boolean) {
        val source = DedicatedSource(this, store)
        val page = source.getPages(item).first()
        source.previewGate.complete(Unit)
        assertTrue(source.loadPagePreview(item, page) is ComicPagePreviewResult.Success)
        source.clear()
        var readCompleted = false
        afterStoreIo = {
            readCompleted = true
            source.clear()
        }
        if (warming) {
            source.prefetchPagePreviews(item, listOf(page))
            advanceUntilIdle()
        } else {
            assertEquals(ComicPagePreviewResult.Unavailable, source.loadPagePreview(item, page))
        }
        afterStoreIo = {}
        assertTrue(readCompleted)
        assertEquals(listOf(0), source.previews)
        store.clear()
        assertTrue(source.loadPagePreview(item, page) is ComicPagePreviewResult.Success)
        assertEquals(listOf(0, 0), source.previews)
        assertEquals(2L, source.version(item))
    }

    @Test
    fun `clear at remote store write completion prevents a version increment`() = runTest {
        val source = DedicatedSource(this, store)
        afterStoreIo = {
            if (folder.root.listFiles().orEmpty().isNotEmpty()) source.clear()
        }
        source.previewGate.complete(Unit)
        val preview = source.loadPagePreview(item, source.getPages(item).first())
        assertTrue(folder.root.listFiles().orEmpty().isNotEmpty())
        assertEquals(ComicPagePreviewResult.Unavailable, preview)
        assertEquals(0L, source.version(item))
    }

    @Test
    fun `same remote key keeps its window until priority changes then cancels the download`() = runTest {
        val source = DedicatedSource(this)
        val pages = source.getPages(item)
        val replacement = listOf(pages[7], pages[3], pages[5])
        source.prefetchPagePreviews(item, pages, priorityPageIndex = 1)
        runCurrent()
        source.prefetchPagePreviews(item, replacement, priorityPageIndex = 1)
        runCurrent()
        assertEquals(listOf(1), source.previews)
        assertTrue(source.cancelled.isEmpty())

        source.prefetchPagePreviews(item, replacement, priorityPageIndex = 5)
        runCurrent()
        assertEquals(listOf(1), source.cancelled)
        assertEquals(listOf(1, 5), source.previews)
        source.prefetchPagePreviews(item, pages, priorityPageIndex = 5)
        source.previewGate.complete(Unit)
        advanceUntilIdle()
        source.prefetchPagePreviews(item, replacement)
        advanceUntilIdle()

        assertEquals(listOf(1, 5, 3, 7), source.previews)
        assertEquals(3L, source.version(item))
        assertTrue(source.fullPages.isEmpty())
    }

    @Test
    fun `visible page cancels previews across items and holds new work until it finishes`() = runTest {
        val source = DedicatedSource(this)
        val pages = source.getPages(item)
        source.prefetchPagePreviews(item, pages)
        runCurrent()
        val visible = async { source.loadPageImage(item.copy(id = "other"), pages[1]) }
        runCurrent()
        assertEquals(listOf(0), source.cancelled)
        assertEquals(listOf(1), source.fullPages)
        source.prefetchPagePreviews(item, listOf(pages[3], pages[2]))
        source.previewGate.complete(Unit)
        runCurrent()
        assertEquals(listOf(0), source.previews)
        source.visibleGate.complete(Unit)
        visible.await()
        advanceUntilIdle()
        assertEquals(listOf(0, 3, 2), source.previews)
        assertEquals(2L, source.version(item))
    }

    @Test
    fun `trim cancels pending previews and stale bytes do not advance the version`() = runTest {
        val source = DedicatedSource(this)
        val pages = source.getPages(item).take(2)
        source.prefetchPagePreviews(item, pages)
        runCurrent()
        source.trimMemoryCaches(ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(null))
        source.previewGate.complete(Unit)
        advanceUntilIdle()
        assertEquals(listOf(0), source.previews)
        assertEquals(listOf(0), source.cancelled)
        assertEquals(0L, source.version(item))

        source.prefetchPagePreviews(item, pages)
        advanceUntilIdle()
        assertEquals(listOf(0, 0, 1), source.previews)
        assertEquals(2L, source.version(item))
    }

    @Test
    fun `trim leaves visible request alive but its old generation cannot warm the byte cache`() = runTest {
        val source = DedicatedSource(this)
        val page = source.getPages(item).first()
        val visible = async { source.loadPageImage(item, page) }
        runCurrent()
        assertEquals(listOf(0), source.fullPages)
        source.trimMemoryCaches(ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(null))
        source.visibleGate.complete(Unit)
        visible.await()
        source.loadPageImage(item, page)
        source.loadPageImage(item, page)
        assertEquals(listOf(0, 0), source.fullPages)
    }

    // Kavita and BookOrbit use page images, so neither exercises the dedicated preview scheduler.
    private class DedicatedSource(
        scope: TestScope,
        store: PersistentComicPagePreviewStore? = null,
        coordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(),
    ) : RemoteComicPageSource<StoredSourceSession>(
        sourceType = SourceType.KAVITA,
        supportedFormats = setOf(FormatType.CBZ),
        missingSessionMessage = "Missing session",
        ioDispatcher = StandardTestDispatcher(scope.testScheduler),
        scope = scope,
        previewStore = store,
        readerWorkCoordinator = coordinator,
    ) {
        override val pagePreviewStrategy = RemoteComicPagePreviewStrategy.DedicatedPreview
        val previewGate = CompletableDeferred<Unit>()
        val visibleGate = CompletableDeferred<Unit>()
        val previews = mutableListOf<Int>()
        val cancelled = mutableListOf<Int>()
        val fullPages = mutableListOf<Int>()
        private val previewBytes by lazy {
            val output = ByteArrayOutputStream()
            Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888).compress(Bitmap.CompressFormat.PNG, 100, output)
            output.toByteArray()
        }

        suspend fun version(item: ReadableItem) =
            observePagePreviewVersion(item, getPages(item), ComicPagePreviewOptions()).first()

        override fun activeSessionFor(item: ReadableItem): StoredSourceSession = Session

        override suspend fun downloadPagePreviewBytes(
            session: StoredSourceSession,
            item: ReadableItem,
            page: ComicPageSpec,
        ): ByteArray {
            previews += page.pageIndex
            try {
                previewGate.await()
            } catch (error: CancellationException) {
                cancelled += page.pageIndex
                throw error
            }
            return previewBytes
        }

        override suspend fun downloadPageBytes(
            session: StoredSourceSession,
            item: ReadableItem,
            page: ComicPageSpec,
        ): ByteArray {
            fullPages += page.pageIndex
            visibleGate.await()
            // Exercise the raw byte cache independently of a successful bitmap decode.
            return byteArrayOf(1)
        }
    }

    private object Session : StoredSourceSession {
        override val sourceType = SourceType.KAVITA
        override val displayName = "Test"
        override val username = "reader"
        override val baseUrl = "https://example.test"
        override val backupBaseUrl: String? = null
        override val activeBaseUrl: String? = null
    }
}
