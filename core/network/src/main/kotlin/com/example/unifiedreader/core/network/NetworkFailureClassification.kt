package com.example.unifiedreader.core.network

import java.io.IOException

fun Throwable.isRetryableNetworkFailure(): Boolean = generateSequence(this) { error ->
    error.cause
}.any { error ->
    error is IOException ||
        error::class.simpleName in setOf(
            "ConnectTimeoutException",
            "HttpRequestTimeoutException",
            "SocketTimeoutException",
            "UnresolvedAddressException",
        )
}

/** A server rejected the current credentials. Sources still own renewal before this reaches the UI. */
interface RemoteAuthorizationFailure

fun Throwable.isRemoteAuthorizationFailure(): Boolean =
    generateSequence(this) { it.cause }.any { it is RemoteAuthorizationFailure }
