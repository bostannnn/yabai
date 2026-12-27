package com.example.unifiedreader.feature.lists

import kotlinx.coroutines.flow.first

/** The toast owns the actual entries until Undo expires, even when the catalog no longer has them. */
class ListBookChange(val list: UserList, picked: Set<String>, remove: Boolean) {
    val before = list.toDraft()
    val removed = if (remove) list.entries.filter { it.itemId in picked } else emptyList()
    val after = if (remove) {
        before.copy(itemIds = before.itemIds.filterNot { it in picked }, removedItemIds = removed.mapTo(mutableSetOf()) { it.itemId })
    } else {
        before.copy(
            itemIds = before.itemIds.filter { it in picked } + before.itemIds.filterNot { it in picked },
            order = UserListOrder.Custom,
        )
    }

    suspend fun undo(store: UserListStore) {
        if (removed.isEmpty()) {
            store.setOrder(list.id, before.order)
            store.reorder(list.id, before.itemIds)
        } else {
            store.restoreEntries(list, removed)
        }
    }

    suspend fun undo(store: ServerShelfStore, originalIds: List<String>) {
        if (removed.isNotEmpty()) {
            store.setInShelf(list.id, removed.map(UserListEntry::asReadableItem), inShelf = true)
            // A server can accept the request but skip individual books. Reorder only what came back.
            store.refreshList(list.id, force = true)
        }
        if (before.isServerShelf) store.setOrder(list.id, before.order) else store.reorder(list.id, originalIds)
        if (removed.isNotEmpty()) {
            val current = store.shelves.first().firstOrNull { it.id == list.id } ?: error("This list is unavailable")
            val restored = current.itemIds.toHashSet()
            val missing = removed.filterNot { it.itemId in restored }
            check(missing.isEmpty()) { "Could not restore " + missing.joinToString(limit = 3) { it.title } }
        }
    }
}
