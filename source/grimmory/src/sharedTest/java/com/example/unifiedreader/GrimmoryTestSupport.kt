package com.example.unifiedreader

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class FakeGrimmoryCatalogSyncer(
    private val connectionResult: GrimmoryCatalogConnectionResult = GrimmoryCatalogConnectionResult(
        libraryCount = 0,
    ),
    private val result: GrimmoryCatalogSyncResult = GrimmoryCatalogSyncResult(
        libraryCount = 0,
        itemCount = 0,
        supportedFormatCounts = emptyMap(),
    ),
    private val failure: Throwable? = null,
    // Holds each sync until completed, as a slow server would.
    private val syncGate: CompletableDeferred<Unit>? = null,
) : GrimmoryCatalogSyncer {
    var lastRequest: GrimmoryCatalogSyncRequest? = null
    var lastConnectRequest: GrimmoryCatalogSyncRequest? = null
    var lastSyncRequest: GrimmoryCatalogSyncRequest? = null
    var syncCount = 0

    override suspend fun connect(
        request: GrimmoryCatalogSyncRequest,
    ): GrimmoryCatalogConnectionResult {
        lastRequest = request
        lastConnectRequest = request
        failure?.let { throw it }
        return connectionResult
    }

    override suspend fun sync(
        request: GrimmoryCatalogSyncRequest,
        onProgress: (GrimmorySyncProgress) -> Unit,
    ): GrimmoryCatalogSyncResult {
        lastRequest = request
        lastSyncRequest = request
        syncCount += 1
        syncGate?.await()
        failure?.let { throw it }
        return result
    }

    var refreshCount = 0

    override suspend fun refresh(
        request: GrimmoryCatalogSyncRequest,
        onProgress: (GrimmorySyncProgress) -> Unit,
    ): GrimmoryCatalogSyncResult {
        lastRequest = request
        refreshCount += 1
        failure?.let { throw it }
        return result
    }
}

class FakeGrimmoryCredentialStore(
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
