package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import java.io.IOException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RemoteSourceConnectionControllerTest {
    @Test
    fun `a failed library cache write keeps the successful sign-in and its libraries`() =
        checkSignInDuringCacheWrite(replaceAccount = false)

    @Test
    fun `a sign-in replaced while caching libraries is no longer reported as stored`() =
        checkSignInDuringCacheWrite(replaceAccount = true)

    private fun checkSignInDuringCacheWrite(replaceAccount: Boolean) = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val returned = listOf(Library("kavita-library", SourceType.KAVITA, "Comics"))
        val syncer = FakeKavitaCatalogSyncer(connectionResult = KavitaCatalogConnectionResult(1, returned))
        val source = AppKavitaRemoteSource(
            AppKavitaCoordinator(syncer, fixture.kavitaCredentials, RemoteSourceConnectivityPolicy()),
            fixture.kavitaCredentials,
        )
        var attempted: List<Library>? = null
        val cache = object : RemoteLibraryCacheStore by fixture.libraries {
            override suspend fun replaceCachedLibraries(
                sourceType: SourceType,
                baseUrl: String,
                username: String,
                libraries: List<Library>,
            ) {
                attempted = libraries
                if (!replaceAccount) throw IOException("Disk full")
                kotlinx.coroutines.yield()
                val store = fixture.kavitaCredentials
                store.save(checkNotNull(store.sessionFlow.value).copy(username = "other"))
            }
        }
        val controller = RemoteSourceConnectionControllerFactory(
            fixture.covers, SourceSyncTimeStore { null }, cache, fixture.pages,
        ).create(source)

        controller.connect(fixture.stateProvider, fixture.updateState, this)
        advanceUntilIdle()

        val connection = fixture.state.connection(SourceType.KAVITA)
        assertEquals(returned, attempted)
        assertEquals("reader", connection.username)
        assertEquals(!replaceAccount, connection.hasStoredSession)
        assertFalse(connection.isConnecting)
        assertFalse(connection.isError)
        assertNull(connection.activeAction)
        assertEquals(returned, connection.availableLibraries)
        assertEquals(listOf(SourceType.KAVITA), fixture.pages.clearedSourceTypes)
    }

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
        assertNull(fixture.state.selectedItemId)
        assertEquals(SourceType.KAVITA, fixture.state.selectedSource)
        assertEquals(TopLevelDestination.Library, fixture.state.topLevel)
        assertEquals(listOf(SourceType.KAVITA), fixture.pages.clearedSourceTypes)
    }

    @Test
    fun `a full sync that ends while a series is open leaves it open`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        fixture.updateState { it.copy(activeReader = null) }
        fixture.factory.create(fixture.kavita).refresh(fixture.stateProvider, fixture.updateState, this)
        fixture.updateState { it.copy(topLevel = TopLevelDestination.Library) }
        advanceUntilIdle()

        assertNotNull(fixture.kavitaSyncer.lastSyncRequest)
        assertEquals("kavita-series", fixture.state.selectedSeriesKeys[SourceType.KAVITA])
        assertEquals(TopLevelDestination.Library, fixture.state.topLevel)
        assertFalse(fixture.state.connection(SourceType.KAVITA).isConnecting)
    }

    @Test
    fun `a full sync that ends while a book is open leaves it open`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        for (place in listOf(TopLevelDestination.Settings, TopLevelDestination.Library, TopLevelDestination.Lists)) {
            fixture.factory.create(fixture.kavita).refresh(fixture.stateProvider, fixture.updateState, this)
            fixture.updateState { it.copy(topLevel = place, activeReader = FormatType.CBZ, selectedItemId = "open-item") }
            advanceUntilIdle()

            assertEquals(place, fixture.state.topLevel)
            assertEquals(FormatType.CBZ, fixture.state.activeReader)
            assertEquals("open-item", fixture.state.selectedItemId)
            assertFalse(fixture.state.connection(SourceType.KAVITA).isConnecting)
        }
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
        assertEquals("open-item", fixture.state.selectedItemId)
        assertEquals(TopLevelDestination.Settings, fixture.state.topLevel)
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
