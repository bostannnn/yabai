package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.AnnotationDao
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotation
import com.example.unifiedreader.feature.annotations.HighlightState
import com.example.unifiedreader.feature.annotations.HighlightReceipt
import com.example.unifiedreader.feature.annotations.highlightReceipt

/** Both hub streams must validate before a single missing id means anything. */
internal class OrbitHighlightPull(
    private val owner: String,
    items: List<ReadableItem>,
    private val active: List<BookOrbitAnnotation>,
    val trash: List<BookOrbitAnnotation>?,
) {
    val deferred = mutableSetOf<String>()
    private val books = items.associateBy { it.bookId }
    private val visible = items.associateBy { it.id }

    private fun localRows(dao: AnnotationDao): List<AnnotationEntity> {
        // The target may be opened before catalogue reconciliation moves the old book.
        val targets = active.mapNotNull { remote ->
            val target = books[remote.bookId] ?: return@mapNotNull null
            if (remote.epubMark()) remote.id.toString() to target else null
        }.toMap()
        val onlyBook = if (targets.isEmpty()) visible.keys.singleOrNull() else null
        return dao.forOwner(orbitSource.name, owner, onlyBook).mapNotNull { row ->
            val target = targets[row.remoteId] ?: visible[row.itemId] ?: return@mapNotNull null
            when {
                row.itemId != target.id -> row.movedTo(target).also(dao::upsert)
                row.libraryId != target.libraryId -> row.copy(libraryId = target.libraryId).also(dao::upsert)
                else -> row
            }
        }
    }

    fun apply(dao: AnnotationDao, checks: OrbitHighlightChecks = OrbitHighlightChecks()) {
        val local = localRows(dao).map { it.bindLegacy(dao) }
        val linked = local.filter { it.remoteId != null }.associateBy { it.remoteId }
        val unsent = local.filter { it.remoteId == null && it.waitingHighlight }.groupBy { it.itemId }
        val seen = importActive(dao, linked, unsent)
        if (trash == null) {
            hideMissing(dao, linked.values, seen)
        } else {
            reconcileMissing(dao, linked.values, seen, checks)
            reconcileCreates(dao, local, linked.keys)
        }
    }

    private fun importActive(
        dao: AnnotationDao, linked: Map<String?, AnnotationEntity>, unsent: Map<String, List<AnnotationEntity>>,
    ): Set<String> {
        val seen = hashSetOf<String>()
        for (remote in active) {
            val id = checkNotNull(remote.id).toString()
            requireOrbit(seen.add(id))
            val item = books[remote.bookId]?.takeIf { remote.epubMark() } ?: continue
            val row = linked[id]
            // Reserve matching IDs for adoption. Only the book list supplies a full version.
            val matching = row == null && unsent[item.id].orEmpty().any { remote.sameRange(it) }
            if (!matching) applyActive(dao, item, row, remote)
        }
        return seen
    }

    private fun applyActive(
        dao: AnnotationDao, item: ReadableItem, row: AnnotationEntity?, remote: BookOrbitAnnotation,
    ) {
        if (row == null || row.syncState == SyncState.CLEAN.name) {
            val next = remote.asHighlight(item, owner, row, hub = trash != null)
            if (next != row) dao.upsert(next)
        } else if (row.waitingHighlight && row.highlightReceipt.unavailable) {
            dao.upsert(row.availability(false))
        }
    }

    // Remember evidence from both streams even when the queue cannot write. The later
    // active-only book GET may already omit a row that was present in the hub.
    private fun reconcileCreates(dao: AnnotationDao, local: List<AnnotationEntity>, linked: Set<String?>) {
        val creating = local.filter { it.remoteId == null && it.waitingHighlight && !it.cfi.isNullOrBlank() }
        if (creating.isEmpty()) return
        val available = (active + trash.orEmpty()).filterNot { it.id.toString() in linked }.groupBy { it.bookId }
        val adopted = hashSetOf<Long>()
        for (row in creating) {
            val item = visible.getValue(row.itemId)
            val matches = available[item.bookId].orEmpty().filter {
                (it.deletedAt == null || row.syncState == HighlightState.Creating) && it.sameRange(row)
            }
            if (matches.isEmpty()) continue
            val remote = matches.singleOrNull()
            if (remote == null || !adopted.add(checkNotNull(remote.id))) {
                dao.upsert(row.availability(true))
            } else {
                val next = remote.adoption(row, item, owner, hub = true)
                dao.upsert(next)
                if (row.highlightReceipt.attempted != remote.fingerprint()) deferred.add(row.id)
            }
        }
    }

    // The unpaged book route returns active rows only. Hide missing synced marks but keep the
    // receipt until both hub streams confirm their fate.
    private fun hideMissing(dao: AnnotationDao, linked: Collection<AnnotationEntity>, seen: Set<String>) {
        for (row in linked) {
            if (row.syncState == SyncState.CLEAN.name && row.remoteId !in seen && row.deletedAtEpochMillis == null) {
                dao.upsert(row.copy(deletedAtEpochMillis = System.currentTimeMillis()))
            }
        }
    }

    private fun AnnotationEntity.bindLegacy(dao: AnnotationDao): AnnotationEntity {
        val file = visible[itemId]?.remoteFileId
        if (remoteFingerprint != null || remoteId != null || cfi == null) return this
        return copy(remoteFingerprint = HighlightReceipt(file).encode(), resolvedFile = "").also(dao::upsert)
    }

    private fun reconcileMissing(
        dao: AnnotationDao, linked: Collection<AnnotationEntity>, seen: Set<String>, checks: OrbitHighlightChecks,
    ) {
        val deleted = trash.orEmpty().associateBy { checkNotNull(it.id).toString() }
        requireOrbit(deleted.keys.none { it in seen })
        for (row in linked) {
            if (row.remoteId in seen || row.syncState == SyncState.LOCAL_ONLY.name) continue
            val trashed = deleted[row.remoteId]
            val next = if (trashed == null) checks.missing(row) else row.inTrash(trashed)
            if (next == null) dao.deleteById(row.id, owner) else if (next != row) dao.upsert(next)
        }
    }

    private fun AnnotationEntity.inTrash(remote: BookOrbitAnnotation): AnnotationEntity {
        val undo = syncState == HighlightState.Restore || syncState == HighlightState.Restoring
        if (undo && deletedAtEpochMillis == null) return availability(false)
        val time = checkNotNull(remote.deletedAt.toServerEpochMillisOrNull())
        return copy(syncState = SyncState.CLEAN.name, deletedAtEpochMillis = time)
    }
}
