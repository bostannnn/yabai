package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteLibraryId
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class FakeStumpCatalogSyncer(
    private val connectionResult: StumpCatalogConnectionResult = StumpCatalogConnectionResult(
        libraryCount = 0,
    ),
    private val result: StumpCatalogSyncResult = StumpCatalogSyncResult(
        libraryCount = 0,
        itemCount = 0,
        supportedFormatCounts = emptyMap(),
    ),
    private val failure: Throwable? = null,
) : StumpCatalogSyncer {
    var lastConnectRequest: StumpCatalogSyncRequest? = null
    var lastSyncRequest: StumpCatalogSyncRequest? = null

    override suspend fun connect(
        request: StumpCatalogSyncRequest,
    ): StumpCatalogConnectionResult {
        lastConnectRequest = request
        failure?.let { throw it }
        return connectionResult
    }

    override suspend fun sync(
        request: StumpCatalogSyncRequest,
        onProgress: (StumpSyncProgress) -> Unit,
    ): StumpCatalogSyncResult {
        lastSyncRequest = request
        failure?.let { throw it }
        return result
    }
}

class FakeStumpCredentialStore(
    initialSession: StumpStoredSession? = null,
) : StumpCredentialStore {
    private val sessionState = MutableStateFlow(initialSession)

    override val sessionFlow: StateFlow<StumpStoredSession?> = sessionState

    override suspend fun save(
        session: StumpStoredSession,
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
