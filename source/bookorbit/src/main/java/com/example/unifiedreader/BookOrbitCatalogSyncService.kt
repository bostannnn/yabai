package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.core.model.runSuspendCatching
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
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.SerializationException

data class BookOrbitConnection(
    val session: BookOrbitStoredSession, val libraries: List<Library>, val writable: Boolean = false,
)

sealed interface BookOrbitSyncResult {
    data object ChooseLibraries : BookOrbitSyncResult
    data class Synced(val connection: BookOrbitConnection, val outcome: RemoteCatalogSyncOutcome<Unit>) : BookOrbitSyncResult
}

interface BookOrbitCatalogSyncer {
    suspend fun publish(next: BookOrbitStoredSession, current: () -> Boolean, save: suspend () -> Unit) = save()
    suspend fun showSeries(libraryId: String, grouped: Boolean) = Unit
    suspend fun connect(request: BookOrbitStoredSession): BookOrbitConnection
    suspend fun sync(request: BookOrbitStoredSession, onProgress: (SourceSyncProgress) -> Unit): BookOrbitSyncResult
    val refresh: suspend (BookOrbitStoredSession, (SourceSyncProgress) -> Unit) -> BookOrbitSyncResult
        get() = { _, _ -> throw BookOrbitMessage(SYNC_REQUIRED) }
}

