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
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

// One for the app: the ViewModel and the download controller share its source errors.
@Singleton
class RemoteSourceConnectivityStartupCoordinator @Inject constructor(
    private val healthChecks: List<@JvmSuppressWildcards RemoteSourceHealthCheck>,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
) {
    private val sourceErrors = MutableStateFlow<Map<SourceType, Throwable>>(emptyMap())
    val sourceErrorsFlow: StateFlow<Map<SourceType, Throwable>> = sourceErrors.asStateFlow()
    private var checkedConfiguredSources = false
    private val askedForScreen = ConcurrentHashMap.newKeySet<SourceType>()
    private val active = mutableMapOf<SourceType, Probe>()

    // Identity is the generation. Overlapping checks inherit the last stable state, never Checking.
    private class Probe(val previous: SourceConnectivityState, val error: Throwable?)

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
    ): RemoteSourceConnectivityProbeResult {
        val context = currentCoroutineContext()
        context.ensureActive()
        val source = healthCheck.sourceType
        val probe = beginCheck(source)
        try {
            val result = checkedNoSoonerThan(failureShownAfterMillis) { healthCheck.check() }
            return synchronized(active) {
                context.ensureActive()
                finishCheck(source, result, publish = active.remove(source, probe))
            }
        } catch (cancelled: CancellationException) {
            cancelCheck(source, probe)
            throw cancelled
        }
    }

    private fun beginCheck(source: SourceType): Probe = synchronized(active) {
        val state = remoteSourceConnectivityPolicy.reachabilityFor(source)
        val probe = if (state == SourceConnectivityState.Checking) {
            val prior = active[source]
            Probe(prior?.previous ?: SourceConnectivityState.Unknown, prior?.error)
        } else {
            Probe(state, sourceErrors.value[source])
        }
        active[source] = probe
        remoteSourceConnectivityPolicy.markChecking(source)
        sourceErrors.update { current -> current - source }
        probe
    }

    private fun cancelCheck(source: SourceType, probe: Probe) {
        synchronized(active) {
            if (!active.remove(source, probe)) return
            if (remoteSourceConnectivityPolicy.reachabilityFor(source) != SourceConnectivityState.Checking) return
            probe.error?.let { error -> sourceErrors.update { it + (source to error) } }
            when (probe.previous) {
                SourceConnectivityState.Online -> remoteSourceConnectivityPolicy.markReachable(source)
                SourceConnectivityState.Offline -> remoteSourceConnectivityPolicy.markUnavailable(source)
                else -> remoteSourceConnectivityPolicy.clear(source)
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
                        if (publish) remoteSourceConnectivityPolicy.clear(source)
                        RemoteSourceConnectivityProbeResult.NotConfigured
                    }
                    RemoteSourceHealthCheckResult.Online -> {
                        if (publish) remoteSourceConnectivityPolicy.markReachable(source)
                        RemoteSourceConnectivityProbeResult.Online
                    }
                }
            },
            onFailure = { throwable ->
                if (throwable.isRemoteServerAddressRetryableFailure()) {
                    if (publish) remoteSourceConnectivityPolicy.markUnavailable(source)
                    RemoteSourceConnectivityProbeResult.Offline(throwable)
                } else {
                    if (publish) {
                        sourceErrors.update { current -> current + (source to throwable) }
                        remoteSourceConnectivityPolicy.clear(source)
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
