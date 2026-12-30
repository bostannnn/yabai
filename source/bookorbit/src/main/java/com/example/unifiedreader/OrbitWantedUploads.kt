package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingEventType
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import com.example.unifiedreader.data.bookorbit.BookOrbitApi

internal class OrbitWantedUploads(
    private val edits: BookOrbitListEdits,
    private val reader: ReaderSessionStore,
    private val touch: (String) -> Unit,
    private val reflect: (ReadableItem, BookOrbitReadStatus?) -> Unit,
) {
    private val queue = edits.queue
    private val dao = edits.database.userListDao()
    private val want = BookOrbitStatus.WANT_TO_READ

    suspend fun push(session: BookOrbitStoredSession) {
        if (!queue.mayWrite()) return
        val pending = edits.pending(session, WANT_LIST)
        if (pending.isEmpty()) return
        reader.isHydratedFlow.first { it }
        val items = edits.selectedItems(session, pending.map { it.itemId })
        for (edit in pending) {
            val item = items[edit.itemId]
            if (item != null && session.selected(edit.library) && session.canUpload(item)) {
                runSuspendCatching { send(session, item, edit) }
                if (!queue.mayWrite()) break
            }
        }
    }

    private suspend fun send(session: BookOrbitStoredSession, item: ReadableItem, edit: OrbitListEdit) {
        if (!edit.uncertain && supersede(session, item, edit)) return
        queue.run(session, replay = false) { api ->
            queue.forBook(item) {
                val book = api.catalog.getBook(edit.book)
                requireOrbit(book.id == edit.book)
                val library = book.libraryId?.let { orbitSource.remoteLibraryId(it.toString()) }
                requireOrbit(library == null || session.selected(library))
                edits.checkSelection(session)
                if (!edits.isCurrent(edit)) return@forBook
                if (!edit.uncertain && supersede(session, item, edit)) return@forBook
                if (!book.knownStatus()) return@forBook
                val remote = book.readStatus
                val target = target(session, edit, remote)
                if (target == null) settle(session, item, edit, remote)
                else {
                    val sent = prepare(session, edit, target) ?: return@forBook
                    val status = edits.restoreIfReadOnly(session, listOf(sent)) { update(api, sent, target) }
                    settle(session, item, sent, status)
                }
            }
        }
    }

    private fun BookOrbitBook.knownStatus() = hasReadStatus && (readStatus == null || readStatus?.status != null)

    private suspend fun prepare(
        session: BookOrbitStoredSession, edit: OrbitListEdit, target: BookOrbitStatus,
    ): OrbitListEdit? {
        var sent: OrbitListEdit? = null
        edits.write(session) {
            if (edits.isCurrent(edit)) {
                sent = edits.markUncertain(edit)
                edits.settings.beginTransition(session, edit.book, target)
            }
        }
        return sent
    }

    private fun target(session: BookOrbitStoredSession, edit: OrbitListEdit, remote: BookOrbitReadStatus?): BookOrbitStatus? =
        when {
            edit.uncertain -> null
            remote.newerThan(edit.time) && !edits.settings.isReceipt(session, edit.book, remote) -> null
            edit.added && (remote == null || remote.status == BookOrbitStatus.UNREAD.value) -> want
            !edit.added && remote?.status == want.value -> BookOrbitStatus.UNREAD
            else -> null
        }

    private suspend fun update(api: BookOrbitApi, edit: OrbitListEdit, target: BookOrbitStatus): BookOrbitReadStatus? {
        val receipt = api.reading.updateStatus(edit.book, target)
        return if (receipt?.updatedAt != null && receipt.status != null) receipt else {
            val detail = api.catalog.getBook(edit.book)
            requireOrbit(detail.id == edit.book && detail.knownStatus())
            detail.readStatus
        }
    }

    private suspend fun settle(
        session: BookOrbitStoredSession, item: ReadableItem, edit: OrbitListEdit,
        status: BookOrbitReadStatus?,
    ) = withContext(NonCancellable) {
        edits.write(session) {
            // A second tap can replace the queued edit during PATCH. Still save its receipt.
            edits.settings.resolveTransition(session, edit.book, status)
            val confirmed = (status?.status == want.value) == edit.added
            if (edit.uncertain && !confirmed) {
                // Show the actual membership so a new tap can replace this receipt. Never replay a lost PATCH.
                if (edits.isCurrent(edit)) reflect(item, status)
            } else if (edits.settle(edit)) {
                touch(item.id)
                reflect(item, status)
            }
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
                dao.deleteEntries(WANT_LIST, listOf(item.id))
            }
        }
        return true
    }
}
