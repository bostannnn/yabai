package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import java.io.IOException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RemoteSourceConnectivityStartupCoordinatorRaceTest {
    private val source = SourceType.KAVITA
    private val policy = RemoteSourceConnectivityPolicy()
    private val first = CompletableDeferred<RemoteSourceHealthCheckResult>()
    private val second = CompletableDeferred<RemoteSourceHealthCheckResult>()
    private val healthCheck = object : RemoteSourceHealthCheck {
        override val sourceType = source
        private val answers = listOf(first, second).iterator()

        override fun consumeStartupProbeBudget() = true
        override suspend fun check() = answers.next().await()
    }
    private val coordinator = RemoteSourceConnectivityStartupCoordinator(listOf(healthCheck), policy)

    @Test
    fun `cancelling startup restores an untracked source`() = runTest {
        val startup = launch { coordinator.checkConfiguredSources() }
        runCurrent()
        assertEquals(SourceConnectivityState.Checking, policy.reachabilityFor(source))

        startup.cancelAndJoin()

        assertNull(coordinator.currentStates()[source])
        assertNull(coordinator.sourceErrorsFlow.value[source])
    }

    @Test
    fun `cancellation from the check propagates and restores the previous error`() = runTest {
        val failure = IllegalStateException("Unauthorized")
        first.completeExceptionally(failure)
        coordinator.retrySource(source)
        // Awaiting a failed Deferred throws a copy with the caller's stack, so compare with what was shown.
        val shown = coordinator.sourceErrorsFlow.value[source]
        assertEquals(failure.message, shown?.message)
        val retry = launch { coordinator.retrySource(source) }
        runCurrent()
        assertNull(coordinator.sourceErrorsFlow.value[source])

        second.cancel(CancellationException("Check cancelled"))
        retry.join()

        assertTrue(retry.isCancelled)
        assertSame(shown, coordinator.sourceErrorsFlow.value[source])
        assertEquals(SourceConnectivityState.Unknown, policy.reachabilityFor(source))
    }

    @Test
    fun `cancelling an overlapping retry during its refusal delay restores the last stable state`() = runTest {
        policy.markUnavailable(source)
        val older = launch { coordinator.retrySource(source) }
        runCurrent()
        second.completeExceptionally(IOException("refused"))
        val retry = launch { coordinator.retrySource(source, askedByUser = true) }
        runCurrent()
        assertEquals(SourceConnectivityState.Checking, policy.reachabilityFor(source))

        retry.cancelAndJoin()
        assertEquals(SourceConnectivityState.Offline, policy.reachabilityFor(source))
        first.complete(RemoteSourceHealthCheckResult.Online)
        older.join()
        assertEquals(SourceConnectivityState.Offline, policy.reachabilityFor(source))
    }

    @Test
    fun `a late probe failure cannot take a manually synced server offline`() = runTest {
        val screen = launch { coordinator.checkForScreen(source) }
        runCurrent()
        assertEquals(SourceConnectivityState.Checking, policy.reachabilityFor(source))

        policy.markReachable(source)
        first.completeExceptionally(IOException("timeout"))
        screen.join()

        assertEquals(SourceConnectivityState.Online, policy.reachabilityFor(source))
        assertNull(coordinator.sourceErrorsFlow.value[source])
    }

    @Test
    fun `changing the stored account releases checking and allows a new screen probe`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val servers = RemoteSourceConnectivityStartupCoordinator(listOf(healthCheck), policy, fixture.sources)
        val old = launch { servers.checkForScreen(source) }
        runCurrent()
        val stored = checkNotNull(fixture.kavitaCredentials.sessionFlow.value)
        fixture.kavitaCredentials.save(stored.copy(username = "other"))
        runCurrent()
        assertNull(servers.currentStates()[source])

        val current = launch { servers.checkForScreen(source) }
        runCurrent()
        first.completeExceptionally(IllegalStateException("Unauthorized"))
        old.join()
        assertEquals(SourceConnectivityState.Checking, policy.reachabilityFor(source))
        assertNull(servers.sourceErrorsFlow.value[source])
        second.complete(RemoteSourceHealthCheckResult.Online)
        current.join()
        assertEquals(SourceConnectivityState.Online, policy.reachabilityFor(source))
    }

    @Test
    fun `a token renewal keeps the probe for the same server valid`() = runTest {
        val fixture = RemoteSourceTestFixture(this)
        val servers = RemoteSourceConnectivityStartupCoordinator(listOf(healthCheck), policy, fixture.sources)
        val retry = launch { servers.retrySource(source) }
        runCurrent()
        val stored = checkNotNull(fixture.kavitaCredentials.sessionFlow.value)
        fixture.kavitaCredentials.save(stored.copy(accessToken = "renewed"))
        runCurrent()
        first.complete(RemoteSourceHealthCheckResult.Online)
        retry.join()

        assertEquals(SourceConnectivityState.Online, policy.reachabilityFor(source))
    }

    @Test
    fun `an older success cannot overwrite a newer failure`() = runTest {
        val older = async { coordinator.retrySource(source) }
        runCurrent()
        second.completeExceptionally(IOException("timeout"))
        coordinator.retrySource(source)

        first.complete(RemoteSourceHealthCheckResult.Online)

        assertEquals(RemoteSourceConnectivityProbeResult.Online, older.await())
        assertEquals(SourceConnectivityState.Offline, policy.reachabilityFor(source))
    }

    @Test
    fun `checking another server does not supersede the first server`() = runTest {
        val grimmory = object : RemoteSourceHealthCheck {
            override val sourceType = SourceType.GRIMMORY
            override suspend fun check() = RemoteSourceHealthCheckResult.Online
        }
        val servers = RemoteSourceConnectivityStartupCoordinator(listOf(healthCheck, grimmory), policy)
        val kavita = launch { servers.retrySource(source) }
        runCurrent()
        servers.retrySource(SourceType.GRIMMORY)

        first.completeExceptionally(IOException("timeout"))
        kavita.join()

        assertEquals(SourceConnectivityState.Offline, policy.reachabilityFor(source))
        assertEquals(SourceConnectivityState.Online, policy.reachabilityFor(SourceType.GRIMMORY))
    }

    @Test
    fun `manual retry wins over a late screen check error`() = runTest {
        val screen = launch { coordinator.checkForScreen(source) }
        runCurrent()
        second.complete(RemoteSourceHealthCheckResult.Online)
        coordinator.retrySource(source, askedByUser = true)

        first.completeExceptionally(IllegalStateException("Unauthorized"))
        screen.join()

        assertEquals(SourceConnectivityState.Online, policy.reachabilityFor(source))
        assertNull(coordinator.sourceErrorsFlow.value[source])
    }

    @Test
    fun `cancelling the older check leaves the newer retry in charge`() = runTest {
        val older = launch { coordinator.checkForScreen(source) }
        runCurrent()
        val retry = launch { coordinator.retrySource(source, askedByUser = true) }
        runCurrent()

        older.cancelAndJoin()
        assertEquals(SourceConnectivityState.Checking, policy.reachabilityFor(source))
        second.complete(RemoteSourceHealthCheckResult.Online)
        retry.join()
        assertEquals(SourceConnectivityState.Online, policy.reachabilityFor(source))
    }
}
