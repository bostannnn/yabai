package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotation
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotationsApi
import com.example.unifiedreader.feature.annotations.HighlightProjection
import com.example.unifiedreader.feature.annotations.HighlightState
import com.example.unifiedreader.feature.annotations.highlightReceipt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

/** Entry points run under JournalUploadLocks, shared with sign-in and catalogue publication.
 * Full sync adds one or more pages per hub status, one check per book missing linked IDs,
 * one list per upload book, mutations and a read after each restore. Catalogue reconciliation
 * separately checks distinct missing unsent books not already checked for reading. */
internal class OrbitHighlightSync(
    private val database: UnifiedReaderDatabase,
    private val queue: BookOrbitQueue,
) {
    private val edits = BookOrbitListEdits(database, queue)
    private val dao get() = database.annotationDao()

    suspend fun full(items: List<ReadableItem>) {
        val session = checkNotNull(queue.session)
        if (session.librarySync.needsChoice || session.queueHeld) return
        claim(session)
        val selected = items.filter { session.acceptsHighlight(it) }
        val hub = queue.run(session) { api ->
            val active = api.annotations.hub(trashed = false)
            val deleted = api.annotations.hub(trashed = true)
            val pull = OrbitHighlightPull(session.listOwner, selected, active, deleted)
            val local = withContext(Dispatchers.IO) { dao.forOwner(orbitSource.name, session.listOwner) }
            val seen = (active + deleted).mapTo(hashSetOf()) { it.id.toString() }
            val checks = OrbitHighlightChecks()
            checks.confirm(api.annotations, selected, local, seen)
            edits.write(session) { pull.apply(dao, checks) }
            pull
        }
        try {
            flush(selected, hub)
        } catch (failure: BookOrbitMessage) {
            if (failure.text != READ_ONLY_KEY) throw failure
        }
    }

    private suspend fun claim(session: BookOrbitStoredSession) {
        edits.write(session) { dao.claim(orbitSource.name, session.listOwner) }
    }

    suspend fun open(item: ReadableItem): Map<String, HighlightProjection> {
        val session = checkNotNull(queue.session)
        if (!session.acceptsHighlight(item) || session.queueHeld) return emptyMap()
        claim(session)
        return queue.run(session, replay = false) { api ->
            queue.forBook(item) {
                val remote = api.annotations.bookHighlights(item)
                edits.write(session) { OrbitHighlightPull(session.listOwner, listOf(item), remote, null).apply(dao) }
                val rows = pending(session, listOf(item))
                if (!session.readOnlyKey && rows.isNotEmpty()) send(api.annotations, item, rows, remote, null)
                api.annotations.projections(item, remote)
            }
        }
    }

    suspend fun flush(items: List<ReadableItem>, hub: OrbitHighlightPull? = null) {
        val session = checkNotNull(queue.session)
        if (!queue.mayWrite()) return
        val selected = items.filter { session.acceptsHighlight(it) }
        val pending = pending(session, selected).filterNot { it.id in hub?.deferred.orEmpty() }.groupBy { it.itemId }
        val failures = OrbitFailures(queue)
        if (pending.isNotEmpty()) queue.run(session, replay = false) { api ->
            for (item in selected) {
                val rows = pending[item.id] ?: continue
                failures.attempt(item) {
                    val remote = api.annotations.bookHighlights(item)
                    send(api.annotations, item, rows, remote, hub?.trash)
                }
            }
        }
        failures.problem()?.let { throw it }
    }

    private suspend fun pending(session: BookOrbitStoredSession, items: List<ReadableItem>) = withContext(Dispatchers.IO) {
        val ids = items.mapTo(hashSetOf()) { it.id }
        dao.waiting(orbitSource.name, session.listOwner).first().filter {
            val eligible = it.itemId in ids && !it.highlightReceipt.unavailable
            eligible && (it.remoteId != null || !it.cfi.isNullOrBlank())
        }
    }

    private suspend fun send(
        api: BookOrbitAnnotationsApi, item: ReadableItem, rows: List<AnnotationEntity>,
        remote: List<BookOrbitAnnotation>, trash: List<BookOrbitAnnotation>?,
    ) {
        val uploader = OrbitHighlightWrites(edits, api, item)
        val linked = withContext(Dispatchers.IO) {
            dao.forOwner(orbitSource.name, checkNotNull(queue.session).listOwner, item.id)
                .mapNotNullTo(hashSetOf()) { it.remoteId }
        }
        val available = remote.filterNot { it.id.toString() in linked }
        val uncertain = rows.any { it.syncState == HighlightState.Creating }
        val deleted = if (uncertain) trash ?: api.hub(trashed = true) else emptyList()
        val candidates = deleted.filter { it.bookId == item.bookId && it.id.toString() !in linked }
        for (row in rows) uploader.send(row, if (row.remoteId == null) available else remote, candidates)
    }
}

private fun BookOrbitStoredSession.acceptsHighlight(item: ReadableItem) =
    item.sourceType == orbitSource && item.format == FormatType.EPUB && selected(item.libraryId) && canUpload(item)