@javax.inject.Singleton
class BookOrbitCatalogSyncService @Inject constructor(
    private val server: BookOrbitServer,
    private val store: BookOrbitCredentialStore,
    private val writer: RemoteCatalogWriter,
    private val reader: ReaderSessionStore?,
    private val reading: BookOrbitProgressSyncService? = null,
    private val caches: BookOrbitInstanceCaches? = null,
    private val shelves: BookOrbitShelfStore? = null,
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
                    runSuspendCatching {
                        store.updateIfCurrent(current) { saved ->
                            val overrides = saved.librarySync.seriesOverrides + (libraryId to grouped)
                            saved.copy(librarySync = saved.librarySync.copy(seriesOverrides = overrides))
                        }
                    }.onFailure { failure ->
                        if (failure is Exception) {
                            writer.regroupLibrary(SourceType.BOOKORBIT, libraryId, choice.showsSeries(libraryId))
                        }
                    }.getOrThrow()
                }
            }
        }
    }

    override suspend fun publish(next: BookOrbitStoredSession, current: () -> Boolean, save: suspend () -> Unit) {
        catalogLock.withLock {
            val previous = store.sessionFlow.value
            try {
                suspend fun saveOwner() {
                    save()
                    if (previous != null && !previous.sameOwner(next)) withContext(NonCancellable) {
                        // Keep the last catalog until confirmed sync, but IDs can recur under the new owner.
                        writer.clearSourceStatuses(SourceType.BOOKORBIT)
                    }
                }
                suspend fun publishReading() = if (reading == null) saveOwner() else reading.publish(next, current, ::saveOwner)
                if (shelves == null) publishReading() else shelves.publish(previous, next, ::publishReading)
            } finally {
                if (previous != null && previous.pageCacheIdentity != next.pageCacheIdentity &&
                    store.sessionFlow.value?.pageCacheIdentity == next.pageCacheIdentity
                ) caches?.discard(previous)
            }
        }
    }

    override suspend fun connect(request: BookOrbitStoredSession): BookOrbitConnection = withContext(Dispatchers.IO) {
        runWithServerAddressFailover(request.baseUrl, request.backupBaseUrl, request.activeBaseUrl) { address ->
            val api = server.api(address, request)
            server.inspect(api, request.withActiveBaseUrl(address)) { verified ->
                val libraries = api.catalog.getLibraries()
                BookOrbitConnection(verified.withThresholds(libraries), libraries.map { it.toLibrary() }, libraries.confirmsWriteAccess())
            }
        }.value
    }

    override val refresh = OrbitLightRefresh(server, store, writer, reading).locked(catalogLock)

    override suspend fun sync(
        request: BookOrbitStoredSession,
        onProgress: (SourceSyncProgress) -> Unit,
    ): BookOrbitSyncResult = catalogLock.withLock {
        val current = checkNotNull(store.sessionFlow.value)
        check(current.sameAccountAndServer(request))
        val requested = current.requestedLibraries
        val choice = requested?.let { current.librarySync.copy(ids = it, confirmed = true) } ?: current.librarySync
        if (choice.needsChoice) {
            server.verifyAccess(current)
            return BookOrbitSyncResult.ChooseLibraries
        }
        try {
            reader?.isHydratedFlow?.first { it }
            withContext(OrbitSyncRun()) { syncConfirmed(current.copy(librarySync = choice), onProgress) }
        } finally {
            if (requested != null) withContext(NonCancellable) {
                store.updateIfCurrent(current) { saved ->
                    if (saved.requestedLibraries == requested) saved.copy(requestedLibraries = null) else saved
                }
            }
        }
    }

    private suspend fun syncConfirmed(
        request: BookOrbitStoredSession,
        onProgress: (SourceSyncProgress) -> Unit,
    ): BookOrbitSyncResult = reader?.let { OrbitCatalogPositions(it) }.use { progress ->
        onProgress(SourceSyncProgress("Getting the book list", null))
        val generation = reading?.wanted?.generation ?: 0L
        val catalog = withContext(Dispatchers.Default) {
            server.withInspection(request) { api, verified ->
                store.rememberAccess(request, verified)
                fetchCatalog(api, verified)
            }
        }
        onProgress(SourceSyncProgress("Saving the library", null))
        withContext(Dispatchers.Default) {
            val current = currentSession(request)
            val outcome = saveCatalog(current, catalog, generation, progress)
            store.finishFullPull(current, catalog.cards, catalog.plan?.pending.orEmpty(), outcome.supportedFormatCounts)
            BookOrbitSyncResult.Synced(catalog.connection.copy(session = checkNotNull(store.sessionFlow.value)), outcome)
        }
    }

    private suspend fun currentSession(request: BookOrbitStoredSession): BookOrbitStoredSession {
        val savedSession = checkNotNull(store.sessionFlow.value)
        val current = savedSession.copy(librarySync = request.librarySync)
        check(current.sameAccountAndServer(request) && current.requestedLibraries == request.requestedLibraries) {
            "The BookOrbit connection or library selection changed."
        }
        currentCoroutineContext().ensureActive()
        return current
    }

    private suspend fun saveCatalog(
        current: BookOrbitStoredSession,
        catalog: Catalog,
        generation: Long,
        progress: OrbitCatalogPositions?,
    ): RemoteCatalogSyncOutcome<Unit> {
        val plan = catalog.plan
        val old = if (plan?.pending.isNullOrEmpty()) emptyMap()
            else writer.getItemsForSourceType(SourceType.BOOKORBIT).associateBy { it.id }
        val retained = plan?.retained.orEmpty()
        val keep = catalog.serverIds + retained
        progress?.moves = plan?.moves.orEmpty()
        val fetch = catalog.preservePending(current, old, keep)
        suspend fun writeCatalog() = finalizeRemoteCatalogSync<BookOrbitCatalogEntry, Unit>(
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
        ) { RemoteCatalogProgressPushResult(session = null, failures = emptyList()) }
        // A later reading pull can fail after Room has already changed libraries.
        var committed = false
        suspend fun commit() = withContext(NonCancellable) {
            writeCatalog().also {
                store.updateIfCurrent(current) { saved ->
                    saved.copy(
                        librarySync = catalog.connection.session.librarySync,
                        cardRevisions = if (saved.librarySync.ids == current.librarySync.ids) saved.cardRevisions else emptyMap(),
                        changeMarks = saved.changeMarks?.takeIf { saved.librarySync.ids == current.librarySync.ids },
                        finishThresholds = catalog.connection.session.finishThresholds,
                        goneItems = plan?.let { it.removed intersect (it.pending + it.pendingMarks) }.orEmpty(),
                    )
                }
                committed = true
            }
        }
        return try {
            if (reading == null) {
                commit().also {
                    fetch.entries.forEach { progress?.acceptOrbitPosition(it.item, it.readStatus, null, it.progress?.percent) }
                }
            } else {
                val changes = OrbitCatalogChanges(catalog.cards, old, keep, checkNotNull(plan), generation)
                reading.afterCatalog(current, changes, ::commit)
            }
        } finally {
            // A failed journal pull must not block collections after a successful catalog commit.
            if (committed && shelves != null) runSuspendCatching {
                currentCoroutineContext().ensureActive()
                shelves.refreshShelves(checkNotNull(store.sessionFlow.value), force = true)
            }
        }
    }

    private fun Catalog.preservePending(
        current: BookOrbitStoredSession, old: Map<String, ReadableItem>, keep: Set<String>,
    ): RemoteCatalogFetch<BookOrbitCatalogEntry> {
        val entries = visible.entries + plan?.retained.orEmpty().mapNotNull { id ->
            old[id]?.takeIf { it.libraryId in current.librarySync.ids }?.let {
                BookOrbitCatalogEntry(it, null, null, null, null)
            }
        }
        return visible.copy(entries = entries).withProgressRemovals {
            vanishedBooks(it, keep, plan?.moves.orEmpty().keys)
        }
    }

    // A book hidden on an earlier sync may now have disappeared, even with no visible row changes.
    private fun vanishedBooks(removed: Set<String>, serverIds: Set<String>, moved: Set<String>): Set<String> = buildSet {
        removed.filterNotTo(this, serverIds::contains)
        val store = reader ?: return@buildSet
        fun vanished(id: String) = id !in serverIds && remoteItemSourceType(id) == SourceType.BOOKORBIT
        store.progressByItemIdFlow.value.keys.filterTo(this, ::vanished)
        store.sessionByItemIdFlow.value.keys.filterTo(this, ::vanished)
        val positions = store.progressByItemIdFlow.value
        removeAll { id -> id !in moved && positions[id]?.syncState?.let { it != SyncState.CLEAN } == true }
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
        val remote = api.catalog.getLibraries()
        if (remote.confirmsWriteAccess() && session.readOnlyKey) {
            store.updateIfCurrent(session) { it.copy(readOnlyKey = false) }
        }
        val available = remote.map { it.toLibrary() }
        val known = available.mapTo(mutableSetOf()) { it.remoteId }
        val libraries = available.filter { it.id in session.librarySync.ids }
        if (libraries.isEmpty()) throw BookOrbitMessage(INCOMPLETE_SYNC)
        // Query all pages before filtering. The server's total includes other libraries and unsupported files.
        val seen = mutableSetOf<String>()
        val incomplete = mutableSetOf<String>()
        val books = api.catalog.getAllBooks()
        currentCoroutineContext()[OrbitSyncRun]?.times?.include(books)
        val cards = books.mapNotNull { book ->
            val id = book.id?.let { SourceType.BOOKORBIT.remoteItemId(it.toString()) }
            if (id == null || !seen.add(id) || book.libraryId?.toString() !in known) {
                throw SerializationException("Incomplete BookOrbit book list.")
            }
            if (book.primaryFile?.format == null) incomplete += id
            book.toCatalogEntry(api.media::thumbnailUrl)
        }
        val entries = cards.filter { it.item.libraryId in session.librarySync.ids }
        // Preserve the full stored row, including its grouping and description. Never use a
        // synthetic card for progress reconciliation or to infer that a primary file changed.
        val previous = if (incomplete.isEmpty()) emptyList() else {
            writer.getStoredSourceCatalog(SourceType.BOOKORBIT)?.items.orEmpty()
                .filter { it.id in incomplete && it.libraryId in session.librarySync.ids }
                .mapNotNull { it.toDomainOrNull() }.map { BookOrbitCatalogEntry(it, null, null, null, null) }
        }
        val choice = session.librarySync.withContent(libraries, entries + previous)
        return Catalog(
            BookOrbitConnection(session.withThresholds(remote).copy(librarySync = choice), available.map { it.withContent(choice) }),
            RemoteCatalogFetch(
                libraries.map { it.withContent(choice) }, api.withSeries(entries, choice) + previous, entries.orbitStatuses(),
            ),
            seen, cards, reading?.plan(api, seen, cards, session),
        )
    }
}
