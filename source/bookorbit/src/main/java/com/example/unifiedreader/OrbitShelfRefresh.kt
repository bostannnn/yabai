package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.lists.RemoteShelf
import com.example.unifiedreader.feature.lists.ShelfRefreshCooldownMillis
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.serverShelfId
import com.example.unifiedreader.feature.lists.toEntity

internal class OrbitShelfRefresh(private val edits: BookOrbitListEdits, private val membership: OrbitMembership) {
    private val dao = edits.database.serverListDao()
    private val queue = edits.queue
    private val sourceType = orbitSource
    private val kind = UserListKind.ServerShelf
    private var lastAttempt: Pair<String, Long>? = null

    fun reset() {
        lastAttempt = null
    }

    suspend fun refreshShelves(session: BookOrbitStoredSession, force: Boolean): Boolean {
        val now = System.currentTimeMillis()
        val last = lastAttempt
        if (!force && last?.first == session.listOwner && now - last.second < ShelfRefreshCooldownMillis) return false
        lastAttempt = session.listOwner to now
        val shelves = queue.run(session) { it.collections.index(session).owned.map { it.shelf() } }
        val ids = shelves.mapTo(hashSetOf()) { it.remoteId }
        edits.write(session) {
            edits.claimCache(session)
            dao.getLists(sourceType.name, kind.name).filterNot { it.remoteId in ids }.forEach { drop(session, it.id) }
        }
        // Only a complete index proves deletion. Each validated set of pages commits independently.
        for (shelf in shelves) runSuspendCatching { pull(session, shelf) }
        return true
    }

    suspend fun refreshList(listId: String, force: Boolean) {
        val session = queue.session?.takeUnless { it.librarySync.needsChoice } ?: return
        val row = shelf(session, listId) ?: return
        if (force || System.currentTimeMillis() - row.syncedAtEpochMillis >= ShelfRefreshCooldownMillis) {
            runSuspendCatching {
                pull(session, RemoteShelf(row.remoteId, row.name, row.icon, isPublic = row.isPublic, sortField = "added"))
            }
        }
    }

    private suspend fun pull(session: BookOrbitStoredSession, shelf: RemoteShelf) {
        val id = serverShelfId(sourceType, shelf.remoteId)
        // Edits committed during this request have their own push waiting for the lock.
        val retry = edits.pending(session, id)
        val members = queue.run(session) { it.checkedMembers(session, shelf.remoteId.toLong(), retry) }
        edits.write(session) {
            requireOrbit(edits.ownsCache(session))
            edits.checkRemovals(retry, members)
            val count = edits.overlay(session, id, members, edits.pending(session, id))
            val remote = shelf.copy(itemCount = count)
            dao.upsertList(remote.toEntity(id, sourceType, kind, dao.getList(id), System.currentTimeMillis()))
        }
        shelf(session, id)?.let { membership.push(session, it, retry, members) }
    }

    private fun drop(session: BookOrbitStoredSession, listId: String) {
        edits.pending(session, listId).forEach { edits.settle(it) }
        dao.deleteList(listId)
    }

    fun shelf(session: BookOrbitStoredSession, id: String): ServerListEntity? = dao.getList(id)?.takeIf {
        edits.ownsCache(session) && it.sourceType == sourceType.name && it.kind == kind.name && it.isOwned
    }
}

// Only absence confirms a DELETE. If the book is back, show the server membership
// and wait for a fresh removal in Lists. Never replay a possibly delivered DELETE.
private fun BookOrbitListEdits.checkRemovals(retry: List<OrbitListEdit>, members: OrbitMembers) {
    val present = members.visible.toHashSet() + members.hidden
    for (edit in retry) {
        if (!edit.uncertain || !isCurrent(edit)) continue
        if (edit.itemId !in present) {
            settle(edit)
        } else if (!edit.stillPresent) {
            settings.upsertSetting(edit.row.copy(value = "!" + edit.row.value.drop(1)))
        }
    }
}
