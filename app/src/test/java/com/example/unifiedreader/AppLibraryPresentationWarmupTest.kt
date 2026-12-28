package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesStateComputer
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AppLibraryPresentationWarmupTest {
    private val source = SourceType.GRIMMORY
    private val book = ReadableItem(
        id = "grimmory:book:1",
        sourceType = source,
        libraryId = source.remoteLibraryId("books"),
        remoteId = "1",
        title = "Beryl",
        format = FormatType.EPUB,
    )
    private val progress = ItemProgressSummary("Continue", 0.5f, lastReadAtEpochMillis = 10L)
    private val journal = AppUiState(topLevel = TopLevelDestination.Journal, selectedSource = source)

    @Test
    fun `Journal prepares the hydrated selection first without publishing and opens its saved view immediately`() = runTest {
        val reads = mutableListOf<SourceType>()
        val coordinator = coordinator {
            reads += it.selectedSource
            null
        }
        val initial = coordinator.initialize(journal)
        val earlier = book.copy(id = "grimmory:book:2", remoteId = "2", title = "Amber")
        val excluded = book.copy(id = "grimmory:book:3", remoteId = "3", format = FormatType.PDF)
        val items = CountingCatalog(listOf(book, earlier, excluded))
        val published = mutableListOf<AppUiState>()
        coordinator.warmup.start(this)
        advanceUntilIdle()
        assertTrue(reads.isEmpty())
        coordinator.updateState(
            initial,
            { state ->
                state.copy(
                    items = items,
                    hydratedSources = setOf(SourceType.KAVITA, source),
                    sourceOrder = listOf(SourceType.KAVITA, source),
                    progressByItemId = mapOf(book.id to progress),
                    libraryFiltersBySource = mapOf(source to LibraryFilterState(formats = setOf(FormatType.EPUB))),
                    librarySortsBySource = mapOf(source to LibrarySortMode.TITLE),
                )
            },
            this,
            published::add,
        )
        assertEquals(0, items.reads)
        advanceUntilIdle()
        assertEquals(listOf(source, SourceType.KAVITA), reads)
        assertTrue(items.reads > 0)
        val hidden = published.single()
        assertEquals(TopLevelDestination.Journal, hidden.topLevel)
        assertTrue(hidden.visibleItems.isEmpty())
        val beforeTap = items.reads
        coordinator.updateState(hidden, { it.copy(topLevel = TopLevelDestination.Library) }, this, published::add)

        assertEquals(beforeTap, items.reads)
        assertEquals(2, reads.size)
        assertEquals(2, published.size)
        val opened = published.last()
        assertTrue(opened.libraryHasAllBadges)
        assertEquals(listOf(earlier, book), opened.visibleItems)
        assertEquals(progress, opened.libraryShelvesState.continueReading.single().progress)
        assertFalse(opened.libraryShelvesState.isLoading)
        advanceUntilIdle()
        assertEquals(3, published.size)
        assertSame(opened.visibleItems, published.last().visibleItems)
    }

    @Test
    fun `preparation supersedes an identical startup seed and survives an unrelated update`() = runTest {
        val coordinator = coordinator()
        val initial = coordinator.initialize(hydratedJournal())
        assertFalse(initial.libraryHasAllBadges)
        coordinator.warmup.start(this)
        advanceUntilIdle()
        val opened = mutableListOf<AppUiState>()
        coordinator.updateState(initial, { it.copy(topLevel = TopLevelDestination.Library) }, this, opened::add)
        val ready = opened.single()
        assertTrue(ready.libraryHasAllBadges)
        coordinator.updateState(ready, { it.copy(libraryScrollToTopRequest = 1L) }, this, opened::add)
        assertSame(ready.visibleItems, opened.last().visibleItems)
        assertTrue(opened.last().libraryHasAllBadges)
        advanceUntilIdle()
        assertEquals(3, opened.size)
        assertSame(ready.visibleItems, opened.last().visibleItems)
    }

    @Test
    fun `a replacement catalog and changed search are prepared again without publishing`() = runTest {
        val coordinator = coordinator()
        val initial = coordinator.initialize(hydratedJournal())
        coordinator.warmup.start(this)
        advanceUntilIdle()
        val replacement = book.copy(title = "Jasper")
        val published = mutableListOf<AppUiState>()
        coordinator.updateState(
            initial,
            { it.copy(items = listOf(replacement), librarySearchQueriesBySource = mapOf(source to "Jasper")) },
            this,
            published::add,
        )
        advanceUntilIdle()
        val hidden = published.single()
        coordinator.updateState(hidden, { it.copy(topLevel = TopLevelDestination.Library) }, this, published::add)
        assertEquals(2, published.size)
        assertEquals(listOf(replacement), published.last().visibleItems)
        assertFalse(published.last().libraryShelvesState.hasContent)
        assertTrue(published.last().libraryHasAllBadges)
    }

    @Test
    fun `changed progress drops a prepared grid and shelves before the next tap`() = runTest {
        val coordinator = coordinator()
        val initial = coordinator.initialize(hydratedJournal())
        coordinator.warmup.start(this)
        advanceUntilIdle()
        val published = mutableListOf<AppUiState>()
        coordinator.updateState(initial, { it.copy(progressByItemId = emptyMap()) }, this, published::add)
        coordinator.updateState(published.single(), { it.copy(topLevel = TopLevelDestination.Library) }, this, published::add)
        assertEquals(1, published.size)
        advanceUntilIdle()
        assertEquals(2, published.size)
        assertTrue(published.last().libraryHasAllBadges)
        assertFalse(published.last().libraryShelvesState.hasContent)
        assertTrue(published.last().displayProgressByItemId.isEmpty())
    }

    @Test
    fun `cold Grimmory and Local opens and intervening updates never walk the catalog on the caller`() = runTest {
        for (item in listOf(book, sampleItem(format = FormatType.EPUB, isLocalImport = true))) {
            val coordinator = coordinator()
            val initial = coordinator.initialize(journal)
            val items = CountingCatalog(listOf(item))
            val opened = mutableListOf<AppUiState>()
            coordinator.updateState(
                initial,
                { it.copy(topLevel = TopLevelDestination.Library, selectedSource = item.sourceType, items = items) },
                this,
                opened::add,
            )
            coordinator.updateState(initial, { it.copy(libraryScrollToTopRequest = 1L) }, this, opened::add)
            assertEquals(0, items.reads)
            assertTrue(opened.isEmpty())
            advanceUntilIdle()
            assertTrue(items.reads > 0)
            assertEquals(listOf(item), opened.single().visibleItems)
            assertTrue(opened.single().libraryHasAllBadges)
            assertEquals(1L, opened.single().libraryScrollToTopRequest)
        }
    }

    @Test
    fun `reader prevents preparation and cancels an in flight preparation`() = runTest {
        val gate = CompletableDeferred<Unit>()
        var attempts = 0
        val coordinator = coordinator {
            attempts++
            gate.await()
            null
        }
        var state = coordinator.initialize(hydratedJournal().copy(activeReader = FormatType.EPUB, selectedItemId = book.id))
        coordinator.warmup.start(this)
        advanceUntilIdle()
        assertEquals(0, attempts)
        coordinator.updateState(state, { it.copy(activeReader = null, selectedItemId = null) }, this) { state = it }
        advanceUntilIdle()
        assertEquals(1, attempts)
        coordinator.updateState(state, { it.copy(activeReader = FormatType.EPUB, selectedItemId = book.id) }, this) { state = it }
        gate.complete(Unit)
        advanceUntilIdle()
        val opened = mutableListOf<AppUiState>()
        coordinator.updateState(
            state,
            { it.copy(activeReader = null, selectedItemId = null, topLevel = TopLevelDestination.Library) },
            this,
            opened::add,
        )
        assertFalse(opened.single().libraryHasAllBadges)
        advanceUntilIdle()
        assertEquals(2, opened.size)
        assertTrue(opened.last().libraryHasAllBadges)
    }

    @Test
    fun `starting on a library prepares only other connected roots after first draw`() = runTest {
        val reads = mutableListOf<SourceType>()
        val coordinator = coordinator {
            reads += it.selectedSource
            null
        }
        val initial = coordinator.initialize(
            hydratedJournal().copy(
                topLevel = TopLevelDestination.Library,
                selectedSource = SourceType.LOCAL,
                hydratedSources = SourceType.entries.toSet(),
                lastConnectedSources = setOf(source),
            ),
        )
        advanceUntilIdle()
        assertTrue(reads.isEmpty())
        coordinator.warmup.start(this)
        advanceUntilIdle()
        assertEquals(listOf(source), reads)
        val opened = mutableListOf<AppUiState>()
        coordinator.updateState(initial, { it.copy(selectedSource = source) }, this, opened::add)
        assertEquals(listOf(book), opened.single().visibleItems)
        assertTrue(opened.single().libraryHasAllBadges)
    }

    private fun hydratedJournal() = journal.copy(
        items = listOf(book),
        progressByItemId = mapOf(book.id to progress),
        hydratedSources = setOf(source),
    )

    private fun TestScope.coordinator(resolver: LibraryShelvesInputResolver = LibraryShelvesInputResolver { null }) =
        AppLibraryStateRecomputeCoordinator(
            libraryDerivedStateComputer = LibraryDerivedStateComputer(),
            libraryShelvesStateComputer = LibraryShelvesStateComputer(LibrarySeriesContinuationResolver()),
            shelvesInputResolver = resolver,
            appDispatchers = AppDispatchers(default = StandardTestDispatcher(testScheduler)),
        )

    private class CountingCatalog(private val items: List<ReadableItem>) : AbstractList<ReadableItem>() {
        var reads = 0
        override val size: Int get() = items.size
        override fun get(index: Int): ReadableItem {
            reads++
            return items[index]
        }
    }
}
