package com.example.unifiedreader

import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import com.example.unifiedreader.core.database.entity.ItemJournalEntryEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore

internal fun Long.localKey() = SourceType.BOOKORBIT.remoteItemId(toString())

internal data class OrbitPlan(
    val pending: Set<String>,
    val retained: Set<String>,
    val removed: Set<String>,
    val moves: Map<String, ReadableItem>,
    val pendingMarks: Set<String> = emptySet(),
)

internal suspend fun ReaderSessionStore.pendingIds(rows: BookOrbitJournalStore): Set<String> =
    progressByItemIdFlow.value.filter { (id, row) ->
        remoteItemSourceType(id) == SourceType.BOOKORBIT && row.syncState.waitingForOrbit
    }.keys + rows.snapshot().filterValues { it.pending || it.unlinked }.keys + rows.rereads().keys

internal suspend fun BookOrbitJournalStore.annotations(owner: String) = withContext(Dispatchers.IO) {
    database.annotationDao().forOwner(orbitSource.name, owner).filter {
        it.itemId.substringAfterLast(':').toLongOrNull()?.localKey() == it.itemId
    }
}

// No mutation until the complete catalogue and every uncertain disappearance have been checked.
internal suspend fun BookOrbitApi.resolve(
    pending: Set<String>, seen: Set<String>, cards: List<BookOrbitCatalogEntry>, missingMarks: Set<String> = emptySet(),
): OrbitPlan {
    val missing = pending - seen + missingMarks
    val targets = if (missing.isEmpty()) emptyMap() else cards.associateBy { it.item.bookId }
    val moves = mutableMapOf<String, ReadableItem>()
    val removed = mutableSetOf<String>()
    val retained = mutableSetOf<String>()
    for (id in missing) {
        val old = id.substringAfterLast(':').toLong()
        val problem = runSuspendCatching { catalog.getBook(old) }.exceptionOrNull()
        val failure = problem as? BookOrbitApiException
        if (problem is java.io.IOException || failure?.statusCode == HttpStatusCode.Unauthorized.value ||
            failure?.errorCode == "API_KEY_READ_ONLY") throw checkNotNull(problem)
        val target = targets[failure?.targetBookId]?.item
        when {
            target != null && target.id != id -> moves[id] = target
            failure?.statusCode == HttpStatusCode.NotFound.value && failure.errorCode != "BOOK_MERGED" -> removed += id
            else -> retained += id
        }
    }
    // Highlight delivery has its own queue. A mark alone never requires a journal pull.
    val movedPending = moves.filterKeys { it in pending }.values.map { it.id }
    return OrbitPlan(pending - moves.keys + movedPending, retained, removed, moves)
}

internal suspend fun ReaderSessionStore.reconcileFiles(
    cards: List<BookOrbitCatalogEntry>, old: Map<String, ReadableItem>, session: BookOrbitStoredSession,
    plan: OrbitPlan, rows: BookOrbitJournalStore,
) {
    if (plan.pending.isEmpty() && plan.moves.isEmpty()) return
    val aliases = plan.moves.entries.groupBy({ it.value.id }, { it.key })
    for ((item) in cards) {
        val ids = aliases[item.id].orEmpty()
        if (item.id in plan.pending) reconcilePosition(item, ids, old, session, rows)
        if (ids.isNotEmpty()) rows.move(ids, item, session.listOwner)
    }
}

private suspend fun BookOrbitJournalStore.move(ids: List<String>, target: ReadableItem, owner: String) = write {
    val all = ids + target.id
    val entries = all.mapNotNull { getJournalEntry(it) }.sortedByDescending { it.updatedAtEpochMillis }
    for (id in ids) {
        moveReread(id, target.id)
        insertReadingSessions(getReadingSessionsForItem(id).map { it.copy(itemId = target.id, libraryId = target.libraryId) })
        insertReadingEvents(getReadingEventsForItem(id).map { it.copy(itemId = target.id, libraryId = target.libraryId) })
        database.annotationDao().moveItem(id, target.id, target.libraryId, owner)
        deleteJournalEntry(id)
    }
    entries.merged(target)?.let { insertJournalEntry(it) }
}

