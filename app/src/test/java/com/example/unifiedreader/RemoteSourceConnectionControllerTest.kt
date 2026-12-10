package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RemoteSourceConnectionControllerTest {
    @Test
    fun `Kavita full sync opens library and closes only its series`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val controller = fixture.factory.create(fixture.kavita)

        controller.refresh(fixture.stateProvider, fixture.updateState, this)
        assertEquals("Syncing Kavita library.", fixture.state.connection(SourceType.KAVITA).message)
        assertEquals(ServerConnectionAction.Sync, fixture.state.connection(SourceType.KAVITA).activeAction)
        advanceUntilIdle()

        assertNotNull(fixture.kavitaSyncer.lastSyncRequest)
        assertNull(fixture.kavitaSyncer.lastFastSyncRequest)
        assertNull(fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals("stump-series", fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertNull(fixture.state.selectedItemId)
        assertEquals(SourceType.KAVITA, fixture.state.selectedSource)
        assertEquals(TopLevelDestination.Library, fixture.state.topLevel)
        assertEquals(listOf(SourceType.KAVITA), fixture.pages.clearedSourceTypes)
    }

    @Test
    fun `Kavita fast sync from settings closes its series and keeps unchanged pages`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.coordinator.fastSyncServerLibrary(SourceType.KAVITA, fixture.stateProvider, fixture.updateState, this)
        assertEquals("Fast syncing Kavita library.", fixture.state.connection(SourceType.KAVITA).message)
        advanceUntilIdle()

        assertNotNull(fixture.kavitaSyncer.lastFastSyncRequest)
        assertNull(fixture.kavitaSyncer.lastSyncRequest)
        assertNull(fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals("stump-series", fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertEquals(emptyList<SourceType>(), fixture.pages.clearedSourceTypes)
    }

    @Test
    fun `Kavita selected library refresh uses fast sync and preserves context`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.coordinator.refreshSelectedRemoteLibrary(fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()

        assertNotNull(fixture.kavitaSyncer.lastFastSyncRequest)
        assertNull(fixture.kavitaSyncer.lastSyncRequest)
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals("stump-series", fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertEquals("open-item", fixture.state.selectedItemId)
        assertEquals(TopLevelDestination.Settings, fixture.state.topLevel)
    }

    @Test
    fun `Stump full sync clears both series but in-place refresh retains them`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.state = fixture.state.copy(selectedSource = SourceType.STUMP)
        fixture.coordinator.refreshSelectedRemoteLibrary(fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals("stump-series", fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertNotNull(fixture.stumpSyncer.lastSyncRequest)

        fixture.coordinator.refreshServerLibrary(SourceType.STUMP, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertNull(fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertNull(fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertEquals(SourceType.STUMP, fixture.state.selectedSource)
    }

    @Test
    fun `Grimmory selected refresh is light and settings sync is full`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.state = fixture.state.copy(selectedSource = SourceType.GRIMMORY)
        fixture.coordinator.refreshSelectedRemoteLibrary(fixture.stateProvider, fixture.updateState, this)
        assertEquals(ServerConnectionAction.FastSync, fixture.state.connection(SourceType.GRIMMORY).activeAction)
        advanceUntilIdle()
        assertEquals(1, fixture.grimmorySyncer.refreshCount)
        assertEquals(0, fixture.grimmorySyncer.syncCount)
        assertEquals("open-item", fixture.state.selectedItemId)

        fixture.coordinator.refreshServerLibrary(SourceType.GRIMMORY, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertEquals(1, fixture.grimmorySyncer.refreshCount)
        assertEquals(1, fixture.grimmorySyncer.syncCount)
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals("stump-series", fixture.state.selectedSeriesKeys[SourceType.STUMP])
        assertEquals(emptyList<SourceType>(), fixture.pages.clearedSourceTypes)
    }

    @Test
    fun `local library refresh is a no-op`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.state = fixture.state.copy(selectedSource = SourceType.LOCAL)
        val before = fixture.state
        fixture.coordinator.refreshSelectedRemoteLibrary(fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertEquals(before, fixture.state)
        assertNull(fixture.kavitaSyncer.lastFastSyncRequest)
        assertNull(fixture.stumpSyncer.lastSyncRequest)
        assertEquals(0, fixture.grimmorySyncer.refreshCount)
    }

    @Test
    fun `missing Kavita session retains the fast-sync message and current series`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.kavitaCredentials.clear()
        fixture.coordinator.fastSyncServerLibrary(SourceType.KAVITA, fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()
        assertEquals("Connect to Kavita before fast syncing the library.", fixture.state.connection(SourceType.KAVITA).message)
        assertEquals(true, fixture.state.connection(SourceType.KAVITA).isError)
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertNull(fixture.kavitaSyncer.lastFastSyncRequest)
    }
}
