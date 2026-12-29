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
