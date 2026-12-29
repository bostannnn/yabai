package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.toCatalogEntry
import com.example.unifiedreader.data.bookorbit.toLibrary
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.SerializationException

data class BookOrbitConnection(val session: BookOrbitStoredSession, val libraries: List<Library>)

sealed interface BookOrbitSyncResult {
    data object ChooseLibraries : BookOrbitSyncResult
    data class Synced(val connection: BookOrbitConnection, val outcome: RemoteCatalogSyncOutcome<Unit>) : BookOrbitSyncResult
}

interface BookOrbitCatalogSyncer {
    suspend fun showSeries(libraryId: String, grouped: Boolean) = Unit
    suspend fun connect(request: BookOrbitStoredSession): BookOrbitConnection
    suspend fun sync(request: BookOrbitStoredSession, onProgress: (SourceSyncProgress) -> Unit): BookOrbitSyncResult
}

@javax.inject.Singleton
class BookOrbitCatalogSyncService @Inject constructor(
    private val server: BookOrbitServer,
    private val store: BookOrbitCredentialStore,
    private val writer: RemoteCatalogWriter,
    private val reader: ReaderSessionStore?,
    private val reading: BookOrbitProgressSyncService? = null,
) : BookOrbitCatalogSyncer {
    private val catalogLock = Mutex()

    override suspend fun showSeries(libraryId: String, grouped: Boolean) {
        val expected = checkNotNull(store.sessionFlow.value)
        withContext(Dispatchers.IO) {
            catalogLock.withLock {
                val current = checkNotNull(store.sessionFlow.value)
                check(current.sameAccountAndServer(expected))
                val choice = current.librarySync
                require(libraryId in choice.ids && libraryId in choice.seriesDefaults)
                if (choice.showsSeries(libraryId) == grouped) return@withLock
                // Leaving Settings must not cancel the save between Room and the server preference.
                withContext(NonCancellable) {
                    writer.regroupLibrary(SourceType.BOOKORBIT, libraryId, grouped)
                    try {
                        store.updateIfCurrent(current) { saved ->
                            val overrides = saved.librarySync.seriesOverrides + (libraryId to grouped)
                            saved.copy(librarySync = saved.librarySync.copy(seriesOverrides = overrides))
                        }
                    } catch (failure: Exception) {
                        writer.regroupLibrary(SourceType.BOOKORBIT, libraryId, choice.showsSeries(libraryId))
                        throw failure
                    }
                }
            }
        }
    }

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
    ): BookOrbitSyncResult = catalogLock.withLock {
        val current = checkNotNull(store.sessionFlow.value)
        check(current.sameAccountAndServer(request))
        if (current.librarySync.needsChoice) return BookOrbitSyncResult.ChooseLibraries
        syncConfirmed(current, onProgress)
    }

    private suspend fun syncConfirmed(
        request: BookOrbitStoredSession,
        onProgress: (SourceSyncProgress) -> Unit,
    ): BookOrbitSyncResult = reader?.progressStoreForPull().use { progress ->
        onProgress(SourceSyncProgress("Getting the book list", null))
        val (connection, fetch, serverIds) = withContext(Dispatchers.Default) {
            server.withSession(request) { api ->
                server.inspect(api, request) { verified ->
                    if (!request.sameInstance(verified)) throw BookOrbitMessage(INCOMPLETE_SYNC)
                    // Remember a server update even if a later page can no longer be decoded.
                    store.updateIfCurrent(request) { current ->
                        current.copy(
                            canDownload = verified.canDownload, serverVersion = verified.serverVersion,
                            features = verified.features,
                            heldVersion = current.heldVersion?.takeIf { it == verified.serverVersion },
                            instanceId = verified.instanceId ?: current.instanceId,
                        )
                    }
                    fetchCatalog(api, verified)
                }
            }
        }
        onProgress(SourceSyncProgress("Saving the library", null))
        withContext(Dispatchers.Default) {
            val current = checkNotNull(store.sessionFlow.value)
            check(current.sameAccountAndServer(request) && current.librarySync == request.librarySync) {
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
                // Card status.updatedAt is not the file position's edit time.
                progressOf = { null },
                writeOnlyChanges = true,
                progressRemovals = { removed -> vanishedBooks(removed, serverIds) },
            ) { RemoteCatalogProgressPushResult(session = null, failures = emptyList()) }
            if (reading == null) {
                fetch.entries.forEach { progress?.acceptOrbitPosition(it.item, it.readStatus, null, it.progress?.percent) }
            } else {
                reading.afterCatalog(current, fetch.entries, serverIds)
            }
            store.updateIfCurrent(current) { saved ->
                saved.copy(librarySync = saved.librarySync.copy(
                    lastSyncedAt = System.currentTimeMillis(),
                    seriesDefaults = connection.session.librarySync.seriesDefaults,
                    comicLibraries = connection.session.librarySync.comicLibraries,
                ))
            }
            BookOrbitSyncResult.Synced(connection.copy(session = checkNotNull(store.sessionFlow.value)), outcome)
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
    ): Catalog {
        val available = api.catalog.getLibraries().map { it.toLibrary() }
        val known = available.mapTo(mutableSetOf()) { it.remoteId }
        val libraries = available.filter { it.id in session.librarySync.ids }
        if (libraries.isEmpty()) {
            throw BookOrbitMessage(INCOMPLETE_SYNC)
        }
        val selected = libraries.mapTo(mutableSetOf()) { it.remoteId }
        // Query all pages before filtering. The server's total includes other libraries and unsupported files.
        val seen = mutableSetOf<String>()
        val books = api.catalog.getAllBooks()
        val aliases = session.mergedBooks.entries.associate { (old, target) -> target to SourceType.BOOKORBIT.remoteItemId(old.toString()) }
        val entries = books.mapNotNull { book ->
            val id = book.id?.let { SourceType.BOOKORBIT.remoteItemId(it.toString()) }
            if (id == null || !seen.add(id) || book.libraryId?.toString() !in known) {
                throw SerializationException("Incomplete BookOrbit book list.")
            }
            if (book.libraryId.toString() !in selected) return@mapNotNull null
            val card = book.toCatalogEntry(api.media::thumbnailUrl) ?: return@mapNotNull null
            // Keep the existing local key (and all pending rows) when a merge changes the remote key.
            val localId = aliases[book.id] ?: return@mapNotNull card
            card.copy(item = card.item.copy(id = localId), progress = card.progress?.copy(itemId = localId))
        }
        requireOrbit(entries.distinctBy { it.item.id }.size == entries.size)
        aliases.forEach { (target, localId) ->
            if (SourceType.BOOKORBIT.remoteItemId(target.toString()) in seen) seen.add(localId)
        }
        val choice = session.librarySync.withContent(libraries, entries)
        return Catalog(
            BookOrbitConnection(session.copy(librarySync = choice), available.map { it.withContent(choice) }),
            RemoteCatalogFetch(libraries.map { it.withContent(choice) }, api.withSeries(entries, choice)),
            seen,
        )
    }
}
