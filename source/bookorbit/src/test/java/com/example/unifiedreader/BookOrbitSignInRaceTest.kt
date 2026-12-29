package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import java.net.ConnectException
import java.util.UUID
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitSignInRaceTest {
    private val prefs = ApplicationProvider.getApplicationContext<Context>()
        .credentialPreferences("orbit-race-${System.nanoTime()}")
    private val cipher = object : GrimmoryCredentialCipher {
        override fun encrypt(value: String) = value.reversed()
        override fun decrypt(value: String) = value.reversed()
    }
    private fun reopen() = SharedPreferencesBookOrbitCredentialStore(prefs, cipher)
    private val store = reopen()
    private val primary = SourceType.BOOKORBIT.profile.serverUrlExample
    private val backup = SourceType.KAVITA.profile.serverUrlExample
    private val form = RemoteSourceConnectionUiState(
        SourceType.BOOKORBIT, baseUrl = primary, backupBaseUrl = backup, password = UUID.randomUUID().toString(),
    )
    private val initial = BookOrbitStoredSession("", primary, backup, backup, form.password)
    private val started = CompletableDeferred<Unit>()
    private val finish = CompletableDeferred<Unit>()
    private val syncer = object : BookOrbitCatalogSyncer {
        override suspend fun connect(request: BookOrbitStoredSession): BookOrbitConnection {
            if (request.accessToken == form.password) {
                started.complete(Unit)
                finish.await()
            }
            return BookOrbitConnection(request.withActiveBaseUrl(request.activeBaseUrl ?: primary), emptyList())
        }

        override suspend fun sync(request: BookOrbitStoredSession, onProgress: (SourceSyncProgress) -> Unit) =
            error("Unexpected sync")
    }
    private val coordinator = AppBookOrbitCoordinator(syncer, store, RemoteSourceConnectivityPolicy())

    private fun prepare(input: RemoteSourceConnectionUiState) =
        coordinator.prepareConnect(input) as BookOrbitReady

    @Test
    fun laterSignInWinsAtTheSameAddresses() = runTest {
        val first = async { coordinator.executeConnect(prepare(form)) }
        started.await()
        val second = form.copy(password = UUID.randomUUID().toString())
        assertTrue(coordinator.executeConnect(prepare(second)) is SourceConnectExecutionResult.Success)
        val revision = store.addressRevision
        finish.complete(Unit)
        assertTrue(first.await() is SourceConnectExecutionResult.Failure)
        assertTrue(reopen().sessionFlow.value?.accessToken == second.password)
        assertEquals(primary, store.sessionFlow.value?.activeBaseUrl)
        assertEquals(revision, store.addressRevision)
    }

    @Test
    fun clearInvalidatesEvenAnOutstandingFirstSignIn() = runTest {
        val first = async { coordinator.executeConnect(prepare(form)) }
        started.await()
        store.clear()
        finish.complete(Unit)
        assertTrue(first.await() is SourceConnectExecutionResult.Failure)
        assertNull(store.sessionFlow.value)
        assertNull(reopen().sessionFlow.value)
    }

    @Test
    fun clearedSavedKeyCannotBeRestoredByReconnect() = runTest {
        store.save(initial)
        val reconnect = async { coordinator.executeConnect(prepare(form.copy(password = ""))) }
        started.await()
        store.clear()
        finish.complete(Unit)
        assertTrue(reconnect.await() is SourceConnectExecutionResult.Failure)
        assertNull(reopen().sessionFlow.value)
    }

    @Test
    fun reconnectCannotUndoANetworkReset() = runTest {
        store.save(initial)
        val ready = prepare(form.copy(password = ""))
        val reconnect = async { coordinator.executeConnect(ready) }
        started.await()
        val before = store.addressRevision
        SourceSessionServerAddressPreference(store) { it.copy(activeBaseUrl = null) }.preferPrimaryAddresses()
        finish.complete(Unit)
        assertTrue(reconnect.await() is SourceConnectExecutionResult.Success)
        assertEquals(before + 1, store.addressRevision)
        val saved = checkNotNull(reopen().sessionFlow.value)
        assertNull(saved.activeBaseUrl)
        assertTrue(saved.accessToken == form.password)
    }

    private suspend fun failOver(original: BookOrbitStoredSession) {
        runWithStoredSessionAddressFailover(store, original, { it }) { address, _ ->
            if (address == primary) throw ConnectException()
            started.complete(Unit)
            finish.await()
        }
    }

    @Test
    fun resetWhileAlreadyOnPrimaryInvalidatesPendingFailover() = runTest {
        val original = initial.copy(activeBaseUrl = null)
        store.save(original)
        val revision = store.addressRevision
        val pending = async { failOver(original) }
        started.await()
        SourceSessionServerAddressPreference(store) { it.copy(activeBaseUrl = null) }.preferPrimaryAddresses()
        finish.complete(Unit)
        pending.await()
        assertEquals(revision + 1, store.addressRevision)
        assertEquals(original, reopen().sessionFlow.value)
    }

    @Test
    fun oldFailoverCannotSwitchTheAddressOfAReplacementKey() = runTest {
        val original = initial.copy(activeBaseUrl = primary)
        store.save(original)
        val revision = store.addressRevision
        val pending = async { failOver(original) }
        started.await()
        val replacement = original.copy(accessToken = UUID.randomUUID().toString())
        store.save(replacement)
        finish.complete(Unit)
        pending.await()
        assertEquals(revision, store.addressRevision)
        assertEquals(replacement, reopen().sessionFlow.value)
    }
}
