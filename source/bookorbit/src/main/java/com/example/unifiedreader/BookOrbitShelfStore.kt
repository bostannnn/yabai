package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.lists.RemoteShelf
import com.example.unifiedreader.feature.lists.ServerShelfStore
import com.example.unifiedreader.feature.lists.ShelfRefreshCooldownMillis
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.serverShelfId
import com.example.unifiedreader.feature.lists.toEntity
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Serialize network work. The user's membership changes commit before waiting for this lock. */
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

    private val membership = OrbitMembership(edits)
    override val shelves = edits.shelvesForOwner()

    // A replacement owner can have the very same collection and book ids. Never expose the
    // previous cache to them. Queues are namespaced separately, including across key rotation.
    internal suspend fun publish(
        previous: BookOrbitStoredSession?, next: BookOrbitStoredSession, save: suspend () -> Unit,
    ) = locked {
        save()
        if (previous?.sameOwner(next) != true) withContext(NonCancellable) {
            lastAttempt = null
            val session = checkNotNull(queue.session)
            edits.write(session) { edits.claimCache(session, switched = previous != null) }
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
        val shelves = queue.run(session) { it.collections.index(session).owned.map { it.shelf() } }
        val ids = shelves.mapTo(hashSetOf()) { it.remoteId }
        edits.write(session) {
            edits.claimCache(session)
            dao.getLists(sourceType.name, kind.name).filterNot { it.remoteId in ids }.forEach { drop(session, it.id) }
        }
        // Only a complete index proves deletion. Each validated set of pages commits independently.
        for (shelf in shelves) runSuspendCatching { pull(session, shelf) }
        true
    }

    override suspend fun refreshList(listId: String, force: Boolean) = locked {
        val session = queue.session ?: return@locked
        if (session.librarySync.needsChoice) return@locked
        val row = shelf(session, listId) ?: return@locked
        if (!force && System.currentTimeMillis() - row.syncedAtEpochMillis < ShelfRefreshCooldownMillis) return@locked
        runSuspendCatching { pull(session, RemoteShelf(row.remoteId, row.name, row.icon, isPublic = row.isPublic, sortField = "added")) }
        Unit
    }

    private suspend fun pull(session: BookOrbitStoredSession, shelf: RemoteShelf) {
        val id = serverShelfId(sourceType, shelf.remoteId)
        // Edits committed during this request have their own push waiting for the lock.
        val retry = edits.pending(session, id)
        val members = queue.run(session) { it.collections.members(session, shelf.remoteId.toLong()) }
        edits.write(session) {
            requireOrbit(edits.ownsCache(session))
            val count = edits.overlay(session, id, members, edits.pending(session, id))
            val remote = shelf.copy(itemCount = count)
            dao.upsertList(remote.toEntity(id, sourceType, kind, dao.getList(id), System.currentTimeMillis()))
        }
        shelf(session, id)?.let { membership.push(session, it, retry, members) }
    }

    override suspend fun createShelf(name: String, items: List<ReadableItem>): String = locked {
        val session = writable()
        val (created, baseline) = edits.createOnce(session, name.trim())
        val id = serverShelfId(sourceType, created.remoteId)
        val row = created.toEntity(id, sourceType, kind, null, System.currentTimeMillis())
        var delta = emptyList<OrbitListEdit>()
        edits.write(session) {
            edits.claimCache(session)
            dao.upsertList(row)
            delta = membership.change(session, row, items.ownIds(), true)
            edits.settings.deleteSettingIfCurrent(baseline.key, baseline.value)
        }
        membership.push(session, row, delta)
        id
    }

    private fun drop(session: BookOrbitStoredSession, listId: String) {
        edits.pending(session, listId).forEach { edits.settle(it) }
        dao.deleteList(listId)
    }

    override suspend fun setInShelf(listId: String, items: List<ReadableItem>, inShelf: Boolean) =
        change(listId, items.ownIds(), inShelf)

    private fun List<ReadableItem>.ownIds() = filter { it.sourceType == sourceType }.map { it.id }

    override suspend fun removeFromShelf(listId: String, itemIds: Collection<String>) =
        change(listId, itemIds, false)

    private suspend fun change(id: String, ids: Collection<String>, added: Boolean) {
        if (ids.isEmpty()) return
        val session = checkNotNull(queue.session)
        var delta = emptyList<OrbitListEdit>()
        edits.write(session) {
            val row = shelf(session, id) ?: return@write
            delta = membership.change(session, row, ids, added)
        }
        if (delta.isNotEmpty()) locked {
            edits.checkSelection(session)
            shelf(session, id)?.let { membership.push(session, it, delta) }
        }
    }

    private fun writable() = checkNotNull(queue.session).also {
        check(!it.readOnlyKey) { READ_ONLY_KEY }
        check(!it.librarySync.needsChoice)
    }

    private fun shelf(session: BookOrbitStoredSession, id: String): ServerListEntity? = dao.getList(id)?.takeIf {
        edits.ownsCache(session) && it.sourceType == sourceType.name && it.kind == kind.name && it.isOwned
    }

    override suspend fun setHideFinished(listId: String, hideFinished: Boolean) = locked {
        val session = checkNotNull(queue.session)
        edits.write(session) {
            shelf(session, listId)?.let { dao.upsertList(it.copy(hideFinished = hideFinished)) }
        }
    }

    private suspend fun <T> locked(block: suspend () -> T) = withContext(Dispatchers.IO) { lock.withLock { block() } }

    override suspend fun rename(listId: String, name: String) = Unit
    override suspend fun reorder(listId: String, orderedItemIds: List<String>) = Unit
    override suspend fun setOrder(listId: String, order: UserListOrder) = Unit
    override suspend fun createRuled(name: String, rules: ListRules): String = throw UnsupportedOperationException()
    override suspend fun updateRuled(listId: String, name: String, rules: ListRules): Unit = throw UnsupportedOperationException()
}
