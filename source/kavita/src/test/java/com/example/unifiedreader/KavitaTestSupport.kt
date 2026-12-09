package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.data.kavita.KavitaSession
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class FakeKavitaCatalogSyncer(
    private val connectionResult: KavitaCatalogConnectionResult = KavitaCatalogConnectionResult(
        libraryCount = 0,
    ),
    private val result: KavitaCatalogSyncResult = KavitaCatalogSyncResult(
        libraryCount = 0,
        itemCount = 0,
        supportedFormatCounts = emptyMap(),
    ),
    private val failure: Throwable? = null,
    // A pair each run renews before it returns or fails.
    private val renewedSession: KavitaSession? = null,
) : KavitaCatalogSyncer {
    var lastConnectRequest: KavitaCatalogSyncRequest? = null
    var lastSyncRequest: KavitaCatalogSyncRequest? = null
    var lastFastSyncRequest: KavitaCatalogSyncRequest? = null

    override suspend fun connect(
        request: KavitaCatalogSyncRequest,
        onSessionRenewed: suspend (KavitaSession) -> Unit,
    ): KavitaCatalogConnectionResult {
        lastConnectRequest = request
        renewedSession?.let { session -> onSessionRenewed(session) }
        failure?.let { throw it }
        return connectionResult
    }

    override suspend fun sync(
        request: KavitaCatalogSyncRequest,
        onProgress: (KavitaSyncProgress) -> Unit,
        onSessionRenewed: suspend (KavitaSession) -> Unit,
    ): KavitaCatalogSyncResult {
        lastSyncRequest = request
        renewedSession?.let { session -> onSessionRenewed(session) }
        failure?.let { throw it }
        return result
    }

    override suspend fun fastSync(
        request: KavitaCatalogSyncRequest,
        onProgress: (KavitaSyncProgress) -> Unit,
        onSessionRenewed: suspend (KavitaSession) -> Unit,
    ): KavitaCatalogSyncResult {
        lastFastSyncRequest = request
        renewedSession?.let { session -> onSessionRenewed(session) }
        failure?.let { throw it }
        return result
    }
}

class FakeKavitaCredentialStore(
    initialSession: KavitaStoredSession? = null,
) : KavitaCredentialStore {
    private val sessionState = MutableStateFlow(initialSession)

    override val sessionFlow: StateFlow<KavitaStoredSession?> = sessionState

    override suspend fun save(
        session: KavitaStoredSession,
    ) {
        sessionState.value = session
    }

    override suspend fun clear() {
        sessionState.value = null
    }
}

internal fun sampleItem(
    id: String = "sample-item",
    title: String = "Sample Item",
    format: FormatType,
    description: String? = null,
    isLocalImport: Boolean = false,
): ReadableItem = ReadableItem(
    id = id,
    sourceType = if (isLocalImport) SourceType.LOCAL else SourceType.KAVITA,
    libraryId = if (isLocalImport) {
        "local-imports"
    } else {
        SourceType.KAVITA.remoteLibraryId("k-comics")
    },
    remoteId = if (isLocalImport) null else id,
    isLocalImport = isLocalImport,
    title = title,
    format = format,
    description = description,
    coverUrl = null,
)
