package com.example.unifiedreader

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesContainerId
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancel
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class ColdStartLibraryOrderStoreTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val source = SourceType.BOOKORBIT

    @Test
    fun `BookOrbit restores series then expands the grid when only readiness changes`() = runTest {
        fun book(id: String, series: Long?) = sampleItem(source.remoteItemId(id), id, FormatType.EPUB).copy(
            sourceType = source, libraryId = source.remoteLibraryId("books"), remoteId = id,
            remoteFileType = "EPUB", remoteSeries = series?.let { RemoteSeries(it, number = null, grouped = true) },
        )
        val books = listOf(book("1", 1L), book("2", 1L), book("3", 2L), book("4", null))
        val larger = seriesContainerId(source, "1")
        val smaller = seriesContainerId(source, "2")
        val saved = listOf(smaller, larger)
        val store = SharedPreferencesColdStartLibraryOrderStore(context).apply { save(source, saved) }
        val harness = AppCatalogTestHarness(this, emptyList(), initialHydrated = false, withRemoteCovers = false)
        var state = harness.recomputeCoordinator.initialize(
            AppUiState(selectedSource = source, librarySortsBySource = mapOf(source to LibrarySortMode.ISSUE_COUNT)),
        )
        assertFalse(LibraryPagingFeature.isPageable(state))
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        val seed = restoreBeforeCatalogObservation(store, books, update)
        harness.coordinator(emptyList()).observeCatalog(backgroundScope, { state }, update)
        harness.repository.emitItems(seed)
        runCurrent()
        assertEquals(books.dropLast(1).map(ReadableItem::id).toSet(), state.items.map(ReadableItem::id).toSet())
        assertEquals(saved, state.visibleItems.map(ReadableItem::id))

        harness.repository.emitItems(books)
        runCurrent()
        assertEquals(books, state.items)
        assertFalse(state.isSelectedSourceHydrated)
        assertEquals(saved, state.visibleItems.map(ReadableItem::id))
        val catalog = state.items
        harness.readiness.emit(true)
        runCurrent()
        assertSame(catalog, state.items)
        assertTrue(state.isSelectedSourceHydrated)
        assertEquals(listOf(larger, smaller, books.last().id), state.visibleItems.map(ReadableItem::id))
        assertEquals(state.visibleItems.map(ReadableItem::id).toSet(), state.displayReadingStatusByItemId.keys)
    }

    private fun TestScope.restoreBeforeCatalogObservation(
        store: ColdStartLibraryOrderStore,
        books: List<ReadableItem>,
        update: AppUiStateUpdater,
    ): List<ReadableItem> {
        val db = Room.inMemoryDatabaseBuilder(context, UnifiedReaderDatabase::class.java).allowMainThreadQueries().build()
        return try {
            val dao = db.remoteCatalogDao()
            dao.replaceSourceCatalog(source.name, emptyList(), books.map { it.toEntity(1L) })
            // Cancel the queued Room observers. The harness delivers the full catalog separately.
            val observers = TestScope(testScheduler)
            val repository = RoomRemoteCatalogRepository(dao, Dispatchers.Unconfined, observers)
            observers.cancel()
            AppColdStartLibraryViewCoordinator(store, repository, repository).restore(this, source, update)
            runCurrent()
            repository.getItems()
        } finally {
            db.close()
        }
    }

    @Test
    fun `saves and restores ordered ids per source`() {
        val store = SharedPreferencesColdStartLibraryOrderStore(context)

        store.save(SourceType.KAVITA, listOf("k-3", "k-1", "k-2"))
        store.save(SourceType.GRIMMORY, listOf("s-9"))

        assertEquals(listOf("k-3", "k-1", "k-2"), store.restore(SourceType.KAVITA))
        assertEquals(listOf("s-9"), store.restore(SourceType.GRIMMORY))
        assertEquals(emptyList<String>(), store.restore(SourceType.LOCAL))
    }

    @Test
    fun `caps the number of persisted ids and drops blanks and duplicates`() {
        val store = SharedPreferencesColdStartLibraryOrderStore(context)
        val ids = buildList {
            add("first")
            add("")
            add("first")
            addAll((0 until COLD_START_LIBRARY_ORDER_LIMIT + 50).map { index -> "id-$index" })
        }

        store.save(SourceType.KAVITA, ids)

        val restored = store.restore(SourceType.KAVITA)
        assertEquals(COLD_START_LIBRARY_ORDER_LIMIT, restored.size)
        assertEquals("first", restored.first())
        assertEquals(restored.distinct(), restored)
    }

    @Test
    fun `latest save overwrites previous order for a source`() {
        val store = SharedPreferencesColdStartLibraryOrderStore(context)

        store.save(SourceType.KAVITA, listOf("a", "b"))
        store.save(SourceType.KAVITA, listOf("c"))

        assertEquals(listOf("c"), store.restore(SourceType.KAVITA))
    }
}
