package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicPagePrefetchWindow
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewOptions
import com.example.unifiedreader.feature.reader.comics.ComicPagePreviewResult
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import java.io.File
import java.util.concurrent.Executor
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class LocalComicPageLoaderTest {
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

    @Test
    fun `preview waiting behind a visible load cannot publish after its item is cleared`() = runTest {
        with(PreviewFixture(this, store)) {
            val preview = coordinator.runVisiblePageLoad(item.id) {
                val pending = async { loader.loadPagePreview(item, record, "0.png", options) }
                runCurrent()
                assertTrue(codec.requestedEntryNames.isEmpty())
                loader.clear(item.id)
                pending
            }
            assertEquals(ComicPagePreviewResult.Unavailable, preview.await())
            assertEquals(listOf("0.png"), codec.requestedEntryNames)
            assertTrue(folder.root.listFiles().orEmpty().isEmpty())
            assertEquals(0L, version.first())
            prefetch(listOf("0.png"))
            advanceUntilIdle()
            assertEquals(listOf("0.png", "0.png"), codec.requestedEntryNames)
            assertEquals(1L, version.first())
        }
    }

    @Test
    fun `a persistent hit cleared during the read cannot repopulate local memory`() = runTest {
        with(PreviewFixture(this, store)) {
            val entries = listOf("0.png")
            prefetch(entries)
            advanceUntilIdle()
            loader.clear(item.id)
            afterStoreIo = { loader.clear(item.id) }
            val preview = loader.loadPagePreview(item, record, entries.single(), options)
            afterStoreIo = {}
            assertEquals(ComicPagePreviewResult.Unavailable, preview)
            assertEquals(entries, codec.requestedEntryNames)
            store.clear()
            prefetch(entries)
            advanceUntilIdle()
            assertEquals(entries + entries, codec.requestedEntryNames)
            assertEquals(2L, version.first())
        }
    }

    @Test
    fun `clear at local store write completion prevents a version increment`() = runTest {
        with(PreviewFixture(this, store)) {
            afterStoreIo = {
                if (folder.root.listFiles().orEmpty().isNotEmpty()) loader.clear(item.id)
            }
            val preview = loader.loadPagePreview(item, record, "0.png", options)
            assertTrue(folder.root.listFiles().orEmpty().isNotEmpty())
            assertEquals(ComicPagePreviewResult.Unavailable, preview)
            assertEquals(0L, version.first())
        }
    }

    @Test
    fun `new local window stops queued pages but lets the started archive read finish`() = runTest {
        with(PreviewFixture(this)) {
            codec.beginBlockingReads()
            prefetch(listOf("0.png", "1.png"), priority = 0)
            runCurrent()
            assertEquals(listOf("0.png"), codec.requestedEntryNames)
            val window = listOf("4.png", "2.png", "3.png")
            prefetch(window, priority = 0)
            prefetch(window, priority = 1)
            runCurrent()
            assertEquals(listOf("0.png", "2.png"), codec.requestedEntryNames)
            codec.releaseBlockedReads()
            advanceUntilIdle()
            prefetch(window, priority = 1)
            advanceUntilIdle()
            assertEquals(listOf("0.png", "2.png", "4.png", "3.png"), codec.requestedEntryNames)
            assertEquals(4L, version.first())
        }
    }

    @Test
    fun `visible page cancels only its own item preview window`() = runTest {
        with(PreviewFixture(this)) {
            codec.beginBlockingReads()
            prefetch(listOf("0.png", "1.png"))
            loader.prefetchPagePreviews(item.copy(id = "other"), record, listOf("2.png"), options, null)
            runCurrent()
            val visible = async { loader.loadPageImage(item, record, "3.png", ComicPageLoadPriority.Visible) }
            runCurrent()
            assertEquals(listOf("0.png", "3.png"), codec.requestedEntryNames)
            codec.releaseBlockedReads()
            visible.await()
            advanceUntilIdle()
            assertEquals(listOf("0.png", "3.png", "2.png"), codec.requestedEntryNames)
            assertEquals(0L, version.first())
        }
    }

    @Test
    fun `trim cancels active and queued local previews and allows a fresh window`() = runTest {
        with(PreviewFixture(this)) {
            codec.beginBlockingReads()
            prefetch()
            runCurrent()
            loader.trimMemoryCaches(ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(null))
            codec.releaseBlockedReads()
            advanceUntilIdle()
            assertEquals(listOf("0.png"), codec.requestedEntryNames)
            assertEquals(0L, version.first())
            prefetch()
            advanceUntilIdle()
            assertEquals(listOf("0.png") + record.pageEntryNames, codec.requestedEntryNames)
            assertEquals(record.pageEntryNames.size.toLong(), version.first())
        }
    }

    private class PreviewFixture(scope: TestScope, store: PersistentComicPagePreviewStore? = null) {
        val item = sampleLocalComic(pageCount = 5)
        val record = sampleLocalRecord(pageCount = 5)
        val options = ComicPagePreviewOptions()
        val codec = RecordingComicArchiveCodec()
        val coordinator = ReaderWorkCoordinator()
        val loader = LocalComicPageLoader(
            context = ApplicationProvider.getApplicationContext(),
            comicArchiveCodecs = listOf(codec),
            scope = scope,
            previewStore = store,
            readerWorkCoordinator = coordinator,
            ioDispatcher = StandardTestDispatcher(scope.testScheduler),
        )
        val version = loader.observePagePreviewVersion(loader.pagePreviewCacheKeys(item, record, record.pageEntryNames, options))

        fun prefetch(entries: List<String> = record.pageEntryNames, priority: Int? = null) =
            loader.prefetchPagePreviews(item, record, entries, options, priority)
    }

    @Test
    fun `visible load interrupts in flight metadata archive read`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
        )
        val item = sampleLocalComic(pageCount = 12)
        val record = sampleLocalRecord(pageCount = 12)
        val entryName = "3.png"
        codec.beginBlockingReads()

        val metadataLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPageMetadata(item, record, entryName)
        }
        codec.awaitBlockedRead()
        val imageLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPageImage(item, record, entryName, ComicPageLoadPriority.Visible)
        }
        runCurrent()
        codec.releaseBlockedReads()

        metadataLoad.await()
        imageLoad.await()

        assertEquals(2, codec.requestedEntryNames.count { it == entryName })
    }

    @Test
    fun `visible load interrupts in flight prefetched archive read`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val dispatcher = StandardTestDispatcher(testScheduler)
        val scope = TestScope(dispatcher)
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = scope,
        )
        val item = sampleLocalComic(pageCount = 12)
        val record = sampleLocalRecord(pageCount = 12)
        val entryName = "3.png"
        codec.beginBlockingReads()

        loader.prefetchAround(
            item = item,
            record = record,
            settledPageIndex = 2,
            pageCount = 12,
            window = ComicPagePrefetchWindow(
                forwardCount = 1,
                backwardCount = 0,
            ),
        )
        scope.runCurrent()
        codec.awaitBlockedRead()

        val visibleLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPageImage(item, record, entryName, ComicPageLoadPriority.Visible)
        }
        runCurrent()
        codec.releaseBlockedReads()
        visibleLoad.await()
        scope.advanceUntilIdle()

        assertEquals(2, codec.requestedEntryNames.count { it == entryName })
    }

    @Test
    fun `visible load interrupts in flight preview archive read`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
        )
        val item = sampleLocalComic(pageCount = 12)
        val record = sampleLocalRecord(pageCount = 12)
        val entryName = "3.png"
        codec.beginBlockingReads()

        val previewLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPagePreview(
                item = item,
                record = record,
                entryName = entryName,
                options = ComicPagePreviewOptions(),
            )
        }
        codec.awaitBlockedRead()
        val imageLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPageImage(item, record, entryName, ComicPageLoadPriority.Visible)
        }
        runCurrent()
        codec.releaseBlockedReads()

        assertEquals(ComicPagePreviewResult.Unavailable, previewLoad.await())
        imageLoad.await()
        assertEquals(2, codec.requestedEntryNames.count { it == entryName })
    }

    @Test
    fun `cancelled visible caller cancels archive read and releases coordinator`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val dispatcher = StandardTestDispatcher(testScheduler)
        val scope = TestScope(dispatcher)
        val readerWorkCoordinator = ReaderWorkCoordinator(openingGraceMillis = 0L)
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = scope,
            readerWorkCoordinator = readerWorkCoordinator,
        )
        val item = sampleLocalComic(pageCount = 12)
        val record = sampleLocalRecord(pageCount = 12)
        val entryName = "3.png"
        codec.beginBlockingReads()

        val visibleLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPageImage(item, record, entryName, ComicPageLoadPriority.Visible)
        }
        codec.awaitBlockedRead()
        assertTrue(readerWorkCoordinator.hasVisiblePageLoads)

        visibleLoad.cancel()
        visibleLoad.join()

        assertFalse(readerWorkCoordinator.hasVisiblePageLoads)

        codec.releaseBlockedReads()
        scope.advanceUntilIdle()
        assertFalse(readerWorkCoordinator.hasVisiblePageLoads)
    }

    @Test
    fun `trim keeps retained decoded page and reloads distant pages and previews`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
        )
        val item = sampleLocalComic(pageCount = 5)
        val record = sampleLocalRecord(pageCount = 5)

        loader.loadPageImage(item, record, "0.png", ComicPageLoadPriority.Visible)
        loader.loadPageImage(item, record, "3.png", ComicPageLoadPriority.Visible)
        loader.loadPagePreview(
            item = item,
            record = record,
            entryName = "2.png",
            options = ComicPagePreviewOptions(),
        )

        loader.trimMemoryCaches(
            ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(
                ReaderPageCacheRetention(
                    item = item,
                    pageIds = setOf("0.png", "1.png"),
                ),
            ),
        )

        loader.loadPageImage(item, record, "0.png", ComicPageLoadPriority.Visible)
        loader.loadPageImage(item, record, "3.png", ComicPageLoadPriority.Visible)
        assertTrue(
            loader.loadPagePreview(
                item = item,
                record = record,
                entryName = "2.png",
                options = ComicPagePreviewOptions(),
            ) is ComicPagePreviewResult.Success,
        )

        assertEquals(1, codec.requestedEntryNames.count { it == "0.png" })
        assertEquals(2, codec.requestedEntryNames.count { it == "3.png" })
        assertEquals(2, codec.requestedEntryNames.count { it == "2.png" })
    }

    @Test
    fun `trim does not retain another item whose key contains active item id`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
        )
        val activeItem = sampleLocalComic(pageCount = 5).copy(id = "comic")
        val otherItem = sampleLocalComic(pageCount = 5).copy(id = "other-comic")
        val record = sampleLocalRecord(pageCount = 5)

        loader.loadPageImage(activeItem, record, "0.png", ComicPageLoadPriority.Visible)
        loader.loadPageImage(otherItem, record, "0.png", ComicPageLoadPriority.Visible)

        loader.trimMemoryCaches(
            ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(
                ReaderPageCacheRetention(
                    item = activeItem,
                    pageIds = setOf("0.png"),
                ),
            ),
        )

        loader.loadPageImage(activeItem, record, "0.png", ComicPageLoadPriority.Visible)
        loader.loadPageImage(otherItem, record, "0.png", ComicPageLoadPriority.Visible)

        assertEquals(3, codec.requestedEntryNames.count { it == "0.png" })
    }

    @Test
    fun `trim prevents in flight visible load from repopulating caches`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val codec = RecordingComicArchiveCodec()
        val loader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(codec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
        )
        val item = sampleLocalComic(pageCount = 5)
        val record = sampleLocalRecord(pageCount = 5)
        codec.beginBlockingReads()

        val visibleLoad = async(UnconfinedTestDispatcher(testScheduler)) {
            loader.loadPageImage(item, record, "0.png", ComicPageLoadPriority.Visible)
        }
        codec.awaitBlockedRead()

        loader.trimMemoryCaches(
            ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(
                ReaderPageCacheRetention(
                    item = item,
                    pageIds = setOf("0.png"),
                ),
            ),
        )
        codec.releaseBlockedReads()
        visibleLoad.await()

        loader.loadPageImage(item, record, "0.png", ComicPageLoadPriority.Visible)

        assertEquals(2, codec.requestedEntryNames.count { it == "0.png" })
    }

    @Test
    fun `preview load ignores invalid persistent preview bytes and regenerates from archive`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val previewDirectory = File(context.cacheDir, "local-preview-invalid-cache-test").apply {
            deleteRecursively()
        }
        val previewStore = PersistentComicPagePreviewStore(previewDirectory)
        val firstCodec = RecordingComicArchiveCodec()
        val firstLoader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(firstCodec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
            previewStore = previewStore,
        )
        val item = sampleLocalComic(pageCount = 12)
        val record = sampleLocalRecord(pageCount = 12)
        val entryName = "3.png"
        assertTrue(
            firstLoader.loadPagePreview(
                item = item,
                record = record,
                entryName = entryName,
                options = ComicPagePreviewOptions(),
            ) is ComicPagePreviewResult.Success,
        )
        val cachedPreviewFiles = previewDirectory.walkTopDown()
            .filter(File::isFile)
            .toList()
        assertTrue(cachedPreviewFiles.isNotEmpty())
        val invalidPreviewBytes = byteArrayOf(1, 2, 3)
        cachedPreviewFiles.forEach { file -> file.writeBytes(invalidPreviewBytes) }
        assertTrue(cachedPreviewFiles.all { file -> file.readBytes().contentEquals(invalidPreviewBytes) })
        val secondCodec = RecordingComicArchiveCodec()
        val secondLoader = LocalComicPageLoader(
            context = context,
            comicArchiveCodecs = listOf(secondCodec),
            scope = TestScope(StandardTestDispatcher(testScheduler)),
            previewStore = previewStore,
        )

        val preview = secondLoader.loadPagePreview(
            item = item,
            record = record,
            entryName = entryName,
            options = ComicPagePreviewOptions(),
        )

        assertTrue(preview is ComicPagePreviewResult.Success)
        assertEquals(1, secondCodec.requestedEntryNames.count { it == entryName })
    }
}

