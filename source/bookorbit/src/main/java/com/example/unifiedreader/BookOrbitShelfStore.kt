package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.lists.RemoteShelf
import com.example.unifiedreader.feature.lists.ServerShelfStore
import com.example.unifiedreader.feature.lists.ShelfRefreshCooldownMillis
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.observeShelves
import com.example.unifiedreader.feature.lists.serverShelfId
import com.example.unifiedreader.feature.lists.toEntity
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Serialize pulls and edits, including the round trip, just like RoomServerShelfStore.
 * Only membership is optimistic. Creating and deleting a collection need a server receipt. */
@Singleton
class BookOrbitShelfStore @Inject constructor(
    private val edits: BookOrbitListEdits,
    private val wanted: BookOrbitWantToRead,
) : ServerShelfStore {
    override val sourceType = orbitSource
    override val kind = UserListKind.ServerShelf
    private val dao = edits.database.serverListDao()
    private val queue = edits.queue
    private val lock = Mutex()
    private var lastAttempt: Pair<String, Long>? = null

    override val shelves = dao.observeShelves(sourceType, kind).map { lists ->
        lists.map { it.copy(canDelete = it.remote.itemCount == it.itemIds.size) }
    }

    // A replacement owner can have the very same collection and book ids. Never expose the
    // previous cache to them. Queues are namespaced separately, including across key rotation.
    internal suspend fun publish(
        previous: BookOrbitStoredSession?, next: BookOrbitStoredSession, save: suspend () -> Unit,
    ) = locked {
        save()
        if (previous?.sameOwner(next) != true) withContext(NonCancellable) {
            lastAttempt = null
            edits.write(checkNotNull(queue.session)) {
                dao.replaceKind(sourceType.name, kind.name, emptyList(), emptyList())
                val local = edits.database.userListDao()
                val id = UserListIds.WantToRead
                local.getEntries(id).filter { it.sourceType == sourceType.name }.map { it.itemId }
                    .chunked(500).forEach { local.deleteEntries(id, it) }
            }
        }
    }

    override suspend fun refresh(force: Boolean) {
        val session = queue.session ?: return
        if (session.librarySync.needsChoice) return
        val index = runSuspendCatching { refreshShelves(session, force) }
        if (index.getOrDefault(true)) wanted.refresh(session)
        index.getOrThrow()
    }

    internal suspend fun refreshShelves(session: BookOrbitStoredSession, force: Boolean) = locked {
        val now = System.currentTimeMillis()
        val last = lastAttempt
        if (!force && last?.first == session.listOwner && now - last.second < ShelfRefreshCooldownMillis) return@locked false
        lastAttempt = session.listOwner to now
        val shelves = queue.run(session) { it.collections.owned(session) }
        val ids = shelves.mapTo(hashSetOf()) { it.remoteId }
        edits.write(session) {
            dao.getLists(sourceType.name, kind.name).filterNot { it.remoteId in ids }.forEach { drop(session, it.id) }
        }
        // Only a complete index proves deletion. Each validated set of pages commits independently.
        for (shelf in shelves) runSuspendCatching { pull(session, shelf) }
        true
    }

    override suspend fun refreshList(listId: String, force: Boolean) = locked {
        val session = queue.session ?: return@locked
        if (session.librarySync.needsChoice) return@locked
        val row = shelf(listId) ?: return@locked
        if (!force && System.currentTimeMillis() - row.syncedAtEpochMillis < ShelfRefreshCooldownMillis) return@locked
        runSuspendCatching { pull(session, RemoteShelf(row.remoteId, row.name, row.icon, isPublic = row.isPublic, sortField = "added")) }
        Unit
    }

    private suspend fun pull(session: BookOrbitStoredSession, shelf: RemoteShelf) {
        val id = serverShelfId(sourceType, shelf.remoteId)
        val members = queue.run(session) { it.collections.members(session, shelf.remoteId.toLong()) }
        val held = members.visible.toHashSet()
        edits.write(session) {
            val visible = members.visible.toCollection(linkedSetOf())
            for (edit in edits.pending(session, id)) {
                if (!session.selected(edit.library) || edit.itemId in members.hidden) continue
                if (edit.added) visible.add(edit.itemId) else visible.remove(edit.itemId)
            }
            val remote = shelf.copy(itemCount = visible.size + members.hidden.size)
            dao.upsertList(remote.toEntity(id, sourceType, kind, dao.getList(id), System.currentTimeMillis()))
            dao.replaceItems(id, visible.toList())
        }
        push(session, id, members.hidden, held)
    }

    override suspend fun createShelf(name: String, items: List<ReadableItem>): String = locked {
        val session = writable()
        val created = queue.run(session, "Refresh Lists and try again.") {
            val result = checkNotNull(it.collections.create(name.trim())) { "Refresh Lists to check the new shelf." }
            requireOrbit(result.isOwner != false && (session.userId == null || result.userId == null || result.userId == session.userId))
            result.shelf(name.trim())
        }
        val id = serverShelfId(sourceType, created.remoteId)
        edits.write(session) {
            dao.upsertList(created.toEntity(id, sourceType, kind, null, System.currentTimeMillis()))
        }
        change(session, id, items.ownIds(), true)
        id
    }

    override suspend fun delete(listId: String) = locked {
        val session = writable()
        val row = shelf(listId) ?: return@locked
        val remote = row.remoteId.toLong()
        queue.run(session, "Refresh Lists and try again.") { api ->
            val current = api.collections.members(session, remote)
            check(current.hidden.isEmpty()) { "This shelf has books in other libraries." }
            edits.checkSelection(session)
            api.collections.delete(remote)
        }
        edits.write(session) { drop(session, listId) }
    }

    private fun drop(session: BookOrbitStoredSession, listId: String) {
        edits.pending(session, listId).forEach { edits.settle(it) }
        dao.deleteList(listId)
    }

    override suspend fun setInShelf(listId: String, items: List<ReadableItem>, inShelf: Boolean) = locked {
        change(checkNotNull(queue.session), listId, items.ownIds(), inShelf)
    }

    private fun List<ReadableItem>.ownIds() = filter { it.sourceType == sourceType }.map { it.id }

    override suspend fun removeFromShelf(listId: String, itemIds: Collection<String>) = locked {
        change(checkNotNull(queue.session), listId, itemIds, false)
    }

    private suspend fun change(session: BookOrbitStoredSession, id: String, ids: Collection<String>, added: Boolean) {
        if (ids.isEmpty()) return
        edits.write(session) {
            val row = shelf(id) ?: return@write
            val held = dao.getItems(id).mapTo(hashSetOf()) { it.itemId }
            val selected = edits.selectedItems(session, ids)
            val delta = ids.distinct().filter { it in selected && (it in held) != added }
            if (delta.isEmpty()) return@write
            val at = System.currentTimeMillis()
            delta.forEach { edits.put(session, id, it, selected.getValue(it).libraryId, added, at) }
            if (added) dao.addItems(id, delta) else delta.chunked(500).forEach { dao.deleteItems(id, it) }
            dao.upsertList(row.copy(remoteItemCount = row.remoteItemCount + if (added) delta.size else -delta.size))
        }
        push(session, id)
    }

    private suspend fun push(
        session: BookOrbitStoredSession,
        id: String,
        hidden: Set<String> = emptySet(),
        held: Set<String>? = null,
    ) {
        val row = shelf(id) ?: return
        val pending = edits.pending(session, id)
        if (pending.isEmpty() || queue.session?.readOnlyKey != false || session.queueHeld) return
        val selected = edits.selectedItems(session, pending.map { it.itemId })
        val eligible = pending.filter { it.itemId in selected && it.itemId !in hidden && session.selected(it.library) }
        for ((added, batch) in eligible.groupBy { it.added }) {
            val changes = batch.filter { held == null || (it.itemId in held) != added }
            runSuspendCatching {
                if (changes.isNotEmpty()) queue.run(session) {
                    edits.checkSelection(session)
                    it.collections.applyChanges(session, row.remoteId.toLong(), changes, added)
                }
                edits.write(session) { batch.forEach { edits.settle(it) } }
            }
            if (queue.session?.readOnlyKey != false || queue.session?.queueHeld != false) return
        }
    }

    private fun writable() = checkNotNull(queue.session).also {
        check(!it.readOnlyKey) { READ_ONLY_KEY }
        check(!it.librarySync.needsChoice)
    }

    private fun shelf(id: String): ServerListEntity? = dao.getList(id)?.takeIf {
        it.sourceType == sourceType.name && it.kind == kind.name && it.isOwned
    }

    override suspend fun setHideFinished(listId: String, hideFinished: Boolean) = locked {
        edits.write(checkNotNull(queue.session)) {
            shelf(listId)?.let { dao.upsertList(it.copy(hideFinished = hideFinished)) }
        }
    }

    private suspend fun <T> locked(block: suspend () -> T) = withContext(Dispatchers.IO) { lock.withLock { block() } }

    override suspend fun rename(listId: String, name: String) = Unit
    override suspend fun reorder(listId: String, orderedItemIds: List<String>) = Unit
    override suspend fun setOrder(listId: String, order: UserListOrder) = Unit
    override suspend fun createRuled(name: String, rules: ListRules): String = throw UnsupportedOperationException()
    override suspend fun updateRuled(listId: String, name: String, rules: ListRules): Unit = throw UnsupportedOperationException()
}
