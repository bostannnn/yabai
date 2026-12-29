package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import org.junit.Assert.assertEquals
import org.junit.Test

class AppLibraryRefreshStateTest {
    @Test
    fun emptyCatalogShowsLoadingOnlyDuringRemoteSync() {
        val source = SourceType.KAVITA
        val syncing = AppUiState(selectedSource = source).withConnection(
            source,
            RemoteSourceConnectionUiState(
                source = source, hasStoredSession = true,
                isConnecting = true, activeAction = ServerConnectionAction.Sync,
            ),
        )
        assertEquals(true, syncing.isEmptyCatalogSyncing())
        assertEquals(false, syncing.copy(librarySearchQueriesBySource = mapOf(source to "music")).isEmptyCatalogSyncing())
        assertEquals(false, syncing.copy(selectedSource = SourceType.LOCAL).isEmptyCatalogSyncing())
        assertEquals(false, AppUiState(selectedSource = source).isEmptyCatalogSyncing())
    }

    @Test
    fun `refresh library shows on every connected server and not on local`() {
        val connected = AppUiState(
            connections = mapOf(
                SourceType.KAVITA to RemoteSourceConnectionUiState(source = SourceType.KAVITA, hasStoredSession = true),
                SourceType.GRIMMORY to RemoteSourceConnectionUiState(source = SourceType.GRIMMORY, hasStoredSession = true),
                SourceType.BOOKORBIT to RemoteSourceConnectionUiState(source = SourceType.BOOKORBIT, hasStoredSession = true),
            ),
        )
        listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT).forEach { source ->
            assertEquals(
                LibraryRefreshTopBarState(isVisible = true, isEnabled = true, isRefreshing = false),
                connected.copy(selectedSource = source).libraryRefreshTopBarState(),
            )
        }
        assertEquals(LibraryRefreshTopBarState(), connected.copy(selectedSource = SourceType.LOCAL).libraryRefreshTopBarState())
        assertEquals(LibraryRefreshTopBarState(), AppUiState(selectedSource = SourceType.GRIMMORY).libraryRefreshTopBarState())
    }

    @Test
    fun `the ring shows while any sync of the library runs, not while it connects`() {
        fun grimmoryDoing(action: ServerConnectionAction) = AppUiState(selectedSource = SourceType.GRIMMORY).withConnection(
            SourceType.GRIMMORY,
            RemoteSourceConnectionUiState(
                source = SourceType.GRIMMORY,
                hasStoredSession = true,
                isConnecting = true,
                activeAction = action,
            ),
        ).libraryRefreshTopBarState()

        listOf(ServerConnectionAction.FastSync, ServerConnectionAction.Sync, ServerConnectionAction.FullSync).forEach { action ->
            assertEquals(
                LibraryRefreshTopBarState(isVisible = true, isEnabled = false, isRefreshing = true),
                grimmoryDoing(action),
            )
        }
        assertEquals(
            LibraryRefreshTopBarState(isVisible = true, isEnabled = false, isRefreshing = false),
            grimmoryDoing(ServerConnectionAction.Connect),
        )
    }
}
