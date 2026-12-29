package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.includesLibrary
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.toCatalogEntry
import com.example.unifiedreader.data.bookorbit.toLibrary
import com.example.unifiedreader.feature.library.LibraryBrowsePreferencesStore
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerializationException

data class BookOrbitConnection(val session: BookOrbitStoredSession, val libraries: List<Library>)

data class BookOrbitSyncResult(val connection: BookOrbitConnection, val outcome: RemoteCatalogSyncOutcome<Unit>)

interface BookOrbitCatalogSyncer {
    suspend fun connect(request: BookOrbitStoredSession): BookOrbitConnection
    suspend fun sync(request: BookOrbitStoredSession, onProgress: (SourceSyncProgress) -> Unit): BookOrbitSyncResult
}

class BookOrbitCatalogSyncService internal constructor(
    private val server: BookOrbitServer,
    private val store: BookOrbitCredentialStore,
    private val writer: RemoteCatalogWriter,
    private val reader: ReaderSessionStore?,
    private val selection: suspend () -> LibraryFilterState,
) : BookOrbitCatalogSyncer {
    @Inject constructor(
        server: BookOrbitServer,
        store: BookOrbitCredentialStore,
        writer: RemoteCatalogWriter,
        reader: ReaderSessionStore,
        preferences: LibraryBrowsePreferencesStore,
    ) : this(server, store, writer, reader, {
        LibraryFilterState(libraries = preferences.syncLibraryIds(SourceType.BOOKORBIT))
    })

    override suspend fun connect(request: BookOrbitStoredSession): BookOrbitConnection = withContext(Dispatchers.IO) {
        runWithServerAddressFailover(request.baseUrl, request.backupBaseUrl, request.activeBaseUrl) { address ->
            val api = server.api(address, request)
            server.inspect(api, request.withActiveBaseUrl(address)) { verified ->
                BookOrbitConnection(verified, api.catalog.getLibraries().map { it.toLibrary() })
            }
        }.value
    }

    override suspend fun sync(
        request: BookOrbitStoredSession,
        onProgress: (SourceSyncProgress) -> Unit,
    ): BookOrbitSyncResult = reader?.progressStoreForPull().use { progress ->
        val filters = selection()
        onProgress(SourceSyncProgress("Getting the book list", null))
        val (connection, fetch, serverIds) = withContext(Dispatchers.Default) {
            server.withSession(request) { api ->
                server.inspect(api, request) { verified ->
                    // Remember a server update even if a later page can no longer be decoded.
                    store.updateIfCurrent(request) { current ->
                        current.copy(
                            canDownload = verified.canDownload, serverVersion = verified.serverVersion,
                        )
                    }
                    fetchCatalog(api, verified, filters)
                }
            }
        }
        onProgress(SourceSyncProgress("Saving the library", null))
        withContext(Dispatchers.Default) {
            check(store.sessionFlow.value?.sameAccountAndServer(request) == true && selection().libraries == filters.libraries) {
                "The BookOrbit connection or library selection changed."
            }
            currentCoroutineContext().ensureActive()
            val outcome = finalizeRemoteCatalogSync<BookOrbitCatalogEntry, Unit>(
                sourceType = SourceType.BOOKORBIT,
                fetch = fetch,
                remoteCatalogWriter = writer,
                progressSyncStore = progress,
                nowEpochMillis = System.currentTimeMillis(),
                onProgress = { _, _ -> },
                savingMessage = "Saving the library",
                applyingProgressMessage = "Saving reading progress",
                itemOf = BookOrbitCatalogEntry::item,
                progressOf = BookOrbitCatalogEntry::progress,
                missingRemoteClearsLocal = { it.readStatus?.status == BookOrbitStatus.UNREAD.value },
                writeOnlyChanges = true,
                progressRemovals = { removed -> vanishedBooks(removed, serverIds) },
            ) { RemoteCatalogProgressPushResult(session = null, failures = emptyList()) }
            BookOrbitSyncResult(connection, outcome)
        }
    }

    // A book hidden on an earlier sync may now have disappeared, even with no visible row changes.
    private fun vanishedBooks(removed: Set<String>, serverIds: Set<String>): Set<String> = buildSet {
        removed.filterNotTo(this, serverIds::contains)
        val store = reader ?: return@buildSet
        fun vanished(id: String) = id !in serverIds && remoteItemSourceType(id) == SourceType.BOOKORBIT
        store.progressByItemIdFlow.value.keys.filterTo(this, ::vanished)
        store.sessionByItemIdFlow.value.keys.filterTo(this, ::vanished)
    }

    private data class Catalog(
        val connection: BookOrbitConnection,
        val visible: RemoteCatalogFetch<BookOrbitCatalogEntry>,
        val serverIds: Set<String>,
    )

    private suspend fun fetchCatalog(
        api: BookOrbitApi,
        session: BookOrbitStoredSession,
        filters: LibraryFilterState,
    ): Catalog {
        val available = api.catalog.getLibraries().map { it.toLibrary() }
        val known = available.mapTo(mutableSetOf()) { it.remoteId }
        val libraries = available.filter { filters.includesLibrary(it.id) }
        if (filters.libraries.isNotEmpty() && libraries.isEmpty()) {
            throw BookOrbitMessage(INCOMPLETE_SYNC)
        }
        val selected = libraries.mapTo(mutableSetOf()) { it.remoteId }
        // Query all pages before filtering. The server's total includes other libraries and unsupported files.
        val seen = mutableSetOf<String>()
        val entries = api.catalog.getAllBooks().mapNotNull { book ->
            val id = book.id?.let { SourceType.BOOKORBIT.remoteItemId(it.toString()) }
            if (id == null || !seen.add(id) || book.libraryId?.toString() !in known) {
                throw SerializationException("Incomplete BookOrbit book list.")
            }
            if (book.libraryId.toString() in selected) book.toCatalogEntry(api.media::thumbnailUrl) else null
        }
        return Catalog(BookOrbitConnection(session, available), RemoteCatalogFetch(libraries, entries), seen)
    }
}
