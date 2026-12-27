package com.example.unifiedreader

import android.content.Context
import android.content.ContextWrapper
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
import com.example.unifiedreader.feature.navigation.SourceNavigationPreferences
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class RemoteCoverLookupTest {
    private val grid = LibraryCoverImageVariant.Grid
    private val book = ReadableItem(
        id = "kavita:item:probe", sourceType = SourceType.KAVITA, libraryId = "library",
        remoteId = "probe", title = "Book", format = FormatType.CBZ,
    )
    private val directory = thumbnailDirectoryName(KAVITA_COVER_DIRECTORY_NAME, grid.toCoverAssetVariant())
    private val name = thumbnailFileName(book.remoteCacheFileName("cover"), grid.toCoverAssetVariant())

    @Test
    fun `cold lookup does no file work on Main and the offline request finds the thumbnail before warmup`() = runTest {
        val cache = Cache(this)
        val file = cache.store.thumbnailCoverFile(directory, name).apply { writeText("saved") }
        val controller = cache.controller()
        // Hold the first scan, without blocking the existing request's targeted disk lookup.
        cache.store.withStorageLock(KAVITA_COVER_DIRECTORY_NAME) {
            onMain {
                cache.context.probes = 0
                val result = controller.coverImageUrlFor(book, grid)
                controller.ensureCoverCached(book, grid, this) { error(it) }
                assertEquals(0, cache.context.probes)
                assertNull(result)
            }
            advanceUntilIdle()
            assertTrue(cache.context.probes > 0)
            assertEquals(Uri.fromFile(file).toString(), controller.coverImageUrlFor(book, grid))
            // A second registry (like the complete item after a list snapshot) shares the index.
            val next = cache.controller()
            onMain {
                cache.context.probes = 0
                assertEquals(Uri.fromFile(file).toString(), next.coverImageUrlFor(book, grid))
                assertEquals(0, cache.context.probes)
            }
        }
    }

    @Test
    fun `warm lookup reads thumbnail and original from memory without a stat on Main`() = runTest {
        val cache = Cache(this)
        val controller = cache.controller()
        controller.prepareSource(book.sourceType)
        advanceUntilIdle()
        val thumbnail = ProbedFile(cache.store.thumbnailCoverFile(directory, name))
        val base = book.remoteCacheFileName("cover")
        val original = ProbedFile(cache.store.persistentCoverFile(KAVITA_COVER_DIRECTORY_NAME, base))
        cache.store.recordThumbnailFile(directory, name, thumbnail)
        cache.store.recordPersistentCoverFile(KAVITA_COVER_DIRECTORY_NAME, base, original)
        assertTrue(thumbnail.probes > 0 && original.probes > 0)
        onMain {
            thumbnail.probes = 0
            original.probes = 0
            cache.context.probes = 0
            assertEquals(Uri.fromFile(thumbnail).toString(), controller.coverImageUrlFor(book, grid))
            controller.ensureCoverCached(book, grid, this) { error(it) }
            val shelf = LibraryCoverImageVariant.ShelfRow
            assertEquals(Uri.fromFile(original).toString(), controller.coverImageUrlFor(book, shelf))
            controller.ensureCoverCached(book, shelf, this) { error(it) }
            assertEquals(0, cache.context.probes + thumbnail.probes + original.probes)
        }
    }

    @Test
    fun `startup scans the selected source once before the first grid lookup`() = runTest {
        val cache = Cache(this)
        val file = cache.store.thumbnailCoverFile(directory, name).apply { writeText("saved") }
        cache.context.probes = 0
        onMain {
            val viewModel = createViewModel(
                sourceNavigationPreferencesStore = FakeSourceNavigationPreferencesStore(
                    SourceNavigationPreferences(sourceOrder = listOf(book.sourceType)),
                ),
                kavitaCoverRepository = cache.repository,
            )
            try {
                val ready = requireNotNull(viewModel.initialCoverWarmup)
                assertFalse(ready.isCompleted)
                assertEquals(0, cache.context.probes)
                advanceUntilIdle()
                assertTrue(ready.isCompleted)
                val probes = cache.context.probes
                assertTrue(probes > 0)
                assertEquals(Uri.fromFile(file).toString(), viewModel.coverImageUrlFor(book, grid))
                viewModel.prepareCoverSource(book.sourceType)
                advanceUntilIdle()
                assertEquals(probes, cache.context.probes)
            } finally {
                clearViewModel(viewModel)
            }
        }
    }

    private suspend fun TestScope.onMain(block: () -> Unit) {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        try {
            withContext(Dispatchers.Main) { block() }
        } finally {
            Dispatchers.resetMain()
        }
    }

    private class Cache(private val scope: TestScope) {
        val context = ProbedContext(ApplicationProvider.getApplicationContext())
        private val dispatchers = AppDispatchers(io = StandardTestDispatcher(scope.testScheduler))
        val store = PersistentRemoteCoverStore(context, dispatchers)
        val repository = KavitaCoverRepository(
            { error("unexpected API") }, FakeKavitaCredentialStore(),
            RemoteCoverCacheResolver(store, LibraryCoverThumbnailGenerator(dispatchers)),
        )

        fun controller() = RemoteCoverController(
            coverDataSources = mapOf(repository.sourceType to repository),
            coverAccess = emptyMap(),
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy().apply { markUnavailable(repository.sourceType) },
            visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
            appDispatchers = dispatchers,
            applicationScope = scope,
        )
    }

    private class ProbedContext(base: Context) : ContextWrapper(base) {
        var probes = 0
        override fun getApplicationContext(): Context = this
        override fun getFilesDir(): File = super.getFilesDir().also { probes++ }
        override fun getCacheDir(): File = super.getCacheDir().also { probes++ }
    }

    private class ProbedFile(file: File) : File(file.path) {
        var probes = 0
        override fun isFile(): Boolean = true.also { probes++ }
        override fun length(): Long = 1L.also { probes++ }
        override fun exists(): Boolean = true.also { probes++ }
        override fun listFiles(): Array<File> = emptyArray<File>().also { probes++ }
    }
}
