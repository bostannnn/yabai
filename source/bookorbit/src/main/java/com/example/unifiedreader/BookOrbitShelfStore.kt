package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.lists.ListCacheOwner
import com.example.unifiedreader.feature.lists.UserListKind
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
) : OrbitShelfOperations, ListCacheOwner {
    override val activeOwner get() = edits.queue.session?.listOwner
    override val cacheOwners = edits.cacheOwners()
    override val sourceType = orbitSource
    override val kind = UserListKind.ServerShelf
    private val dao = edits.database.serverListDao()
    private val queue = edits.queue
    private val lock = Mutex()

    private val membership = OrbitMembership(edits)
    private val refreshes = OrbitShelfRefresh(edits, membership)
    override val shelves = edits.shelvesForOwner()

    // A replacement owner can have the very same collection and book ids. Never expose the
    // previous cache to them. Queues are namespaced separately, including across key rotation.
    internal suspend fun publish(
        previous: BookOrbitStoredSession?, next: BookOrbitStoredSession, save: suspend () -> Unit,
    ) = locked {
        save()
        if (previous?.sameOwner(next) != true) withContext(NonCancellable) {
            refreshes.reset()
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
        refreshes.refreshShelves(session, force)
    }

    override suspend fun refreshList(listId: String, force: Boolean) = locked {
        refreshes.refreshList(listId, force)
    }

    override suspend fun createShelf(name: String, items: List<ReadableItem>): String = locked {
        val session = queue.writableSession()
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

    override suspend fun setInShelf(listId: String, items: List<ReadableItem>, inShelf: Boolean) =
        change(listId, items.ownIds(), inShelf)

    override suspend fun removeFromShelf(listId: String, itemIds: Collection<String>) =
        change(listId, itemIds, false)

    private suspend fun change(id: String, ids: Collection<String>, added: Boolean) {
        if (ids.isEmpty()) return
        val session = checkNotNull(queue.session)
        var delta = emptyList<OrbitListEdit>()
        edits.write(session) {
            val row = refreshes.shelf(session, id) ?: return@write
            delta = membership.change(session, row, ids, added)
        }
        if (delta.isNotEmpty()) locked {
            edits.checkSelection(session)
            refreshes.shelf(session, id)?.let { membership.push(session, it, delta) }
        }
    }

    override suspend fun setHideFinished(listId: String, hideFinished: Boolean) = locked {
        val session = checkNotNull(queue.session)
        edits.write(session) {
            refreshes.shelf(session, listId)?.let { dao.upsertList(it.copy(hideFinished = hideFinished)) }
        }
    }

    private suspend fun <T> locked(block: suspend () -> T) = withContext(Dispatchers.IO) { lock.withLock { block() } }
}

private fun List<ReadableItem>.ownIds() = filter { it.sourceType == orbitSource }.map { it.id }

private fun BookOrbitQueue.writableSession() = checkNotNull(session).also {
    check(!it.readOnlyKey) { READ_ONLY_KEY }
    check(!it.librarySync.needsChoice)
}
