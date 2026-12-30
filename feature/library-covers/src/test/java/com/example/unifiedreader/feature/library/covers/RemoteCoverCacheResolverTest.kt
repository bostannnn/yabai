package com.example.unifiedreader.feature.library.covers

import android.app.Application
import android.graphics.Bitmap
import android.graphics.Color
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.common.AppDispatchers
import java.io.ByteArrayOutputStream
import java.io.File
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class RemoteCoverCacheResolverTest {
    private val context = ApplicationProvider.getApplicationContext<Application>()
    private val store = PersistentRemoteCoverStore(context)
    private val resolver = RemoteCoverCacheResolver(
        coverStore = store,
        thumbnailGenerator = LibraryCoverThumbnailGenerator(AppDispatchers()),
    )

    @After
    fun tearDown() {
        File(context.filesDir, STORAGE.storageDirectoryName).deleteRecursively()
        File(context.cacheDir, requireNotNull(STORAGE.legacyDirectoryName)).deleteRecursively()
        context.filesDir.listFiles()
            .orEmpty()
            .filter { file -> file.name.startsWith(thumbnailDirectoryPrefix(STORAGE.storageDirectoryName)) }
            .forEach(File::deleteRecursively)
    }

    @Test
    fun cacheCountIncludesBrowsingAndAllSizesAndClearsWithTheFiles() = runTest {
        val count = resolver.cachedFileCount(STORAGE)
        resolver.warmCacheIndexes(STORAGE)
        assertEquals(0, count.first())
        val bytes = validCoverBytes()
        resolver.resolveCoverFile(STORAGE, "book.cover", LibraryCoverVariant.Shelf) { it.writeBytes(bytes) }
        resolver.resolveCoverFile(STORAGE, "book.cover", LibraryCoverVariant.Grid) { error("duplicate download") }
        assertEquals(3, count.first())
        resolver.clearCachedCovers(STORAGE)
        assertEquals(0, count.first())
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun browsingAndPreloadShareFourOriginalTransfers() = runTest {
        val dispatchers = AppDispatchers(io = StandardTestDispatcher(testScheduler))
        val cache = RemoteCoverCacheResolver(
            PersistentRemoteCoverStore(context, dispatchers),
            LibraryCoverThumbnailGenerator(dispatchers),
        )
        val release = CompletableDeferred<Unit>()
        var started = 0
        val bytes = validCoverBytes()
        val requests = List(8) { index ->
            async {
                cache.resolveCoverFile(STORAGE, "$index.cover", LibraryCoverVariant.Grid) {
                    started++
                    release.await()
                    it.writeBytes(bytes)
                }
            }
        }
        runCurrent()
        assertEquals(4, started)
        release.complete(Unit)
        requests.awaitAll()
        assertEquals(8, started)
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun `different originals download together while a duplicate waits and a disk hit finishes`() = runTest {
        val dispatchers = AppDispatchers(io = StandardTestDispatcher(testScheduler))
        val testStore = PersistentRemoteCoverStore(context, dispatchers)
        val cache = RemoteCoverCacheResolver(
            testStore,
            LibraryCoverThumbnailGenerator(dispatchers),
        )
        val bytes = validCoverBytes()
        testStore.persistentCoverFile(STORAGE.storageDirectoryName, "cached.cover").writeBytes(bytes)
        val downloads = mutableListOf<String>()
        val release = CompletableDeferred<Unit>()
        fun request(name: String, variant: LibraryCoverVariant = LibraryCoverVariant.Grid) = async {
            cache.resolveCoverFile(STORAGE, name, variant) { file ->
                downloads += file.name
                release.await()
                file.writeBytes(bytes)
            }
        }

        val first = request("first.cover")
        val duplicate = request("first.cover", LibraryCoverVariant.Shelf)
        val second = request("second.cover")
        runCurrent()
        assertEquals(listOf("first.cover", "second.cover"), downloads.sorted())
        assertFalse(duplicate.isCompleted)
        val index = async { testStore.warmStorageDirectoryIndex(STORAGE.storageDirectoryName) }
        runCurrent()
        assertFalse(index.isCompleted)

        // The atomic thumbnail write can hop to real IO. Await it while both downloads are suspended.
        val cached = cache.resolveCoverFile(STORAGE, "cached.cover", LibraryCoverVariant.Grid) {
            error("original is cached")
        }
        assertTrue(cached.isFile)

        release.complete(Unit)
        assertTrue(listOf(first, duplicate, second).awaitAll().all { it.isFile })
        index.await()
        assertEquals(2, downloads.size)
    }

    @Test
    fun `concurrent shelf requests and index warmup share one persistent thumbnail`() = runTest {
        val base = "shelf-book.cover"
        val variant = LibraryCoverVariant.Shelf
        val directory = thumbnailDirectoryName(STORAGE.storageDirectoryName, variant)
        store.persistentCoverFile(STORAGE.storageDirectoryName, base).writeBytes(validCoverBytes())
        val requests = List(8) {
            async(Dispatchers.IO) {
                resolver.resolveCoverFile(STORAGE, base, variant) { error("original is cached") }
            }
        }
        store.warmStorageDirectoryIndex(directory)
        val results = requests.awaitAll().distinct()
        val thumbnail = store.thumbnailCoverFile(directory, thumbnailFileName(base, variant))
        assertEquals(listOf(thumbnail), results)
        assertEquals(thumbnail, resolver.cachedCover(STORAGE, base, variant)?.file)
        assertEquals(listOf(thumbnail), thumbnail.parentFile!!.listFiles()!!.toList())
        assertTrue(thumbnail.length() > 0L)
    }

    @Test
    fun `warmCacheIndexes drops the thumbnail folders of an earlier file key and keeps the current ones`() = runTest {
        val outdatedDirectory = File(context.filesDir, thumbnailDirectoryPrefix(STORAGE.storageDirectoryName) + "grid-v2")
            .apply {
                mkdirs()
                File(this, "old-cover-grid-v2.jpg").writeBytes(validCoverBytes())
            }
        val currentDirectory = File(
            context.filesDir,
            thumbnailDirectoryName(STORAGE.storageDirectoryName, LibraryCoverVariant.Grid),
        ).apply {
            mkdirs()
            File(this, "cover-${LibraryCoverVariant.Grid.fileKey}.jpg").writeBytes(validCoverBytes())
        }

        resolver.warmCacheIndexes(STORAGE)

        assertFalse(outdatedDirectory.exists())
        assertTrue(currentDirectory.isDirectory)
        assertEquals(1, currentDirectory.listFiles().orEmpty().size)
    }

    @Test
    fun `resolveCoverFile backfills thumbnail from cached original`() = runTest {
        val baseFileName = "resolver-test.cover"
        val originalFile = File(
            File(context.filesDir, STORAGE.storageDirectoryName),
            baseFileName,
        ).apply {
            parentFile?.mkdirs()
            writeBytes(validCoverBytes())
        }

        val cachedFallback = resolver.cachedCover(
            storage = STORAGE,
            baseFileName = baseFileName,
            variant = LibraryCoverVariant.Grid,
        )

        assertNotNull(cachedFallback)
        assertEquals(originalFile, cachedFallback?.file)
        assertTrue(requireNotNull(cachedFallback).isPersistent)
        assertFalse(cachedFallback.matchesRequestedVariant)

        val resolvedFile = resolver.resolveCoverFile(
            storage = STORAGE,
            baseFileName = baseFileName,
            variant = LibraryCoverVariant.Grid,
            downloadOriginal = { error("Existing original should not trigger a download.") },
        )
        val cachedThumbnail = resolver.cachedCover(
            storage = STORAGE,
            baseFileName = baseFileName,
            variant = LibraryCoverVariant.Grid,
        )

        assertTrue(resolvedFile.isFile)
        assertNotNull(cachedThumbnail)
        assertEquals(resolvedFile, cachedThumbnail?.file)
        assertTrue(requireNotNull(cachedThumbnail).matchesRequestedVariant)
    }

    @Test
    fun `resolveCoverFile backfills thumbnail from legacy base file name`() = runTest {
        val currentBaseFileName = "resolver-test-cover-hash.cover"
        val legacyBaseFileName = "resolver-test.cover"
        val legacyOriginalFile = File(
            File(context.filesDir, STORAGE.storageDirectoryName),
            legacyBaseFileName,
        ).apply {
            parentFile?.mkdirs()
            writeBytes(validCoverBytes())
        }

        val cachedFallback = resolver.cachedCover(
            storage = STORAGE,
            baseFileName = currentBaseFileName,
            variant = LibraryCoverVariant.Grid,
            legacyBaseFileNames = listOf(legacyBaseFileName),
        )

        assertNotNull(cachedFallback)
        assertEquals(legacyOriginalFile, cachedFallback?.file)
        assertFalse(requireNotNull(cachedFallback).matchesRequestedVariant)

        val resolvedFile = resolver.resolveCoverFile(
            storage = STORAGE,
            baseFileName = currentBaseFileName,
            variant = LibraryCoverVariant.Grid,
            legacyBaseFileNames = listOf(legacyBaseFileName),
            downloadOriginal = { error("Existing legacy original should not trigger a download.") },
        )

        assertTrue(resolvedFile.isFile)
        assertTrue(resolvedFile.name.contains(currentBaseFileName.substringBeforeLast('.')))
    }
}

private val STORAGE = RemoteCoverStorageDirectory(
    storageDirectoryName = "resolver-cover-store-test",
    legacyDirectoryName = "resolver-cover-store-test-legacy",
)

private fun validCoverBytes(): ByteArray {
    val bitmap = Bitmap.createBitmap(6, 9, Bitmap.Config.ARGB_8888).apply {
        eraseColor(Color.BLUE)
    }
    return ByteArrayOutputStream().use { output ->
        bitmap.compress(Bitmap.CompressFormat.JPEG, 90, output)
        bitmap.recycle()
        output.toByteArray()
    }
}
