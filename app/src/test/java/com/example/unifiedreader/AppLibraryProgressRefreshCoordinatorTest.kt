package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class AppLibraryProgressRefreshCoordinatorTest {
    @Test
    fun `stale refresh result is ignored when library items change`() = runTest {
        val firstItem = sampleItem(id = "first", format = FormatType.EPUB)
        val secondItem = sampleItem(id = "second", format = FormatType.EPUB)
        assertRefreshDiscarded(firstItem, secondItem)
    }

    @Test
    fun `stale refresh is ignored when the same book changes from on hold to dropped`() = runTest {
        val held = sampleItem(format = FormatType.EPUB).copy(setAside = LibraryReadingStatus.ON_HOLD)
        val dropped = held.copy(setAside = LibraryReadingStatus.DROPPED)
        assertRefreshDiscarded(held, dropped)
        assertRefreshDiscarded(held, dropped, pendingProjection = true)
    }

    @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
    private fun TestScope.assertRefreshDiscarded(firstItem: ReadableItem, secondItem: ReadableItem, pendingProjection: Boolean = false) {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val readerSessionStore = FakeReaderSessionStore().apply {
            saveProgress(
                item = firstItem,
                locator = com.example.unifiedreader.feature.reader.core.ReaderLocator(
                    locatorType = com.example.unifiedreader.core.model.LocatorType.PAGE,
                    page = 2,
                ),
                pageCount = 10,
            )
        }
        val coordinator = AppLibraryProgressRefreshCoordinator(
            libraryStateAssembler = AppLibraryStateAssembler(
                localDocumentRepository = FakeLocalDocumentRepository(),
                remoteDownloadDataSources = emptyList<RemoteItemDownloadDataSource>(),
            ),
            readerSessionStore = readerSessionStore,
            appDispatchers = AppDispatchers(
                io = dispatcher,
                default = dispatcher,
            ),
        )
        val published = AppUiState(items = listOf(firstItem))
        var state = published
        var refreshDownloadedItems: List<ReadableItem>? = null
        var updateCalls = 0

        coordinator.refresh(
            scope = this,
            stateProvider = { if (pendingProjection) published else state },
            updateState = { transform ->
                state = transform(state)
                updateCalls += 1
            },
            refreshDownloadedRemoteItemIds = { items ->
                refreshDownloadedItems = items
            },
        )
        val latest = state.copy(items = listOf(secondItem))
        state = latest

        advanceUntilIdle()

        if (!pendingProjection) assertEquals(0, updateCalls)
        assertSame(latest, state)
        assertNull(refreshDownloadedItems)
    }

    @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
    @Test
    fun `progress is read again when a sync ends and when its catalog arrives late`() = runTest(UnconfinedTestDispatcher()) {
        val states = MutableStateFlow(AppUiState(items = listOf(sampleItem(id = "old", format = FormatType.EPUB))))
        var refreshes = 0
        backgroundScope.launch { refreshAfterSyncs(states) { refreshes += 1 } }

        states.update { it.copy(items = listOf(sampleItem(id = "older", format = FormatType.EPUB))) }
        assertEquals("nothing was synced yet", 0, refreshes)

        states.update { it.syncing(true) }
        states.update { it.copy(items = listOf(sampleItem(id = "new", format = FormatType.EPUB))) }
        assertEquals("the sync still saves the progress", 0, refreshes)

        states.update { it.syncing(false) }
        assertEquals(1, refreshes)

        states.update { it.copy(progressByItemId = emptyMap(), selectedItemId = "new") }
        assertEquals("neither the catalog nor a sync changed", 1, refreshes)

        states.update { it.copy(items = listOf(sampleItem(id = "newer", format = FormatType.EPUB))) }
        assertEquals(2, refreshes)
    }
}

private fun AppUiState.syncing(isSyncing: Boolean): AppUiState =
    withConnection(SourceType.GRIMMORY, connection(SourceType.GRIMMORY).copy(isConnecting = isSyncing))