private fun sampleLocalComic(
    pageCount: Int,
): ReadableItem = ReadableItem(
    id = "comic-local-1",
    sourceType = SourceType.LOCAL,
    libraryId = "local-imports",
    isLocalImport = true,
    title = "Local Comic",
    format = FormatType.CBZ,
    pageCount = pageCount,
    description = "Imported local CBZ with $pageCount pages.",
    coverUrl = null,
)

private fun sampleLocalRecord(
    pageCount: Int,
): LocalDocumentRecord = LocalDocumentRecord(
    id = "comic-local-1",
    uri = "content://example/comic.cbz",
    displayName = "comic.cbz",
    title = "Local Comic",
    format = FormatType.CBZ,
    pageCount = pageCount,
    pageEntryNames = List(pageCount) { index -> "$index.png" },
)

private class RecordingComicArchiveCodec : ComicArchiveCodec {
    override val format: FormatType = FormatType.CBZ

    val requestedEntryNames = mutableListOf<String>()

    private var blockReads = false
    private var blockedReadStarted = CompletableDeferred<Unit>()
    private var releaseBlockedReads = CompletableDeferred<Unit>()

    override fun matchesFileName(fileName: String): Boolean = true

    override suspend fun listEntries(
        context: Context,
        uri: android.net.Uri,
    ): List<String> = emptyList()

    override suspend fun <T> readEntry(
        context: Context,
        uri: android.net.Uri,
        entryName: String,
        reader: ComicEntryReader<T>,
    ): T? {
        requestedEntryNames += entryName
        if (blockReads) {
            blockedReadStarted.complete(Unit)
            releaseBlockedReads.await()
        }
        return reader.bytes(LOCAL_TEST_PNG_BYTES)
    }

    fun beginBlockingReads() {
        blockReads = true
        blockedReadStarted = CompletableDeferred()
        releaseBlockedReads = CompletableDeferred()
    }

    suspend fun awaitBlockedRead() {
        blockedReadStarted.await()
    }

    fun releaseBlockedReads() {
        blockReads = false
        releaseBlockedReads.complete(Unit)
    }
}

private val LOCAL_TEST_PNG_BYTES = byteArrayOf(
    0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4.toByte(),
    0x89.toByte(), 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
    0x54, 0x78, 0x9C.toByte(), 0x63, 0xF8.toByte(), 0xCF.toByte(), 0xC0.toByte(),
    0xF0.toByte(), 0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF.toByte(), 0x89.toByte(),
    0x99.toByte(), 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE.toByte(), 0x42, 0x60, 0x82.toByte(),
)
