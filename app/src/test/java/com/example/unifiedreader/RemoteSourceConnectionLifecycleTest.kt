package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.journal.JournalSnapshot
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RemoteSourceConnectionLifecycleTest {
    @Test
    fun `a fast refresh alone cannot enable Discard`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        for (source in fixture.sources.keys) {
            fixture.coordinator.fastSyncServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
            advanceUntilIdle()
            assertTrue(!fixture.state.connection(source).fullSyncThisRun)
        }
    }

    @Test
    fun `a book removed by fast sync needs another full sync before Discard`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val source = SourceType.GRIMMORY
        val book = ReadableItem("grimmory:item:1", source, "library", title = "Book", format = FormatType.EPUB)
        val other = book.copy(id = "grimmory:item:2")
        val place = ReaderProgressSnapshot(book.id, LocatorType.PERCENT, percent = 0.4, syncState = SyncState.DIRTY)
        fun settings(catalog: List<ReadableItem>) = buildPendingRemoteSyncSummary(
            mapOf(book.id to place), JournalSnapshot(), catalog, emptyMap(), emptyMap(), isCatalogComplete = true,
        ).toSyncSettingsUiState(emptyList(), fixture.state.connections)

        fixture.coordinator.refreshServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertTrue(fixture.state.connection(source).fullSyncThisRun)
        assertTrue(settings(listOf(book, other)).goneItems.isEmpty())

        fixture.coordinator.fastSyncServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertEquals(1, fixture.grimmorySyncer.refreshCount)
        assertNull(settings(listOf(other)).goneItems.single().revision)

        fixture.coordinator.refreshServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertEquals(place, settings(listOf(other)).goneItems.single().revision)
    }

    @Test
    fun `a fast sync without catalogue changes preserves the last full sync`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val source = SourceType.KAVITA
        fixture.coordinator.refreshServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        fixture.coordinator.fastSyncServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertNotNull(fixture.kavitaSyncer.lastFastSyncRequest)
        assertTrue(fixture.state.connection(source).fullSyncThisRun)
    }

    @Test
    fun cancelSignInPreservesStoredAccountsAndNeverCancelsSync() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        for (source in fixture.sources.keys) {
            val coordinator = fixture.coordinator
            coordinator.connectServer(source, fixture.stateProvider, fixture.updateState, this)
            coordinator.cancelConnect(source, fixture.updateState)
            val state = fixture.state.connection(source)
            assertTrue(state.hasStoredSession)
            assertTrue(!state.isConnecting && state.activeAction == null && state.message == null)
            assertTrue(!state.fullSyncThisRun)
            coordinator.refreshServerLibrary(source, fixture.stateProvider, fixture.updateState, this)
            coordinator.cancelConnect(source, fixture.updateState)
            assertTrue(fixture.state.connection(source).isConnecting)
            advanceUntilIdle()
            assertTrue(fixture.state.connection(source).fullSyncThisRun)
        }
        assertEquals(null, fixture.kavitaSyncer.lastConnectRequest)
        assertEquals(null, fixture.grimmorySyncer.lastConnectRequest)
        assertNotNull(fixture.kavitaSyncer.lastSyncRequest)
        assertEquals(1, fixture.grimmorySyncer.syncCount)
    }

    @Test
    fun `leaving the account form puts the saved server back`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val coordinator = fixture.coordinator
        val library = Library("kavita-library", SourceType.KAVITA, "Comics")
        fixture.libraries.replaceCachedLibraries(SourceType.KAVITA, "https://kavita.example", "reader", listOf(library))
        coordinator.observeStoredSessions(backgroundScope, fixture.stateProvider, fixture.updateState)
        runCurrent()
        val form = fixture.factory.create(fixture.kavita).form
        form.onBaseUrlChanged("https://typo.example", fixture.updateState)
        form.onPasswordChanged("typed", fixture.updateState)
        assertTrue(!fixture.state.connection(SourceType.KAVITA).hasStoredSession)

        coordinator.cancelConnect(SourceType.KAVITA, fixture.updateState)

        val restored = fixture.state.connection(SourceType.KAVITA)
        assertEquals("https://kavita.example", restored.baseUrl)
        assertEquals("", restored.password)
        assertTrue(restored.hasStoredSession)
        assertEquals(listOf(library), restored.availableLibraries)
    }

    @Test
    fun `leaving an untouched account form keeps the server's last error`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val form = fixture.factory.create(fixture.kavita).form
        form.update(fixture.updateState) { it.copy(message = "The server stopped responding.", isError = true) }

        fixture.coordinator.cancelConnect(SourceType.KAVITA, fixture.updateState)

        val connection = fixture.state.connection(SourceType.KAVITA)
        assertTrue(connection.hasStoredSession && connection.isError)
        assertEquals("The server stopped responding.", connection.message)
    }

    @Test
    fun `a server's libraries stay while it syncs and after a sync that failed`() = runTest {
        val fixture = RemoteSourceTestFixture(this, kavitaFailure = IllegalStateException("The server stopped responding."))
        val library = Library("kavita-library", SourceType.KAVITA, "Comics")
        fixture.libraries.replaceCachedLibraries(SourceType.KAVITA, "https://kavita.example", "reader", listOf(library))
        fixture.coordinator.observeStoredSessions(backgroundScope, fixture.stateProvider, fixture.updateState)
        runCurrent()

        val controller = fixture.factory.create(fixture.kavita)
        controller.form.update(fixture.updateState) { it.copy(fullSyncThisRun = true) }
        controller.refresh(fixture.stateProvider, fixture.updateState, this)
        val syncing = fixture.state.connection(SourceType.KAVITA)
        assertTrue(syncing.isConnecting && !syncing.fullSyncThisRun)
        assertEquals(listOf(library), syncing.availableLibraries)

        advanceUntilIdle()
        val failed = fixture.state.connection(SourceType.KAVITA)
        assertTrue(failed.isError && !failed.isConnecting)
        assertTrue(!failed.fullSyncThisRun)
        assertEquals(listOf(library), failed.availableLibraries)
    }

    @Test
    fun `initialize and observe visit every collected source and restore cached libraries`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.sources.values.forEach { source ->
            val connection = fixture.factory.create(source).form.connection(fixture.state)
            assertTrue(connection.hasStoredSession)
            assertEquals(source.sessionFlow.value?.baseUrl, connection.baseUrl)
        }
        val library = Library("kavita-library", SourceType.KAVITA, "Comics")
        fixture.libraries.replaceCachedLibraries(SourceType.KAVITA, "https://kavita.example", "reader", listOf(library))
        fixture.coordinator.observeStoredSessions(backgroundScope, fixture.stateProvider, fixture.updateState)
        runCurrent()
        assertEquals(listOf(library), fixture.state.connection(SourceType.KAVITA).availableLibraries)

        fixture.kavitaCredentials.save(requireNotNull(fixture.kavitaCredentials.sessionFlow.value).copy(displayName = "K"))
        fixture.grimmoryCredentials.save(requireNotNull(fixture.grimmoryCredentials.sessionFlow.value).copy(displayName = "G"))
        runCurrent()
        assertEquals("K", fixture.state.connection(SourceType.KAVITA).displayName)
        assertEquals("G", fixture.state.connection(SourceType.GRIMMORY).displayName)
        assertEquals(listOf(library), fixture.state.connection(SourceType.KAVITA).availableLibraries)
    }

    @Test
    fun `connect delegates through the map without navigating or syncing`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.coordinator.connectServer(SourceType.KAVITA, fixture.stateProvider, fixture.updateState, this)
        fixture.coordinator.connectServer(SourceType.GRIMMORY, fixture.stateProvider, fixture.updateState, this)
        assertEquals("Connecting to Kavita.", fixture.state.connection(SourceType.KAVITA).message)
        assertEquals("Connecting to Grimmory.", fixture.state.connection(SourceType.GRIMMORY).message)
        advanceUntilIdle()

        assertNotNull(fixture.kavitaSyncer.lastConnectRequest)
        assertNotNull(fixture.grimmorySyncer.lastConnectRequest)
        assertEquals(TopLevelDestination.Settings, fixture.state.topLevel)
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals(setOf(SourceType.KAVITA), fixture.pages.clearedSourceTypes.toSet())
    }
}