private fun List<ItemJournalEntryEntity>.merged(target: ReadableItem): ItemJournalEntryEntity? {
    val edits = filter { it.syncState == SyncState.DIRTY.name }
    val newest = edits.firstOrNull() ?: firstOrNull() ?: return null
    val stars = edits.firstOrNull { it.remoteEntryId == null || it.remoteEntryId?.startsWith("pending:") == true }
    val note = edits.firstOrNull { it.remoteReviewNoteId == null }
    return newest.copy(
        itemId = target.id, libraryId = target.libraryId, itemTitle = target.title, format = target.format.name,
        rating = (stars ?: newest).rating, reviewText = (note ?: newest).reviewText,
        reviewedAtEpochMillis = (note ?: newest).reviewedAtEpochMillis,
        remoteEntryId = if (stars == null) target.remoteId else stars.remoteEntryId,
        remoteReviewNoteId = target.remoteId.takeIf { note == null },
    )
}

private suspend fun ReaderSessionStore.reconcilePosition(
    item: ReadableItem, ids: List<String>, old: Map<String, ReadableItem>, session: BookOrbitStoredSession,
    rows: BookOrbitJournalStore,
) {
    val positions = progressByItemIdFlow.value
    val target = positions[item.id]
    if (target?.syncState == SyncState.LOCAL_ONLY) return
    val latest = (ids + item.id).mapNotNull { positions[it] }.filter { it.canMoveTo(item, target) }
        .maxByOrNull { it.updatedAtEpochMillis }
    if (latest != null) {
        val prior = old[latest.itemId]
        val file = prior?.remoteFileId ?: session.cardRevisions[item.bookId]?.substringBefore(':')
        if (latest.itemId != item.id || file != null && item.remoteFileId != file) {
            val percent = latest.pagePercent(sessionByItemIdFlow.value[latest.itemId]?.pageCount ?: prior?.pageCount) ?: latest.percent
            val portable = latest.copy(locatorType = LocatorType.PERCENT, page = null, cfi = null, percent = percent)
            rows.rememberFinish(session, latest, item.id)
            val safe = portable.resolveOrbitPage(item)
            if (latest.itemId == item.id) {
                check(replaceProgressIfCurrent(latest, safe))
            } else {
                moveProgress(item, safe, positions)
            }
        }
    }
}

private fun ReaderProgressSnapshot.canMoveTo(item: ReadableItem, target: ReaderProgressSnapshot?): Boolean {
    // A failed locator must survive intact. A different file cannot safely inherit a raw CFI or page.
    val portable = locatorType == LocatorType.PERCENT && page == null && cfi == null
    return when {
        itemId == item.id -> syncState == SyncState.DIRTY
        target?.syncState == SyncState.FAILED -> false
        syncState == SyncState.FAILED -> portable && target == null
        else -> syncState == SyncState.DIRTY
    }
}

private suspend fun ReaderSessionStore.moveProgress(
    item: ReadableItem, latest: ReaderProgressSnapshot, positions: Map<String, ReaderProgressSnapshot>,
) {
    restoreItem(item.id)
    beginProgressPull().use { pull ->
        pull.applyIfCurrent(item.id) {
            if (getProgress(item) == positions[item.id]) saveProgress(
                item, ReaderLocator(latest.locatorType, page = latest.page, percent = latest.percent), latest.isFinished,
                latest.isExplicitUnreadReset, SyncState.DIRTY, updatedAtEpochMillis = latest.updatedAtEpochMillis,
            )
        }
    }
    flushPendingWrites()
    check((getProgress(item)?.updatedAtEpochMillis ?: Long.MIN_VALUE) >= latest.updatedAtEpochMillis)
}
