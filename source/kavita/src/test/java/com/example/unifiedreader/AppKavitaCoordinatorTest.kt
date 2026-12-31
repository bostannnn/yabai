package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.kavita.KavitaSession
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class AppKavitaCoordinatorTest {
    @Test
    fun `saved sign-in needs an API key on connect and refresh but a new password replaces it`() {
        val saved = savedKavitaSession().copy(apiKey = " ", activeBaseUrl = "https://kavita.example")
        val store = FakeKavitaCredentialStore(saved)
        val coordinator = AppKavitaCoordinator(FakeKavitaCatalogSyncer(), store, RemoteSourceConnectivityPolicy())
        val form = RemoteSourceConnectionUiState(
            source = SourceType.KAVITA,
            displayName = " Home ",
            baseUrl = " https://kavita.example/ ",
            username = " reader ",
            password = " ",
        )
        val message = "Re-enter the Kavita password once to refresh the API key for covers and reading."

        assertTrue(coordinator.refreshedConnectionState(form).hasStoredSession)
        val connect = coordinator.prepareConnect(form) as SourceSyncPreparation.Invalid
        assertEquals(form.copy(message = message, isError = true), connect.connection)
        val refresh = coordinator.prepareRefresh(form) as SourceSyncPreparation.Invalid
        assertEquals(form.withStoredSession(saved).copy(message = message, isError = true), refresh.connection)

        val typed = form.copy(password = " new password ")
        val ready = coordinator.prepareConnect(typed) as SourceSyncPreparation.Ready
        assertEquals(
            KavitaCatalogSyncRequest(displayName = "Home", baseUrl = saved.baseUrl, username = "reader", password = typed.password),
            ready.request,
        )
        assertEquals(typed.copy(baseUrl = saved.baseUrl), ready.activeConnection)
        assertNull(ready.fallbackSession)
        assertEquals("Connected to Kavita. Tap Sync now to get your library.", ready.successConnectionMessage)
        assertEquals("Unable to connect to Kavita", ready.failurePrefix)
        assertEquals(saved, store.sessionFlow.value)
    }

    @Test
    fun `refresh uses saved Kavita credentials and addresses without applying draft edits`() {
        val saved = savedKavitaSession().copy(backupBaseUrl = "http://backup.example", activeBaseUrl = "https://old.example")
        val store = FakeKavitaCredentialStore(saved)
        val coordinator = AppKavitaCoordinator(FakeKavitaCatalogSyncer(), store, RemoteSourceConnectivityPolicy())
        val draft = RemoteSourceConnectionUiState(SourceType.KAVITA, username = "other", password = "draft")

        val ready = coordinator.prepareRefresh(draft) as SourceSyncPreparation.Ready

        assertEquals(
            KavitaCatalogSyncRequest(
                displayName = saved.displayName,
                baseUrl = saved.baseUrl,
                backupBaseUrl = saved.backupBaseUrl,
                activeBaseUrl = saved.activeBaseUrl,
                username = saved.username,
                accessToken = saved.accessToken,
                refreshToken = saved.refreshToken,
                apiKey = saved.apiKey,
            ),
            ready.request,
        )
        assertEquals(draft.withStoredSession(saved), ready.activeConnection)
        assertSame(saved, ready.fallbackSession)
        assertEquals("Kavita library synced. $HTTP_WARNING_MESSAGE", ready.successConnectionMessage)
        assertEquals("Unable to sync Kavita", ready.failurePrefix)
    }

    @Test
    fun `execute sync non-network failure does not mark source unavailable`() = runTest {
        val remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy()
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                failure = IllegalStateException("Sync rejected"),
            ),
            kavitaCredentialStore = FakeKavitaCredentialStore(),
            remoteSourceConnectivityPolicy = remoteSourceConnectivityPolicy,
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
                username = "reader",
                password = "secret",
                hasStoredSession = true,
            ),
        ) as SourceSyncPreparation.Ready

        val result = coordinator.executeSync(preparation, clearCoverState = {})

        assertTrue(result is SourceSyncExecutionResult.Failure)
        assertEquals(SourceConnectivityState.Online, remoteSourceConnectivityPolicy.reachabilityFor(SourceType.KAVITA))

        val failed = coordinator.executeConnect(preparation) as SourceConnectExecutionResult.Failure
        assertEquals(false, failed.connection.hasStoredSession)
    }

    @Test
    fun `execute fast sync skips cover reset when catalog is unchanged`() = runTest {
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                result = KavitaCatalogSyncResult(
                    libraryCount = 1,
                    itemCount = 1,
                    supportedFormatCounts = emptyMap(),
                ),
            ),
            kavitaCredentialStore = FakeKavitaCredentialStore(),
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
                username = "reader",
                password = "secret",
            ),
        ) as SourceSyncPreparation.Ready
        var coverResetCount = 0

        val result = coordinator.executeFastSync(
            preparation = preparation,
            clearCoverState = { coverResetCount += 1 },
        )

        assertTrue(result is SourceSyncExecutionResult.Success)
        assertEquals(0, coverResetCount)
        assertEquals(false, (result as SourceSyncExecutionResult.Success).hasCatalogChanges)
    }

    @Test
    fun `execute fast sync resets covers when catalog changed`() = runTest {
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                result = KavitaCatalogSyncResult(
                    libraryCount = 1,
                    itemCount = 1,
                    supportedFormatCounts = emptyMap(),
                    catalogChangedItemIds = setOf("kavita:item:99"),
                ),
            ),
            kavitaCredentialStore = FakeKavitaCredentialStore(),
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
                username = "reader",
                password = "secret",
            ),
        ) as SourceSyncPreparation.Ready
        var coverResetCount = 0

        val result = coordinator.executeFastSync(
            preparation = preparation,
            clearCoverState = { coverResetCount += 1 },
        )

        assertTrue(result is SourceSyncExecutionResult.Success)
        assertEquals(1, coverResetCount)
        assertEquals(true, (result as SourceSyncExecutionResult.Success).hasCatalogChanges)
    }

    @Test
    fun `sync on the saved sign-in keeps a pair renewed while it ran`() = runTest {
        val credentialStore = FakeKavitaCredentialStore(savedKavitaSession())
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                result = KavitaCatalogSyncResult(
                    libraryCount = 0,
                    itemCount = 0,
                    supportedFormatCounts = emptyMap(),
                    activeBaseUrl = "https://kavita.example",
                ),
            ),
            kavitaCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareRefresh(RemoteSourceConnectionUiState(SourceType.KAVITA)) as SourceSyncPreparation.Ready
        // The covers renew the pair while the sync runs.
        credentialStore.save(
            savedKavitaSession().copy(accessToken = "covers-access-token", refreshToken = "covers-refresh-token"),
        )

        val result = coordinator.executeFastSync(preparation, clearCoverState = {})

        assertTrue(result is SourceSyncExecutionResult.Success)
        assertEquals("covers-access-token", credentialStore.sessionFlow.value?.accessToken)
        assertEquals("covers-refresh-token", credentialStore.sessionFlow.value?.refreshToken)
        assertEquals("https://kavita.example", credentialStore.sessionFlow.value?.activeBaseUrl)
    }

    @Test
    fun `sync that renews and then fails keeps the renewed pair`() = runTest {
        val credentialStore = FakeKavitaCredentialStore(savedKavitaSession())
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                failure = IllegalStateException("Server error"),
                renewedSession = KavitaSession(
                    accessToken = "renewed-access-token",
                    refreshToken = "renewed-refresh-token",
                    apiKey = null,
                ),
            ),
            kavitaCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareRefresh(RemoteSourceConnectionUiState(SourceType.KAVITA)) as SourceSyncPreparation.Ready

        val result = coordinator.executeSync(preparation, clearCoverState = {})

        assertTrue(result is SourceSyncExecutionResult.Failure)
        val savedSession = credentialStore.sessionFlow.value
        assertEquals("renewed-access-token", savedSession?.accessToken)
        assertEquals("renewed-refresh-token", savedSession?.refreshToken)
        assertEquals("saved-api-key", savedSession?.apiKey)
    }

    @Test
    fun `password connect saves its own sign-in, not a renewal of the old one`() = runTest {
        val credentialStore = FakeKavitaCredentialStore(savedKavitaSession())
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                connectionResult = KavitaCatalogConnectionResult(
                    libraryCount = 0,
                    session = KavitaSession(accessToken = "login-access-token", refreshToken = "login-refresh-token", apiKey = "login-api-key"),
                ),
            ),
            kavitaCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
                username = "reader",
                password = "secret",
            ),
        ) as SourceSyncPreparation.Ready

        coordinator.executeConnect(preparation)

        assertEquals("login-access-token", credentialStore.sessionFlow.value?.accessToken)
        assertEquals("login-api-key", credentialStore.sessionFlow.value?.apiKey)
    }

    @Test
    fun `execute connect rethrows cancellation`() = runTest {
        val credentialStore = FakeKavitaCredentialStore()
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                failure = CancellationException("cancelled"),
            ),
            kavitaCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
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
        val credentialStore = FakeKavitaCredentialStore()
        val coordinator = AppKavitaCoordinator(
            kavitaCatalogSyncer = FakeKavitaCatalogSyncer(
                failure = CancellationException("cancelled"),
            ),
            kavitaCredentialStore = credentialStore,
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
        )
        val preparation = coordinator.prepareConnect(
            RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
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

private fun savedKavitaSession(): KavitaStoredSession = KavitaStoredSession(
    displayName = "Kavita",
    baseUrl = "https://kavita.example",
    username = "reader",
    accessToken = "saved-access-token",
    refreshToken = "saved-refresh-token",
    apiKey = "saved-api-key",
)
