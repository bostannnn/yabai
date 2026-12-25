package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.jvm.JvmSuppressWildcards
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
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
        remoteSourceConnectivityPolicy.markChecking(healthCheck.sourceType)
        sourceErrors.update { current -> current - healthCheck.sourceType }
        return checkedNoSoonerThan(failureShownAfterMillis) { healthCheck.check() }.fold(
            onSuccess = { checked ->
                when (checked) {
                    RemoteSourceHealthCheckResult.NotConfigured -> {
                        remoteSourceConnectivityPolicy.clear(healthCheck.sourceType)
                        RemoteSourceConnectivityProbeResult.NotConfigured
                    }
                    RemoteSourceHealthCheckResult.Online -> {
                        remoteSourceConnectivityPolicy.markReachable(healthCheck.sourceType)
                        RemoteSourceConnectivityProbeResult.Online
                    }
                }
            },
            onFailure = { throwable ->
                if (throwable.isRemoteServerAddressRetryableFailure()) {
                    remoteSourceConnectivityPolicy.markUnavailable(healthCheck.sourceType)
                    RemoteSourceConnectivityProbeResult.Offline(throwable)
                } else {
                    remoteSourceConnectivityPolicy.clear(healthCheck.sourceType)
                    sourceErrors.update { current -> current + (healthCheck.sourceType to throwable) }
                    RemoteSourceConnectivityProbeResult.Failed(throwable)
                }
            },
        )
    }

    private suspend fun <T> checkedNoSoonerThan(failureMillis: Long, check: suspend () -> T): Result<T> = coroutineScope {
        val shown = launch { delay(failureMillis) }
        runSuspendCatching { check() }.also { checked -> if (checked.isFailure) shown.join() else shown.cancel() }
    }

    fun currentStates(): Map<SourceType, SourceConnectivityState> =
        remoteSourceConnectivityPolicy.reachabilityFlow.value
}

private const val CheckingShownMillis = 600L
