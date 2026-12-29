package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitFilterRule
import com.example.unifiedreader.data.bookorbit.BookOrbitQuery
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.toCatalogEntry
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.lists.QueuedWantToRead
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.toEntity
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.lists.wantToReadList
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingEventType
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

private const val list = UserListIds.WantToRead
private val want = BookOrbitStatus.WANT_TO_READ

/** Book statuses share the reading upload lock. Pull from cards, read detail only for a queued write. */
@Singleton
class BookOrbitWantToRead @Inject constructor(
    private val edits: BookOrbitListEdits,
    private val locks: JournalUploadLocks,
    private val reader: ReaderSessionStore,
) : QueuedWantToRead {
    private val queue = edits.queue
    private val dao = edits.database.userListDao()
    private val revision = AtomicLong()
    private val changed = ConcurrentHashMap<String, Long>()
    internal val generation get() = revision.get()

    private fun touch(id: String) {
        changed[id] = revision.incrementAndGet()
    }

    private fun unchanged(id: String, before: Long) = (changed[id] ?: 0L) <= before

    override fun enqueue(entry: UserListEntryEntity, wanted: Boolean, at: Long): Boolean {
        val session = queue.session ?: return false
        if (entry.sourceType != orbitSource.name || !session.selected(entry.libraryId)) return false
        edits.put(session, list, entry.itemId, entry.libraryId, wanted, at)
        touch(entry.itemId)
        return true
    }

    override suspend fun flush() = withContext(Dispatchers.IO) {
        locks.withLock(orbitSource) {
            queue.session?.let { session ->
                edits.write(session) { edits.migrateWanted(session) }
                push(session)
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
            val pending = edits.pending(session, list).associateBy { it.itemId }
            val now = System.currentTimeMillis()
            dao.insertListIfMissing(wantToReadList(now))
            val current = dao.getEntries(list).filter { it.sourceType == orbitSource.name }.associateBy { it.itemId }
            val remove = current.values.filter { row ->
                unchanged(row.itemId, before) &&
                    (!session.selected(row.libraryId) || !(pending[row.itemId]?.added ?: (row.itemId in wanted)))
            }
            remove.map { it.itemId }.chunked(500).forEach { dao.deleteEntries(list, it) }
            val additions = wanted.values.filter {
                unchanged(it.item.id, before) && it.item.id !in current && it.item.id !in pending
            }.map { it.item.entry(it.readStatus, now) }.toMutableList()
            // An unticked library may have returned while an offline addition was still pending.
            val restore = pending.values.filter { it.added && it.itemId !in current && session.selected(it.library) }
            val items = edits.selectedItems(session, restore.map { it.itemId })
            restore.mapNotNullTo(additions) { items[it.itemId]?.entry(null, it.time) }
            if (additions.isNotEmpty()) dao.addEntries(list, additions, now)
            remove.forEach { touch(it.itemId) }
            additions.forEach { touch(it.itemId) }
        }
        push(session)
    }

    private suspend fun push(session: BookOrbitStoredSession) {
        if (queue.session?.readOnlyKey != false || session.queueHeld) return
        val pending = edits.pending(session, list)
        if (pending.isEmpty()) return
        reader.isHydratedFlow.first { it }
        val items = edits.selectedItems(session, pending.map { it.itemId })
        for (edit in pending) {
            val item = items[edit.itemId] ?: continue
            if (!session.selected(edit.library) || !session.canUpload(item)) continue
            runSuspendCatching {
                if (supersede(session, item, edit)) return@runSuspendCatching
                queue.run(session) { api ->
                    queue.forBook(item) {
                        val book = api.catalog.getBook(edit.book)
                        requireOrbit(book.id == edit.book)
                        val library = book.libraryId?.let { orbitSource.remoteLibraryId(it.toString()) }
                        requireOrbit(library == null || session.selected(library))
                        edits.checkSelection(session)
                        if (!edits.isCurrent(edit) || supersede(session, item, edit)) return@forBook
                        val remote = book.readStatus
                        val target = when {
                            remote.newerThan(edit.time) && !edits.settings.isReceipt(session, edit.book, remote) -> null
                            edit.added && (remote == null || remote.status == BookOrbitStatus.UNREAD.value) -> want
                            !edit.added && remote?.status == want.value -> BookOrbitStatus.UNREAD
                            else -> null
                        }
                        val status = if (target == null) remote else {
                            val receipt = api.reading.updateStatus(edit.book, target)
                            if (receipt?.updatedAt != null) receipt else {
                                val detail = api.catalog.getBook(edit.book)
                                requireOrbit(detail.id == edit.book)
                                detail.readStatus
                            }
                        }
                        withContext(NonCancellable) {
                            edits.write(session) {
                                // A second tap can replace the queued edit during PATCH. Still save its receipt.
                                if (target != null && status != null && status.status == target.value) {
                                    edits.settings.recordReceipt(session, edit.book, status)
                                }
                                if (edits.settle(edit)) {
                                    touch(item.id)
                                    reflect(item, status)
                                }
                            }
                        }
                    }
                }
            }
            if (queue.session?.readOnlyKey != false || queue.session?.queueHeld != false) return
        }
    }

    private suspend fun supersede(session: BookOrbitStoredSession, item: ReadableItem, edit: OrbitListEdit): Boolean {
        val progress = reader.getProgress(item)
        val newerPosition = progress?.syncState == SyncState.DIRTY && progress.updatedAtEpochMillis > edit.time
        val newerEvent = edits.database.journalDao().getReadingEventsForItem(item.id).any {
            it.syncState == SyncState.DIRTY.name && it.occurredAtEpochMillis > edit.time &&
                (it.eventType == JournalReadingEventType.STARTED.name || it.eventType == JournalReadingEventType.FINISHED.name)
        }
        if (!newerPosition && !newerEvent) return false
        edits.write(session) {
            if (edits.settle(edit)) {
                touch(item.id)
                dao.deleteEntries(list, listOf(item.id))
            }
        }
        return true
    }

    /** Reuse the status the position uploader already read after its PUT. Never reset a start. */
    internal suspend fun observe(
        session: BookOrbitStoredSession, item: ReadableItem, status: BookOrbitReadStatus?, before: Long? = generation,
    ) {
        if (!session.selected(item.libraryId) || status == null) return
        edits.write(session) {
            edits.migrateWanted(session)
            if (before != null && unchanged(item.id, before) && edits.pending(session, list).none { it.itemId == item.id }) {
                reflect(item, status)
            }
        }
    }

    private fun reflect(item: ReadableItem, status: BookOrbitReadStatus?) {
        val shouldHold = status?.status == want.value
        if (dao.getEntries(list).any { it.itemId == item.id } == shouldHold) return
        touch(item.id)
        if (shouldHold) {
            val now = System.currentTimeMillis()
            dao.insertListIfMissing(wantToReadList(now))
            dao.addEntries(list, listOf(item.entry(status, now)), now)
        } else dao.deleteEntries(list, listOf(item.id))
    }

    private fun ReadableItem.entry(status: BookOrbitReadStatus?, now: Long) =
        toUserListEntry(0, status?.updatedAt.toServerEpochMillisOrNull() ?: now).toEntity(list)
}
