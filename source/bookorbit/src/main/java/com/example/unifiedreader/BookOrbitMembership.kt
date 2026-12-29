package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.database.entity.ServerListItemEntity
import com.example.unifiedreader.core.model.runSuspendCatching

/** Called in the same Room transaction as the shelf snapshot. Leave gaps for pending removals. */
internal fun BookOrbitListEdits.overlay(
    session: BookOrbitStoredSession, id: String, members: OrbitMembers, pending: List<OrbitListEdit>,
): Int {
    val dao = database.serverListDao()
    val selected = selectedItems(session, members.visible + pending.map { it.itemId })
    val positions = members.visible.filter { it in selected }.withIndex().associate { it.value to it.index }.toMutableMap()
    var next = positions.size
    val hidden = members.hidden.size + members.visible.size - positions.size
    for (edit in pending) {
        if (edit.itemId !in selected || !session.selected(edit.library) || edit.itemId in members.hidden) continue
        if (!edit.added) positions.remove(edit.itemId)
        else if (edit.itemId !in positions) positions[edit.itemId] = next++
    }
    dao.deleteAllItems(id)
    dao.upsertItems(positions.map { (item, position) -> ServerListItemEntity(id, item, position) })
    return positions.size + hidden
}

/** A re-add before acknowledgement cancels the removal. If a DELETE is already on the wire,
 * keep the compensating addition until a pull verifies the outcome. */
internal class OrbitMembership(private val edits: BookOrbitListEdits) {
    private val dao = edits.database.serverListDao()
    private val queue = edits.queue
    // Access only inside Room transactions.
    private val sending = mutableSetOf<OrbitListEdit>()

    fun change(
        session: BookOrbitStoredSession, row: ServerListEntity, ids: Collection<String>, added: Boolean,
    ): List<OrbitListEdit> {
        val id = row.id
        val held = dao.getItems(id).associateBy { it.itemId }
        val selected = edits.selectedItems(session, ids)
        val delta = ids.distinct().filter { it in selected && (it in held) != added }
        if (delta.isEmpty()) return emptyList()
        val at = System.currentTimeMillis()
        val pending = edits.pending(session, id).associateBy { it.itemId }
        var next = nextPosition(held.values, pending.values)
        val fresh = mutableListOf<OrbitListEdit>()
        val restored = mutableListOf<ServerListItemEntity>()
        for (item in delta) {
            val old = pending[item]
            val undo = added && old?.added == false
            if (added) restored += ServerListItemEntity(id, item, old?.position?.takeIf { undo } ?: next++)
            if (undo && old !in sending) {
                edits.settle(old)
            } else {
                val change = OrbitListChange(item, selected.getValue(item).libraryId, added, at, held[item]?.position)
                val edit = edits.put(session, id, change)
                if (edit != null) fresh += edit
            }
        }
        if (added) dao.upsertItems(restored) else delta.chunked(LIST_BATCH_SIZE).forEach { dao.deleteItems(id, it) }
        dao.upsertList(row.copy(remoteItemCount = row.remoteItemCount + if (added) delta.size else -delta.size))
        return fresh
    }

    suspend fun push(
        session: BookOrbitStoredSession, row: ServerListEntity, delta: List<OrbitListEdit>, verified: OrbitMembers? = null,
    ) {
        for ((added, batch) in delta.groupBy { it.added }) {
            if (queue.session?.readOnlyKey != false || queue.session?.queueHeld != false) return
            val remote = row.remoteId.toLong()
            runSuspendCatching {
                val current = batch.filter(edits::isCurrent)
                if (current.isEmpty()) return@runSuspendCatching
                val members = verified ?: if (added) null else queue.run(session) { it.collections.members(session, remote) }
                val changes = prepare(session, current, members, added)
                if (changes.isEmpty()) return@runSuspendCatching
                try {
                    // A retry of a removal requires another verified pull, even on a backup address.
                    queue.run(session, replay = added) {
                        edits.checkSelection(session)
                        it.collections.applyChanges(session, remote, changes, added)
                    }
                    edits.write(session) { changes.forEach { edits.settle(it) } }
                } finally {
                    edits.database.runInTransaction(Runnable { sending.removeAll(changes.toSet()) })
                }
            }
        }
    }

    private fun nextPosition(held: Collection<ServerListItemEntity>, pending: Collection<OrbitListEdit>) =
        maxOf(held.maxOfOrNull { it.position } ?: -1, pending.mapNotNull { it.position }.maxOrNull() ?: -1) + 1

    private suspend fun prepare(
        session: BookOrbitStoredSession, current: List<OrbitListEdit>, members: OrbitMembers?, added: Boolean,
    ): List<OrbitListEdit> {
        val held = members?.visible?.toHashSet()
        val changes = mutableListOf<OrbitListEdit>()
        edits.write(session) {
            if (!edits.ownsCache(session)) return@write
            val selected = edits.selectedItems(session, current.map { it.itemId })
            for (edit in current) {
                val eligible = edits.isCurrent(edit) && session.selected(edit.library)
                if (!eligible || edit.itemId !in selected || edit.itemId in members?.hidden.orEmpty()) continue
                if (held != null && (edit.itemId in held) == added) edits.settle(edit)
                else changes += edit
            }
            sending.addAll(changes)
        }
        return changes
    }
}
