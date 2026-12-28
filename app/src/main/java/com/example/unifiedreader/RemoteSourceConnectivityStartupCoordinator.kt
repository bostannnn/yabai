package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import java.util.concurrent.ConcurrentHashMap
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.jvm.JvmSuppressWildcards
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

// One for the app: the ViewModel and the download controller share its source errors.
@Singleton
class RemoteSourceConnectivityStartupCoordinator @Inject constructor(
    private val healthChecks: List<@JvmSuppressWildcards RemoteSourceHealthCheck>,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    private val sources: Map<SourceType, @JvmSuppressWildcards RemoteSource> = emptyMap(),
) {
    private val sourceErrors = MutableStateFlow<Map<SourceType, Throwable>>(emptyMap())
    val sourceErrorsFlow: StateFlow<Map<SourceType, Throwable>> = sourceErrors.asStateFlow()
    private var checkedConfiguredSources = false
    private val askedForScreen = ConcurrentHashMap.newKeySet<SourceType>()
    private val active = mutableMapOf<SourceType, Probe>()

    // Identity is the generation. Overlapping checks inherit the last stable state, never Checking.
    private class Probe(val previous: SourceConnectivityState, val error: Throwable?, val server: Server?)

    // A check can itself renew tokens or switch the active address.
    private data class Server(val addresses: List<String>, val username: String)

    private fun StoredSourceSession.server() = Server(configuredBaseUrlCandidates(), username)

    suspend fun checkConfiguredSources() = coroutineScope {
        if (checkedConfiguredSources) return@coroutineScope
        checkedConfiguredSources = true
        healthChecks.mapNotNull { healthCheck ->
            if (!healthCheck.consumeStartupProbeBudget()) return@mapNotNull null
            async {
                checkSource(healthCheck)
            }
        }.awaitAll()
    }

    /**
     * Something on the screen needs the server, such as a cover that isn't stored yet, and nobody has talked to it since
     * the app started. The app asks no server at its start, so this is the first question, and it is asked once.
     */
    suspend fun checkForScreen(sourceType: SourceType) {
        if (remoteSourceConnectivityPolicy.reachabilityFor(sourceType) != SourceConnectivityState.Unknown) return
        if (askedForScreen.add(sourceType)) retrySource(sourceType)
    }

    /** [askedByUser]: a server that refuses at once still shows as being checked for a moment, or the tap seems to do nothing. */
    suspend fun retrySource(
        sourceType: SourceType,
        askedByUser: Boolean = false,
    ): RemoteSourceConnectivityProbeResult =
        healthChecks.firstOrNull { check -> check.sourceType == sourceType }
            ?.let { healthCheck -> checkSource(healthCheck, if (askedByUser) CheckingShownMillis else 0L) }
            ?: RemoteSourceConnectivityProbeResult.NoHealthCheck

    private suspend fun checkSource(
        healthCheck: RemoteSourceHealthCheck,
        failureShownAfterMillis: Long = 0L,
    ): RemoteSourceConnectivityProbeResult = coroutineScope {
        val context = currentCoroutineContext()
        context.ensureActive()
        val source = healthCheck.sourceType
        val probe = beginCheck(source)
        val changes = sources[source]?.sessionFlow?.let { sessions ->
            launch {
                sessions.first { it?.server() != probe.server }
                synchronized(active) { releaseProbe(source, probe, serverChanged = true) }
            }
        }
        try {
            val result = checkedNoSoonerThan(failureShownAfterMillis) { healthCheck.check() }
            synchronized(active) {
                context.ensureActive()
                finishCheck(source, result, publish = releaseProbe(source, probe))
            }
        } catch (cancelled: CancellationException) {
            cancelCheck(source, probe)
            throw cancelled
        } finally {
            changes?.cancel()
        }
    }

    private fun beginCheck(source: SourceType): Probe = synchronized(active) {
        val state = remoteSourceConnectivityPolicy.reachabilityFor(source)
        val server = sources[source]?.sessionFlow?.value?.server()
        val probe = if (state == SourceConnectivityState.Checking) {
            val prior = active[source]?.takeIf { it.server == server }
            Probe(prior?.previous ?: SourceConnectivityState.Unknown, prior?.error, server)
        } else {
            Probe(state, sourceErrors.value[source], server)
        }
        active[source] = probe
        remoteSourceConnectivityPolicy.markChecking(source)
        sourceErrors.update { current -> current - source }
        probe
    }

    // Called under the active lock. Completion can race the session collector, so also check its current value.
    private fun releaseProbe(
        source: SourceType,
        probe: Probe,
        serverChanged: Boolean = sources[source]?.sessionFlow?.value?.server() != probe.server,
    ): Boolean {
        if (!active.remove(source, probe)) return false
        if (serverChanged) {
            askedForScreen.remove(source)
            remoteSourceConnectivityPolicy.finishChecking(source, SourceConnectivityState.Unknown)
        }
        return !serverChanged
    }

    private fun cancelCheck(source: SourceType, probe: Probe) {
        synchronized(active) {
            if (releaseProbe(source, probe) && remoteSourceConnectivityPolicy.finishChecking(source, probe.previous)) {
                probe.error?.let { error -> sourceErrors.update { it + (source to error) } }
            }
        }
    }

    private fun finishCheck(
        source: SourceType,
        result: Result<RemoteSourceHealthCheckResult>,
        publish: Boolean,
    ): RemoteSourceConnectivityProbeResult =
        result.fold(
            onSuccess = { checked ->
                when (checked) {
                    RemoteSourceHealthCheckResult.NotConfigured -> {
                        if (publish) remoteSourceConnectivityPolicy.finishChecking(source, SourceConnectivityState.Unknown)
                        RemoteSourceConnectivityProbeResult.NotConfigured
                    }
                    RemoteSourceHealthCheckResult.Online -> {
                        if (publish) remoteSourceConnectivityPolicy.finishChecking(source, SourceConnectivityState.Online)
                        RemoteSourceConnectivityProbeResult.Online
                    }
                }
            },
            onFailure = { throwable ->
                if (throwable.isRemoteServerAddressRetryableFailure()) {
                    if (publish) remoteSourceConnectivityPolicy.finishChecking(source, SourceConnectivityState.Offline)
                    RemoteSourceConnectivityProbeResult.Offline(throwable)
                } else {
                    if (publish && remoteSourceConnectivityPolicy.finishChecking(source, SourceConnectivityState.Unknown)) {
                        sourceErrors.update { current -> current + (source to throwable) }
                    }
                    RemoteSourceConnectivityProbeResult.Failed(throwable)
                }
            },
        )

    private suspend fun <T> checkedNoSoonerThan(failureMillis: Long, check: suspend () -> T): Result<T> = coroutineScope {
        val shown = launch { delay(failureMillis) }
        runSuspendCatching { check() }.also { checked -> if (checked.isFailure) shown.join() else shown.cancel() }
    }

    fun currentStates(): Map<SourceType, SourceConnectivityState> =
        remoteSourceConnectivityPolicy.reachabilityFlow.value
}

private const val CheckingShownMillis = 600L
