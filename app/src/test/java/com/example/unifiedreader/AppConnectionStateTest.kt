package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test
import com.example.unifiedreader.feature.lists.NewListServer

class AppConnectionStateTest {
    @Test
    fun `default connections contain exactly the three remote sources with their original defaults`() {
        val state = AppUiState()

        assertEquals(setOf(SourceType.KAVITA, SourceType.STUMP, SourceType.GRIMMORY), state.connections.keys)
        state.connections.forEach { (source, connection) ->
            assertEquals(RemoteSourceConnectionUiState(source), connection)
            assertSame(connection, state.connection(source))
        }
    }

    @Test
    fun `lookup supplies defaults for missing entries without changing the map`() {
        val state = AppUiState(connections = emptyMap())

        SourceType.entries.forEach { source ->
            assertEquals(RemoteSourceConnectionUiState(source), state.connection(source))
        }
        assertEquals(emptyMap<SourceType, RemoteSourceConnectionUiState>(), state.connections)
    }

    @Test
    fun `replacing a connection preserves every other entry and app field`() {
        val state = AppUiState(topLevel = TopLevelDestination.Settings, selectedItemId = "open-item")
        val replacement = state.connection(SourceType.STUMP).copy(displayName = "Home Stump")
        val changed = state.withConnection(SourceType.STUMP, replacement)

        assertSame(replacement, changed.connection(SourceType.STUMP))
        assertSame(state.connection(SourceType.KAVITA), changed.connection(SourceType.KAVITA))
        assertSame(state.connection(SourceType.GRIMMORY), changed.connection(SourceType.GRIMMORY))
        assertEquals(state.copy(connections = state.connections + (SourceType.STUMP to replacement)), changed)
        assertSame(state, state.withConnection(SourceType.LOCAL, RemoteSourceConnectionUiState(SourceType.LOCAL)))
    }

    @Test
    fun `ordered connections and visible source lists ignore map insertion order`() {
        val expected = listOf(SourceType.KAVITA, SourceType.STUMP, SourceType.GRIMMORY)
        val state = AppUiState(
            connections = expected.reversed().associateWith { source ->
                RemoteSourceConnectionUiState(source, hasStoredSession = true, isSessionKnown = true)
            },
        )

        assertEquals(expected, state.orderedRemoteConnections().map { it.source })
        assertEquals(expected, state.serverSessions.keys.toList())
        assertEquals(expected, state.navigationConnectedServers.toList())
        // Smart lists have always offered Grimmory, Kavita, Stump, then this device.
        assertEquals(
            listOf(SourceType.GRIMMORY, SourceType.KAVITA, SourceType.STUMP, SourceType.LOCAL),
            smartListSources(state),
        )
        assertEquals(listOf(SourceType.KAVITA, SourceType.GRIMMORY), connectedListServers(state).toList())
    }

    @Test
    fun `ordered lookup keeps absent sources in place and ignores local entries`() {
        val state = AppUiState(
            connections = mapOf(SourceType.LOCAL to RemoteSourceConnectionUiState(SourceType.LOCAL)),
        )

        assertEquals(
            listOf(SourceType.KAVITA, SourceType.STUMP, SourceType.GRIMMORY).map { RemoteSourceConnectionUiState(it) },
            state.orderedRemoteConnections(),
        )
        assertEquals(listOf(SourceType.LOCAL), smartListSources(state))
    }

    @Test
    fun `new list destinations retain order and wording regardless of input order`() {
        assertEquals(
            listOf(
                NewListServer(SourceType.KAVITA, "A reading list, also in Kavita's web reader. Kavita issues only."),
                NewListServer(SourceType.GRIMMORY, "A shelf, also in Grimmory's web app. Grimmory books only."),
            ),
            newListServers(linkedSetOf(SourceType.LOCAL, SourceType.GRIMMORY, SourceType.STUMP, SourceType.KAVITA)),
        )
        assertEquals(emptyList<NewListServer>(), newListServers(setOf(SourceType.LOCAL, SourceType.STUMP)))
        assertEquals(
            listOf(NewListServer(SourceType.GRIMMORY, "A shelf, also in Grimmory's web app. Grimmory books only.")),
            newListServers(setOf(SourceType.GRIMMORY)),
        )
    }
}
