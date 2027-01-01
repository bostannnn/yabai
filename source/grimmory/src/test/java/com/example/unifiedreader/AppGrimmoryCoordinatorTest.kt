package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class AppGrimmoryCoordinatorTest {
    @Test
    fun onlyAConfirmedOwnerOrServerChangeRetiresThePreviousCatalog() = runTest {
        val saved = GrimmoryStoredSession("Books", "https://one.example", username = "reader", accessToken = "old", refreshToken = "")
        val store = FakeGrimmoryCredentialStore(saved)
        val writer = RecordingRemoteCatalogWriter()
        val syncer = FakeGrimmoryCatalogSyncer(
            connectionResult = GrimmoryCatalogConnectionResult(
                libraryCount = 1, session = com.example.unifiedreader.data.grimmory.GrimmorySession("new", "refresh"),
            ),
        )
        val coordinator = AppGrimmoryCoordinator(syncer, store, RemoteSourceConnectivityPolicy(), writer)
        suspend fun connect(username: String, address: String) {
            val form = RemoteSourceConnectionUiState(
                SourceType.GRIMMORY, displayName = "Books", baseUrl = address, username = username, password = "test",
            )
            val ready = coordinator.prepareConnect(form) as SourceSyncPreparation.Ready
            assertTrue(coordinator.executeConnect(ready) is SourceConnectExecutionResult.Success)
        }
        connect(saved.username, saved.baseUrl)
        assertEquals(0, writer.replaceCalls)
        connect("other", saved.baseUrl)
        assertEquals(1, writer.replaceCalls)
        connect("other", "https://two.example")
        assertEquals(2, writer.replaceCalls)
        assertEquals(SourceType.GRIMMORY, writer.replacedSourceType)
        assertTrue(writer.items.isEmpty() && writer.libraries.isEmpty())
    }

    @Test
    fun `saved Grimmory sign-in follows swapped addresses and keeps edits out of storage until connect`() = runTest {
        val saved = GrimmoryStoredSession(
            displayName = "Old",
            baseUrl = "https://primary.example",
            backupBaseUrl = "http://backup.example",
            activeBaseUrl = "http://backup.example",
            username = "reader",
            accessToken = "access",
            refreshToken = "refresh",
        )
        val store = FakeGrimmoryCredentialStore(saved)
        val coordinator = AppGrimmoryCoordinator(FakeGrimmoryCatalogSyncer(), store, RemoteSourceConnectivityPolicy())
        val form = RemoteSourceConnectionUiState(
            source = SourceType.GRIMMORY,
            displayName = " Home ",
            baseUrl = " http://backup.example/ ",
            backupBaseUrl = "https://primary.example/",
            username = " reader ",
            password = " ",
        )
        val edited = saved.copy(displayName = "Home", baseUrl = "http://backup.example", backupBaseUrl = saved.baseUrl)
        assertTrue(coordinator.refreshedConnectionState(form).hasStoredSession)

        val ready = coordinator.prepareConnect(form) as SourceSyncPreparation.Ready

        assertEquals(
            GrimmoryCatalogSyncRequest(
                displayName = edited.displayName,
                baseUrl = edited.baseUrl,
                backupBaseUrl = edited.backupBaseUrl,
                activeBaseUrl = saved.activeBaseUrl,
                username = saved.username,
                accessToken = saved.accessToken,
                refreshToken = saved.refreshToken,
            ),
            ready.request,
        )
        assertEquals(form.copy(baseUrl = edited.baseUrl, backupBaseUrl = saved.baseUrl), ready.activeConnection)
        assertEquals(edited, ready.fallbackSession)
        assertEquals("Connected to Grimmory. Tap Sync now to get your library. $HTTP_WARNING_MESSAGE", ready.successConnectionMessage)
        assertEquals("Unable to connect to Grimmory", ready.failurePrefix)
        assertEquals(saved, store.sessionFlow.value)

        coordinator.executeConnect(ready)
        assertEquals(edited, store.sessionFlow.value)

        val refresh = coordinator.prepareRefresh(form.copy(username = "other", password = "draft")) as SourceSyncPreparation.Ready
        assertEquals(ready.request, refresh.request)
        assertEquals(edited, refresh.fallbackSession)
        assertEquals("Grimmory library synced. $HTTP_WARNING_MESSAGE", refresh.successConnectionMessage)
        assertEquals("Unable to sync Grimmory", refresh.failurePrefix)
    }

    @Test
    fun `Grimmory refresh distinguishes a missing session from an invalid form`() {
        val coordinator = AppGrimmoryCoordinator(
            FakeGrimmoryCatalogSyncer(), FakeGrimmoryCredentialStore(), RemoteSourceConnectivityPolicy(),
        )
        val form = RemoteSourceConnectionUiState(SourceType.GRIMMORY, baseUrl = "https://grimmory.example")
        assertEquals(SourceSyncPreparation.MissingSession, coordinator.prepareRefresh(form))
        val invalid = coordinator.prepareConnect(form) as SourceSyncPreparation.Invalid
        assertEquals(form.copy(message = "Fill in the Grimmory server name and username.", isError = true), invalid.connection)
        val missing = coordinator.prepareConnect(form.copy(username = "reader")) as SourceSyncPreparation.Invalid
        assertEquals("Enter the Grimmory password or use the saved server details.", missing.connection.message)
    }

    @Test
    fun `execute sync non-network failure does not mark source unavailable`() = runTest {
        val remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy()
        val coordinator = AppGrimmoryCoordinator(
            grimmoryCatalogSyncer = FakeGrimmoryCatalogSyncer(
                failure = IllegalStateException("Sync rejected"),
            ),
            grimmoryCredentialStore = FakeGrimmoryCredentialStore(),
            remoteSourceConnectivityPolicy = remoteSourceConnectivityPolicy,
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.GRIMMORY,
                displayName = "Grimmory",
                baseUrl = "https://grimmory.example",
                username = "reader",
                password = "secret",
                hasStoredSession = true,
            ),
        ) as SourceSyncPreparation.Ready

        val result = coordinator.executeSync(preparation, clearCoverState = {})

        assertTrue(result is SourceSyncExecutionResult.Failure)
        assertEquals(SourceConnectivityState.Online, remoteSourceConnectivityPolicy.reachabilityFor(SourceType.GRIMMORY))

        val failed = coordinator.executeConnect(preparation) as SourceConnectExecutionResult.Failure
        assertEquals(false, failed.connection.hasStoredSession)
    }

    @Test
    fun `executeConnect persists session and returns sync guidance message`() = runBlocking {
        val credentialStore = TestGrimmoryCredentialStore()
        val syncer = TestGrimmoryCatalogSyncer(
            connectResult = GrimmoryCatalogConnectionResult(
                libraryCount = 3,
                session = com.example.unifiedreader.data.grimmory.GrimmorySession(
                    accessToken = "fresh-access-token",
                    refreshToken = "fresh-refresh-token",
                ),
                activeBaseUrl = "https://backup.grimmory.example",
            ),
        )
        val coordinator = AppGrimmoryCoordinator(
            grimmoryCatalogSyncer = syncer,
            grimmoryCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.GRIMMORY,
                displayName = "Grimmory",
                baseUrl = "https://primary.grimmory.example",
                backupBaseUrl = "https://backup.grimmory.example",
                username = "reader",
                password = "secret",
            ),
        ) as SourceSyncPreparation.Ready

        val result = coordinator.executeConnect(preparation)

        assertTrue(result is SourceConnectExecutionResult.Success)
        val success = result as SourceConnectExecutionResult.Success
        assertEquals(3, success.libraryCount)
        assertEquals(
            "Connected to Grimmory. Tap Sync now to get your library.",
            success.connection.message,
        )
        assertTrue(success.connection.hasStoredSession)
        assertEquals("", success.connection.password)
        assertEquals("https://backup.grimmory.example", credentialStore.sessionFlow.value?.activeBaseUrl)
        assertEquals(preparation.request, syncer.lastConnectRequest)
    }

    @Test
    fun `execute connect rethrows cancellation`() = runTest {
        val credentialStore = FakeGrimmoryCredentialStore()
        val coordinator = AppGrimmoryCoordinator(
            grimmoryCatalogSyncer = FakeGrimmoryCatalogSyncer(
                failure = CancellationException("cancelled"),
            ),
            grimmoryCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.GRIMMORY,
                displayName = "Grimmory",
                baseUrl = "https://grimmory.example",
                username = "reader",
                password = "secret",
            ),
        ) as SourceSyncPreparation.Ready

        try {
            coordinator.executeConnect(preparation)
            fail("Expected CancellationException")
        } catch (exception: CancellationException) {
            assertEquals("cancelled", exception.message)
        }

        assertNull(credentialStore.sessionFlow.value)
    }

    @Test
    fun `execute sync rethrows cancellation`() = runTest {
        val credentialStore = FakeGrimmoryCredentialStore()
        val coordinator = AppGrimmoryCoordinator(
            grimmoryCatalogSyncer = FakeGrimmoryCatalogSyncer(
                failure = CancellationException("cancelled"),
            ),
            grimmoryCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.GRIMMORY,
                displayName = "Grimmory",
                baseUrl = "https://grimmory.example",
                username = "reader",
                password = "secret",
            ),
        ) as SourceSyncPreparation.Ready

        try {
            coordinator.executeSync(preparation, clearCoverState = {})
            fail("Expected CancellationException")
        } catch (exception: CancellationException) {
            assertEquals("cancelled", exception.message)
        }

        assertNull(credentialStore.sessionFlow.value)
    }
}

private class TestGrimmoryCatalogSyncer(
    private val connectResult: GrimmoryCatalogConnectionResult,
) : GrimmoryCatalogSyncer {
    var lastConnectRequest: GrimmoryCatalogSyncRequest? = null

    override suspend fun connect(
        request: GrimmoryCatalogSyncRequest,
    ): GrimmoryCatalogConnectionResult {
        lastConnectRequest = request
        return connectResult
    }

    override suspend fun sync(
        request: GrimmoryCatalogSyncRequest,
        onProgress: (GrimmorySyncProgress) -> Unit,
    ): GrimmoryCatalogSyncResult = error("Not used in this test.")
}

private class TestGrimmoryCredentialStore(
    initialSession: GrimmoryStoredSession? = null,
) : GrimmoryCredentialStore {
    private val sessionState = MutableStateFlow(initialSession)

    override val sessionFlow: StateFlow<GrimmoryStoredSession?> = sessionState

    override suspend fun save(
        session: GrimmoryStoredSession,
    ) {
        sessionState.value = session
    }

    override suspend fun clear() {
        sessionState.value = null
    }
}
