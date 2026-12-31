package com.example.unifiedreader

import android.content.Context
import android.net.Uri
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.buildSeriesContainer
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.covers.LibraryCoverThumbnailGenerator
import com.example.unifiedreader.feature.library.covers.PersistentRemoteCoverStore
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.feature.library.covers.thumbnailDirectoryName
import com.example.unifiedreader.feature.library.covers.thumbnailFileName
import com.example.unifiedreader.feature.lists.asReadableItem
import com.example.unifiedreader.feature.lists.toUserListEntry
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class CoverSnapshotTest {
    private val grid = LibraryCoverImageVariant.Grid
    private val policy = RemoteSourceConnectivityPolicy()
    private val book = ReadableItem(
        id = "kavita:item:32", sourceType = SourceType.KAVITA, libraryId = "library",
        remoteId = "32", remoteFileType = "series-9", title = "Book", format = FormatType.CBZ,
        coverUrl = "https://example.test/cover/32",
    )

    @Test
    fun shelfAndPreviewCoalesceButAnotherEditionGetsItsOwnJacket() = runTest {
        policy.markReachable(book.sourceType)
        val data = RecordingSource()
        val controller = controller(data, book)
        val row = LibraryCoverImageVariant.ShelfRow
        controller.ensureCoverCached(book, row, this) { error(it) }
        controller.ensureCoverCached(book, LibraryCoverImageVariant.ShelfPreview, this) { error(it) }
        advanceUntilIdle()
        assertEquals(listOf(book), data.requests)
        assertNull(controller.coverImageUrlFor(book.copy(remoteFileType = "other"), row))
    }

    @Test
    fun syntheticSeriesRequestsItsOwnCoverWithoutACatalogLookup() = runTest {
        policy.markReachable(book.sourceType)
        val series = buildSeriesContainer(book.sourceType, "library::series-9", listOf(book, book.copy(id = "second")))
        val data = RecordingSource()
        var lookups = 0
        val controller = controller(data, null, onLookup = { lookups++ })
        assertNull(controller.coverImageUrlFor(series, grid))
        controller.ensureCoverCached(series, grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(0, lookups)
        assertEquals(listOf(series), data.requests)
    }

    @Test
    fun bookOrbitSeriesRequestsItsOwnCoverWithoutACatalogLookup() = runTest {
        val source = SourceType.BOOKORBIT
        policy.markReachable(source)
        val issue = book.copy(id = "bookorbit:item:32", sourceType = source, remoteFileType = null)
        val series = buildSeriesContainer(source, "9", listOf(issue, issue.copy(id = "bookorbit:item:33")))
        val data = RecordingSource(source)
        var lookups = 0
        val controller = controller(data, null, onLookup = { lookups++ })
        assertNull(controller.coverImageUrlFor(series, grid))
        controller.ensureCoverCached(series, grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(0, lookups)
        assertEquals(listOf(series), data.requests)
    }

    @Test
    fun historyWithRemoteIdButNoFileKeyUsesTheCatalogCover() = runTest {
        policy.markReachable(book.sourceType)
        val data = RecordingSource()
        val controller = controller(data, book)
        val history = book.copy(remoteFileType = null)
        controller.ensureCoverCached(history, grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(listOf(book), data.requests)
        assertEquals("file:///downloaded", controller.coverImageUrlFor(history, grid))
    }

    @Test
    fun `cold lists and library reuse the same disk thumbnail for both servers online and offline`() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val store = PersistentRemoteCoverStore(context)
        val resolver = RemoteCoverCacheResolver(store, LibraryCoverThumbnailGenerator(AppDispatchers()))
        val grimmory = book.copy(
            id = "grimmory:item:32", sourceType = SourceType.GRIMMORY, remoteFileType = null, remoteFileId = "59",
        )
        val repositories = listOf(
            KavitaCoverRepository({ error("unexpected API") }, FakeKavitaCredentialStore(), resolver) to book,
            GrimmoryCoverRepository({ error("unexpected API") }, FakeGrimmoryCredentialStore(), resolver) to grimmory,
        )
        for ((repository, item) in repositories) {
            val source = item.sourceType
            val base = if (source == SourceType.KAVITA) item.remoteCacheFileName("cover") else item.grimmoryCacheFileName("cover")
            val file = store.thumbnailCoverFile(
                thumbnailDirectoryName("${source.name.lowercase()}-covers", grid.toCoverAssetVariant()),
                thumbnailFileName(base, grid.toCoverAssetVariant()),
            ).apply { writeText("persisted") }
            val snapshot = item.toUserListEntry(0, 0).asReadableItem()
            assertNull(repository.cachedCover(snapshot, grid))
            for (online in listOf(false, true)) {
                if (online) policy.markReachable(source) else policy.markUnavailable(source)
                val controller = controller(repository, item)
                assertNull(controller.coverImageUrlFor(snapshot, grid))
                controller.ensureCoverCached(snapshot, grid, this) { error(it) }
                advanceUntilIdle()
                assertEquals(Uri.fromFile(file).toString(), controller.coverImageUrlFor(snapshot, grid))
                assertEquals(Uri.fromFile(file).toString(), controller.coverImageUrlFor(item, grid))
            }
        }
    }

    @Test
    fun `an online miss downloads once with the complete catalog record`() = runTest {
        policy.markReachable(book.sourceType)
        val data = RecordingSource()
        val controller = controller(data, book)
        val snapshot = book.toUserListEntry(0, 0).asReadableItem()
        repeat(3) { controller.ensureCoverCached(snapshot, grid, this) { error(it) } }
        advanceUntilIdle()
        assertEquals(listOf(book), data.requests)
        assertEquals("file:///downloaded", controller.coverImageUrlFor(snapshot, grid))
    }

    @Test
    fun `missing or mismatched rows stay local without blocking the complete item`() = runTest {
        policy.markReachable(book.sourceType)
        val snapshot = book.toUserListEntry(0, 0).asReadableItem()
        for (row in listOf(null, book.copy(sourceType = SourceType.GRIMMORY), book.copy(id = "other"))) {
            val data = RecordingSource()
            val controller = controller(data, row)
            assertNotEquals(controller.coverPrefetchKeyFor(book, grid), controller.coverPrefetchKeyFor(snapshot, grid))
            controller.ensureCoverCached(snapshot, grid, this) { error(it) }
            controller.ensureCoverCached(book, grid, this) { error(it) }
            advanceUntilIdle()
            assertEquals(listOf(book), data.requests)
            assertEquals("file:///downloaded", controller.coverImageUrlFor(book, grid))
            assertNull(controller.coverImageUrlFor(snapshot, grid))
        }
    }

    @Test
    fun `index warmup works before connectivity is known and resets once`() = runTest {
        val data = RecordingSource()
        val controller = controller(data, book)
        repeat(3) { controller.prepareSource(book.sourceType) }
        controller.ensureCoverCached(book.toUserListEntry(0, 0).asReadableItem(), grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(1, data.warmups)
        controller.resetSource(book.sourceType)
        controller.prepareSource(book.sourceType)
        advanceUntilIdle()
        assertEquals(2, data.warmups)
        assertEquals(emptyList<ReadableItem>(), data.requests)
    }

    @Test
    fun `a checking source retries visible misses once when reachable without clearing cached covers`() = runTest {
        val data = RecordingSource()
        val controller = controller(data, book)
        val snapshot = book.toUserListEntry(0, 0).asReadableItem()
        val before = controller.coverPrefetchKeyFor(book, grid)
        policy.markChecking(book.sourceType)
        controller.ensureCoverCached(book, grid, this) { error(it) }
        controller.ensureCoverCached(snapshot, grid, this) { error(it) }
        advanceUntilIdle()
        controller.onConnectivityChanged()
        assertEquals(0L, controller.coverResetGeneration.value)
        assertEquals(emptyList<ReadableItem>(), data.requests)

        policy.markReachable(book.sourceType)
        repeat(2) { controller.onConnectivityChanged() }
        assertEquals(1L, controller.coverResetGeneration.value)
        assertNotEquals(before, controller.coverPrefetchKeyFor(book, grid))
        controller.ensureCoverCached(snapshot, grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(listOf(book), data.requests)
        assertEquals("file:///downloaded", controller.coverImageUrlFor(snapshot, grid))
        assertEquals(1, data.warmups)
    }

    @Test
    fun `a missing cover asks a server nobody has talked to yet, once`() = runTest {
        val data = RecordingSource()
        var checks = 0
        val server = object : RemoteSourceHealthCheck {
            override val sourceType = book.sourceType
            override suspend fun check(): RemoteSourceHealthCheckResult {
                checks++
                return RemoteSourceHealthCheckResult.Online
            }
        }
        val controller = controller(data, book, RemoteSourceConnectivityStartupCoordinator(listOf(server), policy))
        repeat(3) { controller.ensureCoverCached(book, grid, this) { error(it) } }
        advanceUntilIdle()
        assertEquals(1, checks)
        controller.onConnectivityChanged()
        controller.ensureCoverCached(book, grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(listOf(book), data.requests)

        policy.markUnavailable(book.sourceType)
        controller.ensureCoverCached(book.copy(coverUrl = "another"), grid, this) { error(it) }
        policy.clear(book.sourceType)
        controller.ensureCoverCached(book.copy(coverUrl = "another"), grid, this) { error(it) }
        advanceUntilIdle()
        assertEquals(1, checks)
    }

    private fun TestScope.controller(
        data: RemoteCoverDataSource,
        row: ReadableItem?,
        connectivity: RemoteSourceConnectivityStartupCoordinator? = null,
        onLookup: () -> Unit = {},
    ) = RemoteCoverController(
        coverDataSources = mapOf(data.sourceType to data),
        coverAccess = emptyMap(),
        remoteSourceConnectivityPolicy = policy,
        visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
        appDispatchers = AppDispatchers(io = StandardTestDispatcher(testScheduler)),
        applicationScope = this,
        readableItemLookup = object : ReadableItemLookup {
            override suspend fun getItemById(itemId: String) = row.also { onLookup() }
            override suspend fun getItemsByIds(itemIds: List<String>) = error("unexpected batch")
            override suspend fun getSeriesMemberItems(item: ReadableItem) = error("unexpected series")
            override suspend fun getMemberItemsForRoots(source: SourceType, rootIds: List<String>) = error("unexpected roots")
        },
        connectivity = connectivity,
    )

    private class RecordingSource(override val sourceType: SourceType = SourceType.KAVITA) : KavitaCoverDataSource {
        val requests = mutableListOf<ReadableItem>()
        var warmups = 0

        override fun cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant): CachedRemoteCover? = null
        override suspend fun getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant): Uri {
            requests += item
            return Uri.parse("file:///downloaded")
        }
        override suspend fun warmCacheIndexes() { warmups++ }
        override suspend fun clearCachedCovers() = Unit
    }
}
