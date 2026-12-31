package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

/** Membership edits and Undo use the same live list snapshots as the caller. */
class ListMembershipActions(
    private val store: UserListStore,
    private val serverLists: ServerListStores,
    serverWantToRead: ServerWantToRead,
    private val scope: CoroutineScope,
    private val lists: StateFlow<List<UserList>>,
    private val shelves: StateFlow<List<ServerShelf>?>,
) {
    var catalog: Map<String, ReadableItem> = emptyMap()
    private val mirror = WantToReadMirror(serverWantToRead, scope) { id -> catalog[id] }

    fun setInList(
        list: UserList,
        items: List<ReadableItem>,
        inList: Boolean,
        additions: List<ReadableItem> = emptyList(),
        onFailure: (String) -> Unit = {},
    ) {
        serverLists.forList(list)?.let { server ->
            scope.launchShelfChange(server, onFailure) { server.setInShelf(list.id, items, inList) }
            return
        }
        scope.launch {
            if (inList) store.addItems(list.id, items) else store.removeItems(list.id, items.map(ReadableItem::id))
        }
        if (list.kind == UserListKind.WantToRead) {
            mirror.change(list, items, added = inList, onFailure = onFailure, additions = additions)
        }
    }

    /** The editor's Done. A shelf saves its name and removals on the server and its order here. */
    fun applyDraft(draft: UserListDraft, onServerSaved: () -> Unit = {}, onFailure: (String) -> Unit = {}): Job? {
        if (draft.isOnServer) {
            val server = shelves.value?.firstOrNull { it.id == draft.listId }?.let { serverLists.forKind(it.sourceType, it.kind) }
            return if (server == null) {
                onFailure("This list is unavailable")
                null
            } else scope.launchShelfChange(server, onFailure) {
                if (!draft.nameLocked) server.rename(draft.listId, draft.name)
                server.removeFromShelf(draft.listId, draft.removedItemIds)
                if (draft.isServerShelf) server.setOrder(draft.listId, draft.order) else server.reorder(draft.listId, draft.itemIds)
                onServerSaved()
            }
        }
        return scope.launch {
            store.updateDetails(draft.listId, draft.name, draft.description)
            store.setOrder(draft.listId, draft.order)
            if (draft.removedItemIds.isNotEmpty()) store.removeItems(draft.listId, draft.removedItemIds.toList())
            store.reorder(draft.listId, draft.itemIds)
            lists.value.firstOrNull { it.id == draft.listId && it.kind == UserListKind.WantToRead }?.let { wantToRead ->
                val removed = draft.removedItemIds.mapNotNull(catalog::get)
                if (removed.isNotEmpty()) mirror.change(wantToRead, removed, added = false, onFailure = onFailure)?.join()
            }
        }
    }

    /** Undo can be tapped while the removal is still in flight. */
    fun changeBooks(change: ListBookChange, onFailure: (String) -> Unit): () -> Unit {
        val list = change.list
        val originalIds = shelves.value?.firstOrNull { it.id == list.id }?.itemIds ?: change.before.itemIds
        val mirrored = if (list.kind == UserListKind.WantToRead) change.removed.mapNotNull { catalog[it.itemId] } else emptyList()
        val saved = applyDraft(change.after, onFailure = onFailure) ?: return {}
        return {
            scope.launch {
                saved.join()
                val server = serverLists.forList(list)
                when {
                    server != null -> scope.launchShelfChange(server, onFailure) { change.undo(server, originalIds) }
                    change.before.isOnServer -> onFailure("This list is unavailable")
                    else -> {
                        change.undo(store)
                        if (mirrored.isNotEmpty()) {
                            val beforeUndo = list.copy(entries = list.entries.filterNot { it.itemId in change.after.removedItemIds })
                            mirror.change(beforeUndo, mirrored, added = true, onFailure = onFailure)
                        }
                    }
                }
            }
        }
    }
}

/** Membership, creation and deletion all report shelf failures the same way. */
fun CoroutineScope.launchShelfChange(server: ServerShelfStore, onFailure: (String) -> Unit, change: suspend () -> Unit): Job =
    launchListChange(
        onError = { error -> onFailure(shelfChangeFailedMessage(server.sourceType.displayName(), error)) },
        change = change,
    )

internal fun CoroutineScope.launchListChange(onError: (Exception) -> Unit, change: suspend () -> Unit): Job = launch {
    runSuspendCatching { change() }.onFailure { error ->
        if (error !is Exception) throw error
        onError(error)
    }
}
