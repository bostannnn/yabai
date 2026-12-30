package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import kotlinx.coroutines.currentCoroutineContext

/** A missing record means an old installation. Either server timestamp can legitimately be absent. */
data class OrbitChangeMarks(
    val fullSyncAt: Long,
    val updatedAt: Long?,
    val lastReadAt: Long?,
    val historyIds: Set<Long>,
    // Return the same totals without reading every Room row on an unchanged visit.
    val formats: Map<FormatType, Int>,
) {
    internal fun encode() = listOf(
        fullSyncAt.toString(), updatedAt?.toString().orEmpty(), lastReadAt?.toString().orEmpty(), historyIds.joinToString(","),
        formats.entries.joinToString(",") { "${it.key.name}=${it.value}" },
    ).joinToString("|")
}

private const val MARK_FIELDS = 5

internal fun String?.orbitMarks(): OrbitChangeMarks? {
    val fields = this?.split('|')?.takeIf { it.size == MARK_FIELDS }?.iterator() ?: return null
    val full = fields.next()
    val updated = fields.next().toLongOrNull()
    val read = fields.next().toLongOrNull()
    val history = fields.next()
    val formats = fields.next()
    val counts = formats.split(',').mapNotNull { field ->
        val type = FormatType.entries.find { it.name == field.substringBefore('=') }
        val count = field.substringAfter('=').toIntOrNull()
        if (type == null || count == null) null else type to count
    }.toMap()
    val ids = history.split(',').mapNotNull { it.toLongOrNull() }.toSet()
    return full.toLongOrNull()?.let { OrbitChangeMarks(it, updated, read, ids, counts) }
}

internal class OrbitServerTimes {
    var updatedAt: Long? = null
        private set
    var lastReadAt: Long? = null
        private set

    fun include(books: List<BookOrbitBook>) {
        for (book in books) {
            updatedAt = updatedAt.newest(book.updatedAt.toServerEpochMillisOrNull())
            lastReadAt = lastReadAt.newest(book.lastReadAt.toServerEpochMillisOrNull())
        }
    }
}

internal fun Long?.newest(other: Long?) = if (this == null || other != null && other > this) other else this

internal suspend fun BookOrbitCredentialStore.finishFullPull(
    current: BookOrbitStoredSession, cards: List<BookOrbitCatalogEntry>, pending: Set<String>, formats: Map<FormatType, Int>,
) {
    val run = checkNotNull(currentCoroutineContext()[OrbitSyncRun])
    val selected = cards.filter { it.item.libraryId in current.librarySync.ids || it.item.id in pending }
    val revisions = selected.associate { it.item.bookId to it.revision() }
    val hashes = if (current.queueHeld) emptyMap() else selected.filterNot { it.item.id in run.skipped }
        .associate { it.item.bookId to it.fingerprint() }
    val now = System.currentTimeMillis()
    val index = (this as? OrbitIndexOwner)?.index
    val skipped = run.skipped.mapNotNullTo(hashSetOf()) { it.substringAfterLast(':').toLongOrNull() }
    val next = OrbitCardIndex(current.indexOwner, revisions, hashes, index?.read(current)?.order.orEmpty(), skipped)
    updateIfCurrent(current) { saved ->
        check(current.indexOwner == saved.indexOwner)
        index?.save(next)
        saved.copy(
            cardRevisions = revisions, librarySync = saved.librarySync.copy(lastSyncedAt = now),
            changeMarks = OrbitChangeMarks(now, run.times.updatedAt, run.times.lastReadAt, run.historyIds, formats),
        )
    }
}
