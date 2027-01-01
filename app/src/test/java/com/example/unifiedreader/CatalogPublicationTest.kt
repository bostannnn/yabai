package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatusSnapshot
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibraryDerivedStateInput
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesInput
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesStateComputer
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class CatalogPublicationTest {
    private val book = sampleItem(format = FormatType.EPUB).copy(sourceType = SourceType.BOOKORBIT)
    private val held = mapOf(book.id to LibraryReadingStatus.ON_HOLD)
    private val dropped = mapOf(book.id to LibraryReadingStatus.DROPPED)
    private val publication = CatalogPublication()

    private fun shown() = publication.state.value.let { catalog ->
        buildProgressSummaries(catalog.items, emptyMap(), emptyMap(), catalog.statuses) { 0 }[book.id].readingStatus()
    }

    @Test
    fun viewsCountsAndPileAgreeForThreeBooksAtTheSamePosition() {
        val source = book.sourceType
        val views = listOf(LibraryView.InProgress, LibraryView.OnHold, LibraryView.Dropped)
        val items = views.indices.map { book.copy(id = "$it", remoteId = "$it", title = "Book $it") }
        val positions = items.associate { it.id to ReaderProgressSnapshot(it.id, LocatorType.PERCENT, percent = 0.4) }
        val statuses = mapOf("1" to LibraryReadingStatus.ON_HOLD, "2" to LibraryReadingStatus.DROPPED)
        val summaries = buildProgressSummaries(items, positions, emptyMap(), statuses) { 0 }
        val shelves = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver())
        val pile = shelves.compute(LibraryShelvesInput(source, items, summaries)).pile
        assertEquals(listOf(items.first()), pile.map { it.item })
        val library = LibraryDerivedStateComputer()
        views.forEachIndexed { index, view ->
            val shown = library.compute(
                LibraryDerivedStateInput(
                    selectedSource = source,
                    libraries = emptyList(),
                    items = items,
                    selectedLibraryFilters = LibraryFilterState().withView(view, source),
                    progressByItemId = summaries,
                    downloadedRemoteItemIds = emptySet(),
                    locallyAvailableRemoteItemIds = emptySet(),
                ),
            )
            assertEquals(1, shown.selectedLibraryFilterFacets.counts.views.getValue(view))
            assertEquals(listOf(items[index]), shown.visibleItems)
        }
    }

    @Test
    fun finalEqualRoomResultRetiresAnOlderBoundedReadBeforeConflation() = runTest {
        publication.full(listOf(book), CatalogStatusSnapshot(0, 1, held))
        val before = publication.state.value
        val release = CompletableDeferred<Unit>()
        val bounded = launch(start = CoroutineStart.UNDISPATCHED) {
            val ticket = publication.ticket()
            val delayed = CatalogStatusSnapshot(0, 2, dropped)
            release.await()
            publication.seed(ticket, book.sourceType, listOf(book.copy(title = "Old")), delayed)
        }
        publication.full(listOf(book), CatalogStatusSnapshot(0, 3, held))
        release.complete(Unit)
        bounded.join()
        assertSame(before, publication.state.value)
        assertEquals(LibraryReadingStatus.ON_HOLD, shown())
    }

    @Test
    fun finalEqualSparseResultAlsoRejectsAnOlderReadOfThatSource() {
        publication.full(listOf(book), CatalogStatusSnapshot(0, 1, held))
        val before = publication.state.value
        val ticket = publication.ticket()
        val delayed = CatalogStatusSnapshot(0, 2, dropped)
        publication.status(CatalogStatusSnapshot(0, 3, held))
        publication.seed(ticket, book.sourceType, emptyList(), delayed)
        assertSame(before, publication.state.value)
        assertEquals(LibraryReadingStatus.ON_HOLD, shown())
    }

    @Test
    fun delayedStatusAndFullReadCannotUndoANewerStatus() {
        publication.full(listOf(book), CatalogStatusSnapshot(0, 1, held))
        val items = publication.state.value.items
        publication.status(CatalogStatusSnapshot(0, 4, dropped))
        publication.status(CatalogStatusSnapshot(0, 3, emptyMap()))
        publication.full(listOf(book), CatalogStatusSnapshot(0, 2, held))
        assertSame(items, publication.state.value.items)
        assertEquals(LibraryReadingStatus.DROPPED, shown())
    }

    @Test
    fun newerSparseReadWaitsForItsOwnCatalogEvenIfItOvertakesFullPublication() {
        publication.full(listOf(book), CatalogStatusSnapshot(0, 1, held))
        val renamed = book.copy(title = "Changed")
        val mapped = CatalogStatusSnapshot(1, 2, emptyMap())
        publication.status(CatalogStatusSnapshot(1, 3, dropped))
        assertEquals(LibraryReadingStatus.ON_HOLD, shown())
        publication.full(listOf(renamed), mapped)
        assertEquals(renamed, publication.state.value.items.single())
        assertEquals(LibraryReadingStatus.DROPPED, shown())
    }

    @Test
    fun deletionAndReadditionNeverExposeAnUnmarkedBookBetweenTheTwoSignals() {
        publication.full(listOf(book), CatalogStatusSnapshot(0, 1, held))
        publication.status(CatalogStatusSnapshot(1, 2, emptyMap()))
        assertEquals(LibraryReadingStatus.ON_HOLD, shown())
        publication.full(emptyList(), CatalogStatusSnapshot(1, 3, emptyMap()))
        publication.full(listOf(book), CatalogStatusSnapshot(0, 1, held))
        publication.status(CatalogStatusSnapshot(2, 4, dropped))
        assertEquals(emptyList<Any>(), publication.state.value.items)
        publication.full(listOf(book), CatalogStatusSnapshot(2, 5, dropped))
        publication.status(CatalogStatusSnapshot(1, 2, emptyMap()))
        assertEquals(LibraryReadingStatus.DROPPED, shown())
    }
}
