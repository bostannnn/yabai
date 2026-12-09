package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertSame
import org.junit.Test

class RemoteSourceConnectionFormTest {
    @Test
    fun `keyed display name edits change only the requested source`() = assertIsolatedEdit(
        expected = "Home server",
        valueOf = RemoteSourceConnectionUiState::displayName,
    ) { coordinator, source, update ->
        coordinator.onServerDisplayNameChanged(source, "Home server", update)
    }

    @Test
    fun `keyed base URL edits change only the requested source`() = assertIsolatedEdit(
        expected = "https://new.example",
        valueOf = RemoteSourceConnectionUiState::baseUrl,
    ) { coordinator, source, update ->
        coordinator.onServerBaseUrlChanged(source, "https://new.example", update)
    }

    @Test
    fun `keyed backup URL edits change only the requested source`() = assertIsolatedEdit(
        expected = "https://backup.example",
        valueOf = RemoteSourceConnectionUiState::backupBaseUrl,
    ) { coordinator, source, update ->
        coordinator.onServerBackupBaseUrlChanged(source, "https://backup.example", update)
    }

    @Test
    fun `keyed username edits change only the requested source`() = assertIsolatedEdit(
        expected = "another-reader",
        valueOf = RemoteSourceConnectionUiState::username,
    ) { coordinator, source, update ->
        coordinator.onServerUsernameChanged(source, "another-reader", update)
    }

    @Test
    fun `keyed password edits change only the requested source`() = assertIsolatedEdit(
        expected = "new-password",
        valueOf = RemoteSourceConnectionUiState::password,
    ) { coordinator, source, update ->
        coordinator.onServerPasswordChanged(source, "new-password", update)
    }

    private fun assertIsolatedEdit(
        expected: String,
        valueOf: (RemoteSourceConnectionUiState) -> String,
        edit: (AppRemoteSourcesCoordinator, SourceType, AppUiStateUpdater) -> Unit,
    ) = runTest {
        val fixture = RemoteSourceTestFixture(this)
        listOf(SourceType.KAVITA, SourceType.STUMP, SourceType.GRIMMORY).forEach { source ->
            val before = fixture.state
            edit(fixture.coordinator, source, fixture.updateState)
            val changed = fixture.state.connection(source)

            assertNotEquals(before.connection(source), changed)
            assertEquals(expected, valueOf(changed))
            assertEquals(before.copy(connections = before.connections + (source to changed)), fixture.state)
            before.connections.filterKeys { it != source }.forEach { (otherSource, connection) ->
                assertSame(connection, fixture.state.connection(otherSource))
            }
        }
    }
}
