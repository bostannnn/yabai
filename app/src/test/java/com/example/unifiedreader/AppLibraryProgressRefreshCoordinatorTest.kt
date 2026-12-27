package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AppLibraryProgressRefreshCoordinatorTest {
    @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
    @Test
    fun `stale refresh result is ignored when library items change`() = runTest {
        val dispatcher = StandardTestDispatcher(testScheduler)
        val firstItem = sampleItem(id = "first", format = FormatType.EPUB)
        val secondItem = sampleItem(id = "second", format = FormatType.EPUB)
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
        var state = AppUiState(items = listOf(firstItem))
        var refreshDownloadedItems: List<com.example.unifiedreader.core.model.ReadableItem>? = null
        var updateCalls = 0

        coordinator.refresh(
            scope = backgroundScope,
            stateProvider = { state },
            updateState = { transform ->
                state = transform(state)
                updateCalls += 1
            },
            refreshDownloadedRemoteItemIds = { items ->
                refreshDownloadedItems = items
            },
        )
        state = state.copy(items = listOf(secondItem))

        advanceUntilIdle()

        assertEquals(0, updateCalls)
        assertEquals(emptyMap<String, com.example.unifiedreader.feature.library.ItemProgressSummary>(), state.progressByItemId)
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
