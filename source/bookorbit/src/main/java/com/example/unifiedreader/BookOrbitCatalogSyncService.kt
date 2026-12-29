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
    suspend fun publish(next: BookOrbitStoredSession, current: () -> Boolean, save: suspend () -> Unit) = save()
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

    override suspend fun publish(next: BookOrbitStoredSession, current: () -> Boolean, save: suspend () -> Unit) {
        catalogLock.withLock {
            if (reading == null) save() else reading.publish(next, current, save)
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
        val catalog = withContext(Dispatchers.Default) {
            server.withSession(request) { api ->
                server.inspect(api, request) { verified ->
                    if (!request.sameOwner(verified)) throw BookOrbitMessage(INCOMPLETE_SYNC)
                    // Remember a server update even if a later page can no longer be decoded.
                    store.updateIfCurrent(request) { current ->
                        current.copy(
                            canDownload = verified.canDownload, serverVersion = verified.serverVersion,
                            features = verified.features,
                            heldVersion = current.heldVersion?.takeIf { it == verified.serverVersion },
                            userId = verified.userId,
                            instanceId = verified.instanceId ?: current.instanceId,
                        )
                    }
                    fetchCatalog(api, verified)
                }
            }
        }
        val (connection, visible, serverIds, cards, plan) = catalog
        onProgress(SourceSyncProgress("Saving the library", null))
        withContext(Dispatchers.Default) {
            val current = checkNotNull(store.sessionFlow.value)
            check(current.sameAccountAndServer(request) && current.librarySync == request.librarySync) {
                "The BookOrbit connection or library selection changed."
            }
            currentCoroutineContext().ensureActive()
            val old = if (plan?.pending.isNullOrEmpty()) emptyMap()
                else writer.getItemsForSourceType(SourceType.BOOKORBIT).associateBy { it.id }
            val retained = plan?.retained.orEmpty()
            val fetch = visible.copy(entries = visible.entries + retained.mapNotNull { id ->
                old[id]?.takeIf { it.libraryId in current.librarySync.ids }?.let {
                    BookOrbitCatalogEntry(it, null, null, null, null)
                }
            })
            val keep = serverIds + retained
            suspend fun commit() = finalizeRemoteCatalogSync<BookOrbitCatalogEntry, Unit>(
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
                progressRemovals = { removed -> vanishedBooks(removed, keep) },
            ) { RemoteCatalogProgressPushResult(session = null, failures = emptyList()) }
            val outcome = if (reading == null) {
                commit().also {
                    fetch.entries.forEach { progress?.acceptOrbitPosition(it.item, it.readStatus, null, it.progress?.percent) }
                }
            } else {
                val sync = checkNotNull(plan)
                reading.afterCatalog(current, cards, old, keep, sync, ::commit)
            }
            val revisions = cards.filter { it.item.libraryId in current.librarySync.ids || it.item.id in plan?.pending.orEmpty() }
                .associate { it.item.bookId to it.revision() }
            store.updateIfCurrent(current) { saved ->
                saved.copy(cardRevisions = revisions, librarySync = saved.librarySync.copy(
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
        val cards: List<BookOrbitCatalogEntry>,
        val plan: OrbitPlan?,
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
        // Query all pages before filtering. The server's total includes other libraries and unsupported files.
        val seen = mutableSetOf<String>()
        val books = api.catalog.getAllBooks()
        val cards = books.mapNotNull { book ->
            val id = book.id?.let { SourceType.BOOKORBIT.remoteItemId(it.toString()) }
            if (id == null || !seen.add(id) || book.libraryId?.toString() !in known) {
                throw SerializationException("Incomplete BookOrbit book list.")
            }
            book.toCatalogEntry(api.media::thumbnailUrl)
        }
        val entries = cards.filter { it.item.libraryId in session.librarySync.ids }
        val choice = session.librarySync.withContent(libraries, entries)
        return Catalog(
            BookOrbitConnection(session.copy(librarySync = choice), available.map { it.withContent(choice) }),
            RemoteCatalogFetch(libraries.map { it.withContent(choice) }, api.withSeries(entries, choice)),
            seen, cards, reading?.plan(api, seen, cards),
        )
    }
}
