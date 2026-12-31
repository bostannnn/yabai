package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitFilterRule
import com.example.unifiedreader.data.bookorbit.BookOrbitQuery
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.toCatalogEntry
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import com.example.unifiedreader.feature.lists.QueuedWantToRead
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.toEntity
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.lists.wantToReadList
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.coroutines.coroutineContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.withContext

internal const val WANT_LIST = UserListIds.WantToRead
private val want = BookOrbitStatus.WANT_TO_READ

/** Book statuses share the reading upload lock. Pull from cards, read detail only for a queued write. */
@Singleton
class BookOrbitWantToRead @Inject constructor(
    private val edits: BookOrbitListEdits,
    private val locks: JournalUploadLocks,
    reader: ReaderSessionStore,
) : QueuedWantToRead {
    private val queue = edits.queue
    private val dao = edits.database.userListDao()
    private val uploads = OrbitWantedUploads(edits, reader, ::touch) { item, status -> reflect(item, status) }
    private val revision = AtomicLong()
    private val changed = ConcurrentHashMap<String, Long>()
    internal val generation get() = revision.get()

    private fun touch(id: String) {
        changed[id] = revision.incrementAndGet()
    }

    private fun unchanged(id: String, before: Long) = (changed[id] ?: 0L) <= before

    override fun visibleEntries(rows: Flow<List<UserListEntryEntity>>) = edits.wantedForOwner(rows)

    override fun enqueue(entry: UserListEntryEntity, wanted: Boolean, at: Long): Boolean {
        val session = queue.session
        if (session == null || entry.sourceType != orbitSource.name || !session.selected(entry.libraryId)) return false
        edits.put(session, WANT_LIST, OrbitListChange(entry.itemId, entry.libraryId, wanted, at))
        touch(entry.itemId)
        return true
    }

    override suspend fun flush() = withContext(Dispatchers.IO) {
        locks.withLock(orbitSource) {
            queue.session?.let { session ->
                edits.write(session) { edits.migrateWanted(session) }
                uploads.push(session)
            }
        }
        Unit
    }

    /** Lists can refresh without a catalog sync. Only fetch the filtered pages in that case. */
    internal suspend fun refresh(session: BookOrbitStoredSession) = withContext(Dispatchers.IO) {
        val before = generation
        val query = BookOrbitQuery(rules = listOf(BookOrbitFilterRule("readStatus", "includesAny", listOf(want.value))))
        val cards = queue.run(session) { api ->
            val books = api.catalog.getAllBooks(query)
            requireOrbit(books.distinctBy { it.id }.size == books.size)
            books.mapNotNull { book ->
                requireOrbit(book.id != null && book.libraryId != null && book.readStatus?.status == want.value)
                book.toCatalogEntry(api.media::thumbnailUrl)
            }
        }
        locks.withLock(orbitSource) { merge(session, cards, before) }
    }

    /** Already under JournalUploadLocks. A complete but stale catalog cannot undo a settled tap. */
    internal suspend fun merge(session: BookOrbitStoredSession, cards: List<BookOrbitCatalogEntry>, before: Long) {
        val wanted = cards.filter { session.selected(it.item.libraryId) && it.readStatus?.status == want.value }
            .associateBy { it.item.id }
        edits.write(session) {
            edits.migrateWanted(session)
            val pending = edits.pending(session, WANT_LIST).associateBy { it.itemId }
            val now = System.currentTimeMillis()
            dao.insertListIfMissing(wantToReadList(now))
            val current = dao.getEntries(WANT_LIST).filter { it.sourceType == orbitSource.name }.associateBy { it.itemId }
            val remove = current.values.filter { row ->
                unchanged(row.itemId, before) &&
                    (!session.selected(row.libraryId) || !(pending[row.itemId]?.added ?: (row.itemId in wanted)))
            }
            remove.map { it.itemId }.chunked(LIST_BATCH_SIZE).forEach { dao.deleteEntries(WANT_LIST, it) }
            val additions = wanted.values.filter {
                unchanged(it.item.id, before) && it.item.id !in current && it.item.id !in pending
            }.map { it.item.entry(it.readStatus, now) }.toMutableList()
            // An unticked library may have returned while an offline addition was still pending.
            val restore = pending.values.filter { it.added && it.itemId !in current && session.selected(it.library) }
            val items = edits.selectedItems(session, restore.map { it.itemId })
            restore.mapNotNullTo(additions) { items[it.itemId]?.entry(null, it.time) }
            if (additions.isNotEmpty()) dao.addEntries(WANT_LIST, additions, now)
            remove.forEach { touch(it.itemId) }
            additions.forEach { touch(it.itemId) }
        }
        uploads.push(session)
    }

    /** Reuse the status the position uploader already read after its PUT. Never reset a start. */
    internal suspend fun observe(
        session: BookOrbitStoredSession, item: ReadableItem, status: BookOrbitReadStatus?, before: Long? = generation,
    ) {
        val tap = if (LibraryPerfLog.ENABLED) coroutineContext[LibraryStatusPerf] else null
        val timing = tap?.let { WantedTiming(it.number) }
        if (session.selected(item.libraryId) && status != null) {
            edits.write(session) {
                edits.migrateWanted(session)
                if (before != null && unchanged(item.id, before)) {
                    val pending = edits.pending(session, WANT_LIST)
                    timing?.pending = pending.size
                    if (pending.none { it.itemId == item.id }) reflect(item, status, timing)
                }
            }
        }
        timing?.report()
    }

    private class WantedTiming(val operation: Long) {
        private val start = LibraryPerfLog.startNanos()
        var pending = -1
        var rows = -1

        fun report() = LibraryPerfLog.status(operation) {
            "wantedMs=${LibraryPerfLog.elapsed(start)} pending=$pending rows=$rows"
        }
    }

    private fun reflect(item: ReadableItem, status: BookOrbitReadStatus?, timing: WantedTiming? = null) {
        val shouldHold = status?.status == want.value
        val entries = dao.getEntries(WANT_LIST)
        timing?.rows = entries.size
        if (entries.any { it.itemId == item.id } == shouldHold) return
        touch(item.id)
        if (shouldHold) {
            val now = System.currentTimeMillis()
            dao.insertListIfMissing(wantToReadList(now))
            dao.addEntries(WANT_LIST, listOf(item.entry(status, now)), now)
        } else dao.deleteEntries(WANT_LIST, listOf(item.id))
    }

    private fun ReadableItem.entry(status: BookOrbitReadStatus?, now: Long) =
        toUserListEntry(0, status?.updatedAt.toServerEpochMillisOrNull() ?: now).toEntity(WANT_LIST)
}
