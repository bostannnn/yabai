package com.example.unifiedreader

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.covers.KAVITA_COVER_DIRECTORY_NAME
import com.example.unifiedreader.feature.library.covers.LibraryCoverThumbnailGenerator
import com.example.unifiedreader.feature.library.covers.PersistentRemoteCoverStore
import com.example.unifiedreader.feature.library.covers.RemoteCoverCacheResolver
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.feature.library.covers.thumbnailDirectoryName
import com.example.unifiedreader.feature.library.covers.thumbnailFileName
import java.io.File
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class CoverReferenceTest {
    private val grid = LibraryCoverImageVariant.Grid
    private val reference = ReadableItem(
        "kavita:item:32", SourceType.KAVITA, "library", remoteId = "32",
        title = "Book", format = FormatType.CBZ, coverUrl = "art/32",
    )
    private val edition = reference.copy(remoteFileType = "series-9")

    @Test
    fun journalAndUploadReferencesPreferTheCatalogThumbnailEvenWhenTheOldKeyIsIndexed() = runTest {
        checkBothIndexes(edition, canonicalCached = true)
    }

    @Test
    fun matchingArtworkUnderTheOldKeyNeedsNoDownloadEvenBeforeIndexing() = runTest {
        checkBothIndexes(edition, canonicalCached = false)
    }

    @Test
    fun aSavedOriginalUnderTheOldKeyCanSupplyAMissingSizeWithoutADownload() = runTest {
        checkBothIndexes(edition, canonicalCached = false, originalOnly = true)
    }

    @Test
    fun changedArtworkNeverUsesTheOldThumbnail() = runTest {
        checkBothIndexes(edition.copy(coverUrl = "art/32/revised"), canonicalCached = false)
    }

    private suspend fun TestScope.checkBothIndexes(
        row: ReadableItem,
        canonicalCached: Boolean,
        originalOnly: Boolean = false,
    ) {
        for (warm in listOf(false, true)) {
            val dispatchers = AppDispatchers(io = StandardTestDispatcher(testScheduler))
            val store = PersistentRemoteCoverStore(ApplicationProvider.getApplicationContext<Context>(), dispatchers)
            val repository = KavitaCoverRepository(
                { error("unexpected API") }, FakeKavitaCredentialStore(),
                RemoteCoverCacheResolver(store, LibraryCoverThumbnailGenerator(dispatchers)),
            )
            // Separate paths keep the thumbnail produced by a cold request out of the warm fixture.
            val id = if (warm) "33" else "32"
            val history = reference.copy(id = "kavita:item:$id", remoteId = id)
            val catalog = row.copy(id = history.id, remoteId = id)
            val old = store.thumbnail(history)
            val original = store.persistentCoverFile(KAVITA_COVER_DIRECTORY_NAME, history.remoteCacheFileName("cover"))
            if (originalOnly) assertFalse(old.exists())
            saveImage(if (originalOnly) original else old)
            val canonical = if (canonicalCached) store.thumbnail(catalog).also(::saveImage) else null
            val lookup = Lookup(catalog)
            val controller = RemoteCoverController(
                coverDataSources = mapOf(row.sourceType to repository), coverAccess = emptyMap(),
                visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(), appDispatchers = dispatchers,
                applicationScope = this, readableItemLookup = lookup,
                remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy().apply {
                    if (row.coverUrl == reference.coverUrl) markReachable(row.sourceType) else markUnavailable(row.sourceType)
                },
            )
            if (warm) repository.warmCacheIndexes()
            assertEquals(warm, repository.indexedCover(history, grid) != null)
            // Block the scan during a cold request so only a targeted disk read can succeed.
            store.withStorageLock(KAVITA_COVER_DIRECTORY_NAME) {
                assertNull(controller.coverImageUrlFor(history, grid))
                // The atomic thumbnail write uses Dispatchers.IO. Await the request, not the blocked index scan.
                coroutineScope { controller.ensureCoverCached(history, grid, this) { error(it) } }
                assertEquals(1, lookup.calls)
                if (originalOnly) assertTrue(old.isFile && old.length() > 0L)
                val expected = if (catalog.coverUrl != history.coverUrl) null else canonical ?: old
                assertEquals(expected?.let { Uri.fromFile(it).toString() }, controller.coverImageUrlFor(history, grid))
            }
            advanceUntilIdle()
        }
    }

    private fun PersistentRemoteCoverStore.thumbnail(item: ReadableItem): File {
        val variant = grid.toCoverAssetVariant()
        return thumbnailCoverFile(
            thumbnailDirectoryName(KAVITA_COVER_DIRECTORY_NAME, variant),
            thumbnailFileName(item.remoteCacheFileName("cover"), variant),
        )
    }

    private fun saveImage(file: File) {
        val bitmap = Bitmap.createBitmap(2, 2, Bitmap.Config.ARGB_8888)
        file.outputStream().use { assertTrue(bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)) }
        bitmap.recycle()
    }

    private class Lookup(private val row: ReadableItem) : ReadableItemLookup {
        var calls = 0
        override suspend fun getItemById(itemId: String) = row.also { calls++ }
        override suspend fun getItemsByIds(itemIds: List<String>) = error("unexpected batch")
        override suspend fun getSeriesMemberItems(item: ReadableItem) = error("unexpected series")
        override suspend fun getMemberItemsForRoots(source: SourceType, rootIds: List<String>) = error("unexpected roots")
    }
}
