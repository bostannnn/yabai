package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.JournalDao
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.isPendingUpload
import com.example.unifiedreader.core.model.isPendingUploadState
import com.example.unifiedreader.feature.reader.core.ReaderProgressPull
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.feature.settings.UploadRecord
import com.example.unifiedreader.feature.annotations.highlightReceipt
import io.ktor.http.HttpStatusCode
import javax.inject.Inject

// Shared catalog code clears after the Room commit. Recheck under the reader lock in case
// a page turn arrived since the removal set was built.
internal class OrbitCatalogPositions(
    private val reader: ReaderSessionStore,
    private val pull: ReaderProgressPull = reader.beginProgressPull(),
    private val positions: ReaderSessionProgressStoreAdapter = ReaderSessionProgressStoreAdapter(reader, pull),
) : CatalogProgressStore by positions, AutoCloseable {
    var moves: Map<String, ReadableItem> = emptyMap()

    override fun clearRemovedItem(itemId: String) {
        // Publication holds the upload lock. A position may already have settled during fetch.
        if (itemId in moves && reader.progressByItemIdFlow.value[itemId]?.syncState != SyncState.CLEAN) {
            pull.applyIfCurrent(itemId) { clearCarriedPosition(itemId) }
        } else {
            positions.clearRemovedItem(itemId)
        }
    }

    private fun clearCarriedPosition(itemId: String) {
        val old = reader.progressByItemIdFlow.value[itemId]
        val target = moves[itemId]?.let { reader.getProgress(it) }
        val carried = when (old?.syncState) {
            SyncState.LOCAL_ONLY, SyncState.SYNCING -> false
            SyncState.DIRTY -> target?.syncState == SyncState.DIRTY
            SyncState.FAILED -> target != null && target == old.copy(itemId = target.itemId, syncState = SyncState.DIRTY)
            else -> true
        }
        if (carried) reader.clearItem(itemId)
    }
    override fun close() = pull.close()
}

internal val SyncState.waitingForOrbit get() = isPendingUpload

// CLEAN rows without a receipt can predate the first upload. Give them the same choice
// as pending edits when the detail request confirms that the book is gone.
internal suspend fun BookOrbitJournalStore.removeGone(serverIds: Set<String>, confirmed: Set<String>) {
    val gone = snapshot().keys - serverIds
    if (gone.isNotEmpty()) write {
        gone.forEach { id ->
            rewriteOrbitRows(id) { state, unlinked, _ ->
                when {
                    state != SyncState.CLEAN.name -> state
                    !unlinked -> null
                    id in confirmed -> SyncState.DIRTY.name
                    else -> state
                }
            }
        }
    }
}

private fun JournalDao.rewriteOrbitRows(id: String, next: (String, Boolean, Any?) -> String?) {
    val events = getReadingEventsForItem(id).mapNotNull { row ->
        next(row.syncState, row.remoteEventId == null, row.toDomainOrNull())?.let { row.copy(syncState = it) }
    }
    val sessions = getReadingSessionsForItem(id).mapNotNull { row ->
        next(row.syncState, row.remoteSessionId == null, row.toDomainOrNull())?.let { row.copy(syncState = it) }
    }
    val entry = getJournalEntry(id)?.let { row ->
        val unlinked = row.remoteEntryId == null && row.remoteReviewNoteId == null
        next(row.syncState, unlinked, row.toDomainOrNull())?.let { row.copy(syncState = it) }
    }
    deleteItemJournal(id)
    insertReadingEvents(events)
    insertReadingSessions(sessions)
    if (entry != null) insertJournalEntry(entry)
}

private suspend fun BookOrbitJournalStore.resolveHighlights(
    owner: String, ids: List<String>, selected: Map<String, List<Any>>, keep: Boolean,
) = write {
    val dao = database.annotationDao()
    for (row in dao.forOwner(orbitSource.name, owner)) {
        val eligible = row.itemId in ids || row.highlightReceipt.unavailable
        if (eligible && row.waitingHighlight && row in selected[row.itemId].orEmpty()) {
            if (keep) dao.upsert(row.copy(syncState = SyncState.LOCAL_ONLY.name)) else dao.deleteById(row.id, owner)
        }
    }
}

class BookOrbitGoneUploads @Inject constructor(
    private val rows: BookOrbitJournalStore,
    private val reader: ReaderSessionStore,
    private val locks: JournalUploadLocks,
    private val store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
    private val catalog: BookOrbitCatalogSyncer,
) {
    // Use the same lock as publication and upload. Run a returning book's sync outside it.
    internal suspend fun resolve(expected: BookOrbitStoredSession, requested: List<UploadRecord>, keep: Boolean): Boolean {
        var refresh = false
        val changed = locks.withLock(orbitSource) {
            val current = store.sessionFlow.value ?: return@withLock true
            if (current.listOwner != expected.listOwner || !current.sameAccountAndServer(expected)) return@withLock true
            val selected = requested.groupBy({ it.itemId }, { it.revision })
            val ids = current.goneItems intersect selected.keys
            val eligible = ids.filter { keep || stillUnavailable(current, it) }
            val returned = ids - eligible.toSet()
            refresh = returned.isNotEmpty()
            if (refresh) store.updateIfCurrent(current) { it.copy(goneItems = it.goneItems - returned) }
            applyChoice(eligible, selected, keep)
            rows.resolveHighlights(current.listOwner, eligible, selected, keep)
            reader.pendingIds(rows).any { it in eligible } ||
                rows.annotations(current.listOwner).any {
                    val unresolved = it.itemId in eligible || it.highlightReceipt.unavailable && it.itemId in selected
                    it.waitingHighlight && unresolved
                }
        }
        if (refresh) catalog.sync(expected) {}
        return changed
    }

    private suspend fun stillUnavailable(session: BookOrbitStoredSession, id: String) = server.withSession(session) { api ->
        val book = id.substringAfterLast(':').toLong()
        try {
            requireOrbit(api.catalog.getBook(book).id == book)
            false
        } catch (failure: BookOrbitApiException) {
            if (failure.statusCode != HttpStatusCode.NotFound.value) throw failure
            failure.errorCode != "BOOK_MERGED"
        }
    }

    private suspend fun applyChoice(ids: List<String>, selected: Map<String, List<Any>>, keep: Boolean) {
        for (id in ids) {
            val position = reader.progressByItemIdFlow.value[id] ?: continue
            if (position.syncState.waitingForOrbit && position in selected.getValue(id)) {
                val local = if (keep) position.copy(syncState = SyncState.LOCAL_ONLY) else null
                reader.replaceProgressIfCurrent(position, local)
            }
        }
        reader.flushPendingWrites()
        rows.write {
            ids.forEach { id ->
                val shown = selected.getValue(id).toSet()
                rewriteOrbitRows(id) { state, _, record ->
                    when {
                        !state.isPendingUploadState -> state
                        record !in shown -> state
                        keep -> SyncState.LOCAL_ONLY.name
                        else -> null
                    }
                }
            }
        }
    }
}
