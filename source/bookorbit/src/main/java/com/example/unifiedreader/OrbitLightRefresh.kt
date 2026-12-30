package com.example.unifiedreader

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.toLibrary
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Called under the same catalogue lock as full sync, sign-in publication and regrouping. */
internal class OrbitLightRefresh(
    private val server: BookOrbitServer,
    private val store: BookOrbitCredentialStore,
    private val writer: RemoteCatalogWriter,
    reading: BookOrbitProgressSyncService?,
) {
    private val reading = reading?.lightReading()
    private val indexes = (store as? OrbitIndexOwner)?.index

    fun locked(
        lock: Mutex,
        full: suspend (BookOrbitStoredSession, (SourceSyncProgress) -> Unit) -> BookOrbitSyncResult,
    ): suspend (BookOrbitStoredSession, (SourceSyncProgress) -> Unit) -> BookOrbitSyncResult = { request, onProgress ->
        lock.withLock { refresh(request, onProgress, full) }
    }

    private suspend fun refresh(
        request: BookOrbitStoredSession,
        onProgress: (SourceSyncProgress) -> Unit,
        full: suspend (BookOrbitStoredSession, (SourceSyncProgress) -> Unit) -> BookOrbitSyncResult,
    ): BookOrbitSyncResult = withContext(Dispatchers.IO) {
        val session = checkNotNull(store.sessionFlow.value)
        check(session.sameAccountAndServer(request))
        val index = indexes?.read(session)
        when {
            session.librarySync.needsChoice || session.requestedLibraries != null -> BookOrbitSyncResult.ChooseLibraries
            session.changeMarks == null || index == null -> {
                // Older installations need a full baseline. Never turn this automatic visit
                // into a delivery attempt while the device still holds unsent work.
                if (!reading?.pending(session).isNullOrEmpty()) {
                    throw BookOrbitMessage("Changes are waiting. Use Sync in Settings to finish updating the library.")
                }
                withContext(OrbitSyncRun()) { full(session, onProgress) }
            }
            else -> {
                onProgress(SourceSyncProgress("Checking for new books and reading", null))
                // Pin discovery, series and every detail to this verified endpoint. Never replay a
                // partly saved refresh through another address on a network error.
                val api = server.api(session.activeBaseUrl ?: session.baseUrl, session)
                server.inspect(api, session, light = true) { verified ->
                    val connection = discover(api, session, verified)
                    refreshSelected(api, connection, index)
                }
            }
        }
    }

    private suspend fun refreshSelected(
        api: BookOrbitApi, connection: BookOrbitConnection, index: OrbitCardIndex,
    ): BookOrbitSyncResult {
        val session = connection.session
        val known = connection.libraries.mapNotNullTo(hashSetOf()) { it.remoteId?.toLongOrNull() }
        val pages = api.lightPages(session, known, index)
        val catalog = OrbitLightCatalog(writer, pages)
        val pending = if (pages.changed.isEmpty() && pages.historyOnly.isEmpty()) emptySet()
            else reading?.pending(session).orEmpty()
        val cards = catalog.prepare(api, session, pending)
        checkNotNull(store.sessionFlow.value).checkSelection(session)
        val outcome = catalog.save(session)
        val finished = mutableSetOf<Long>()
        val result = runSuspendCatching {
            val eligible = cards.filterNot { it.item.id in pending }
            if (!session.queueHeld && eligible.isNotEmpty()) reading?.reconcile(api, session, eligible, finished)
        }
        currentCoroutineContext().ensureActive()
        val next = index.afterPull(pages, finished, result.isSuccess)
        store.updateIfCurrent(session) { saved ->
            saved.checkSelection(session)
            checkNotNull(indexes).save(next)
            if (result.isFailure) saved.copy(cardRevisions = next.revisions) else saved.copy(
                cardRevisions = next.revisions,
                changeMarks = pages.marks.copy(formats = outcome.supportedFormatCounts),
                librarySync = saved.librarySync.copy(lastSyncedAt = System.currentTimeMillis()),
            )
        }
        result.getOrThrow()
        val saved = checkNotNull(store.sessionFlow.value)
        saved.checkSelection(session)
        return BookOrbitSyncResult.Synced(connection.copy(session = saved), outcome)
    }

    private suspend fun discover(
        api: BookOrbitApi, expected: BookOrbitStoredSession, verified: BookOrbitStoredSession,
    ): BookOrbitConnection {
        if (expected.verifiedAddressHash != verified.verifiedAddressHash) {
            store.rememberAccess(expected, verified)
        }
        check(expected.sameAccountAndServer(verified) && expected.sameOwner(verified))
        val libraries = api.catalog.getLibraries()
        val available = libraries.map { it.toLibrary().withContent(expected.librarySync) }
        val writable = libraries.confirmsWriteAccess()
        store.updateIfCurrent(expected) { saved ->
            saved.checkSelection(expected)
            saved.withThresholds(libraries).copy(canDownload = verified.canDownload, readOnlyKey = saved.readOnlyKey && !writable)
        }
        val current = checkNotNull(store.sessionFlow.value)
        current.checkSelection(expected)
        check(current.verifiedAddressHash == (current.activeBaseUrl ?: current.baseUrl).sha256Hex())
        return BookOrbitConnection(current, available, writable)
    }
}

private fun BookOrbitStoredSession.checkSelection(expected: BookOrbitStoredSession) {
    check(sameAccountAndServer(expected) && indexOwner == expected.indexOwner && requestedLibraries == null)
    check(activeBaseUrl == expected.activeBaseUrl)
}
