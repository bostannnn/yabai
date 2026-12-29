package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import org.junit.Assert.assertEquals
import org.junit.Test

class SourceListOrderTest {
    private val order = listOf(SourceType.LOCAL, SourceType.GRIMMORY, SourceType.KAVITA)
    private val state = AppUiState(
        sourceOrder = order,
        connections = SourceType.entries.filterNot { it == SourceType.LOCAL }.associateWith { source ->
            RemoteSourceConnectionUiState(source, hasStoredSession = true)
        },
    )

    @Test
    fun `smart list picker follows the rail with Local last and preserves connected filtering`() {
        assertEquals(
            listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT, SourceType.LOCAL),
            smartListSources(state),
        )
        val disconnected = state.withConnection(SourceType.GRIMMORY, RemoteSourceConnectionUiState(SourceType.GRIMMORY))
        assertEquals(listOf(SourceType.KAVITA, SourceType.BOOKORBIT, SourceType.LOCAL), smartListSources(disconnected))
        assertEquals(
            listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT, SourceType.LOCAL),
            smartListSources(state.copy(sourceOrder = SourceType.entries.toList())),
        )
    }

    @Test
    fun `list destinations follow the rail while preserving supported destinations and wording`() {
        val connected = connectedListServers(state)
        assertEquals(listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.BOOKORBIT), connected.toList())
        assertEquals(connected.toList(), newListServers(connected, order).map { it.sourceType })
        assertEquals(
            listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT),
            connectedListServers(state.copy(sourceOrder = SourceType.entries.toList())).toList(),
        )
    }

    @Test
    fun `sync status server groups follow the rail without changing their contents`() {
        val summary = AppPendingRemoteSyncSummary(
            groups = listOf(SourceType.KAVITA, SourceType.GRIMMORY).map { source ->
                AppPendingRemoteSyncSourceGroup(source, SourceConnectivityState.Unknown, emptyList())
            },
        )
        val defaultState = summary.toSyncSettingsUiState(SourceType.entries.toList())
        val reordered = summary.toSyncSettingsUiState(order)
        assertEquals(listOf("Grimmory", "Kavita"), reordered.sourceGroups.map { it.sourceLabel })
        assertEquals(defaultState.copy(sourceGroups = defaultState.sourceGroups.reversed()), reordered)
    }
}
