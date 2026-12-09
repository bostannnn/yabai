package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType

interface RemoteSourceHealthCheck {
    val sourceType: SourceType

    fun consumeStartupProbeBudget(): Boolean = false

    suspend fun check(): RemoteSourceHealthCheckResult
}

sealed interface RemoteSourceHealthCheckResult {
    data object NotConfigured : RemoteSourceHealthCheckResult
    data object Online : RemoteSourceHealthCheckResult
}

sealed interface RemoteSourceConnectivityProbeResult {
    data object NoHealthCheck : RemoteSourceConnectivityProbeResult
    data object NotConfigured : RemoteSourceConnectivityProbeResult
    data object Online : RemoteSourceConnectivityProbeResult
    data class Offline(
        val throwable: Throwable,
    ) : RemoteSourceConnectivityProbeResult
    data class Failed(
        val throwable: Throwable,
    ) : RemoteSourceConnectivityProbeResult
}
