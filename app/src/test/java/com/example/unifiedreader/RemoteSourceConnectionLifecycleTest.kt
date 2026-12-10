package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RemoteSourceConnectionLifecycleTest {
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
        fixture.stumpCredentials.save(requireNotNull(fixture.stumpCredentials.sessionFlow.value).copy(displayName = "S"))
        fixture.grimmoryCredentials.save(requireNotNull(fixture.grimmoryCredentials.sessionFlow.value).copy(displayName = "G"))
        runCurrent()
        assertEquals("K", fixture.state.connection(SourceType.KAVITA).displayName)
        assertEquals("S", fixture.state.connection(SourceType.STUMP).displayName)
        assertEquals("G", fixture.state.connection(SourceType.GRIMMORY).displayName)
        assertEquals(listOf(library), fixture.state.connection(SourceType.KAVITA).availableLibraries)
    }

    @Test
    fun `connect delegates through the map without navigating or syncing`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.coordinator.connectServer(SourceType.KAVITA, fixture.stateProvider, fixture.updateState, this)
        fixture.coordinator.connectServer(SourceType.STUMP, fixture.stateProvider, fixture.updateState, this)
        fixture.coordinator.connectServer(SourceType.GRIMMORY, fixture.stateProvider, fixture.updateState, this)
        assertEquals("Connecting to Kavita.", fixture.state.connection(SourceType.KAVITA).message)
        assertEquals("Connecting to Stump.", fixture.state.connection(SourceType.STUMP).message)
        assertEquals("Connecting to Grimmory.", fixture.state.connection(SourceType.GRIMMORY).message)
        advanceUntilIdle()

        assertNotNull(fixture.kavitaSyncer.lastConnectRequest)
        assertNotNull(fixture.stumpSyncer.lastConnectRequest)
        assertNotNull(fixture.grimmorySyncer.lastConnectRequest)
        assertEquals(TopLevelDestination.Settings, fixture.state.topLevel)
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals("stump-series", fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertEquals(setOf(SourceType.KAVITA, SourceType.STUMP), fixture.pages.clearedSourceTypes.toSet())
    }
}
