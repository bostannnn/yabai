package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.database.dao.ServerListDao
import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.database.entity.ServerListItemEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.decodeListRules
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** A list as its server keeps it: a shelf with no order of its own (Grimmory), or a reading list in order (Kavita). */
data class RemoteShelf(
    val remoteId: String,
    val name: String,
    val icon: String? = null,
    val iconType: String? = null,
    val isPublic: Boolean = false,
    /** False for someone else's public shelf. */
    val isOwned: Boolean = true,
    /** The server's own sort for it ("title", "addedOn"), which a new shelf's order starts from. */
    val sortField: String? = null,
    val itemCount: Int = 0,
    /** A magic shelf's rules in the app's own text ([ListRules.encode]); null when it has none the app can read. */
    val rules: String? = null,
    /** A Kavita reading list's first and last year; null when the server gives none. */
    val startYear: Int? = null,
    val endYear: Int? = null,
)

/** A list a refresh read, with its books as the app's item ids; null when they weren't read with it. */
data class RemoteShelfContents(
    val shelf: RemoteShelf,
    val itemIds: List<String>?,
)

/**
 * One source's shelves on its server, behind that source's own session (the app implements it
 * for Grimmory). Every call throws when the server refuses or can't be reached.
 */
interface ServerShelfClient {
    val sourceType: SourceType

    /** Whether the server keeps its lists in an order (Kavita's reading lists), which the app shows and can change. */
    val isOrdered: Boolean
        get() = false

    /** What its lists are: shelves, reading lists, magic shelves or collections. */
    val kind: UserListKind
        get() = if (isOrdered) UserListKind.ServerReadingList else UserListKind.ServerShelf

    /** Every shelf this user can see, with its books; null while the source is not connected. */
    suspend fun fetchShelves(): List<RemoteShelfContents>?

    suspend fun createShelf(name: String): RemoteShelf

    suspend fun renameShelf(shelf: RemoteShelf, name: String): RemoteShelf

    suspend fun deleteShelf(remoteId: String)

    /** Puts this source's books ([itemIds], the app's ids for them) on the shelf, or takes them off it. */
    suspend fun setOnShelf(remoteId: String, itemIds: List<String>, onShelf: Boolean)

    /** One list's books in its order, for a list whose books [fetchShelves] left out or that is being opened. */
    suspend fun fetchItems(remoteId: String): List<String>

    /** Moves a book of an ordered list from [fromPosition] to [toPosition] (0 first). */
    suspend fun move(remoteId: String, itemId: String, fromPosition: Int, toPosition: Int): Unit =
        error("This server keeps no order for its lists.")

    /** Makes a list whose books the server picks by [rules] (a magic shelf). */
    suspend fun createRuled(name: String, rules: ListRules): RemoteShelf =
        error("This server keeps no lists built from rules.")

    /** Renames a list built from rules and gives it [rules]. */
    suspend fun updateRuled(shelf: RemoteShelf, name: String, rules: ListRules): RemoteShelf =
        error("This server keeps no lists built from rules.")
}

/** A server's shelf as this device keeps it: the server's copy plus the order and Hide finished chosen here. */
data class ServerShelf(
    val id: String,
    val sourceType: SourceType,
    val remote: RemoteShelf,
    val order: UserListOrder,
    val hideFinished: Boolean,
    val itemIds: List<String>,
    /** A reading list in the server's order (Kavita's), not a shelf. */
    val isOrdered: Boolean = false,
    val kind: UserListKind = if (isOrdered) UserListKind.ServerReadingList else UserListKind.ServerShelf,
    val confirmedEmpty: Boolean = false,
) {
    val canDelete get() = sourceType.profile.canDeleteShelves
}

/**
 * A server's lists, cached for offline use. The store owns write acknowledgement and retries.
 */
interface ServerShelfStore {
    val sourceType: SourceType

    /** The kind of list it keeps: one store per server and kind. */
    val kind: UserListKind

    val shelves: Flow<List<ServerShelf>>

    /**
     * Reads every shelf from the server, unless the last try was under the cooldown ago ([force]
     * skips that). Nothing happens while the source is not connected; a failure throws and keeps
     * what was there.
     */
    suspend fun refresh(force: Boolean = false)

    /** Makes a shelf on the server with [items] on it and returns its id here. */
    suspend fun createShelf(name: String, items: List<ReadableItem> = emptyList()): String

    /** Makes a list the server fills by [rules] (a magic shelf) and returns its id here. */
    suspend fun createRuled(name: String, rules: ListRules): String

    /** Renames a list built from rules and gives it [rules], then reads its books again. */
    suspend fun updateRuled(listId: String, name: String, rules: ListRules)

    suspend fun rename(listId: String, name: String)

    suspend fun delete(listId: String): Unit = throw UnsupportedOperationException()

    /** Puts [items] on the shelf or takes them off; books from other sources are left out. */
    suspend fun setInShelf(listId: String, items: List<ReadableItem>, inShelf: Boolean)

    /** Takes books off the shelf by their item ids (the editor's removals). */
    suspend fun removeFromShelf(listId: String, itemIds: Collection<String>)

    /** Puts an ordered list's books in [orderedItemIds]' order on the server; books not named keep their places. */
    suspend fun reorder(listId: String, orderedItemIds: List<String>)

    /** Reads one list's books again, unless that was done under the cooldown ago ([force] skips that). */
    suspend fun refreshList(listId: String, force: Boolean = false)

    suspend fun setOrder(listId: String, order: UserListOrder)

    suspend fun setHideFinished(listId: String, hideFinished: Boolean)
}

/** How long a refresh of the shelves stands: opening Lists again within it reads nothing. */
const val ShelfRefreshCooldownMillis: Long = 5L * 60 * 1000

class RoomServerShelfStore(
    private val dao: ServerListDao,
    private val client: ServerShelfClient,
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
    private val now: () -> Long = System::currentTimeMillis,
    private val refreshCooldownMillis: Long = ShelfRefreshCooldownMillis,
) : ServerShelfStore {
    override val sourceType: SourceType = client.sourceType
    override val kind: UserListKind = client.kind

    // A refresh replaces a whole kind or list. Keep its snapshot and Room write together
    // with respect to every edit of this store, including the server round trip.
    private val refreshLock = Mutex()
    private var lastRefreshAttemptAt: Long? = null
    private val listRefreshedAt = java.util.concurrent.ConcurrentHashMap<String, Long>()

    override val shelves: Flow<List<ServerShelf>> =
        dao.observeShelves(sourceType, kind, ioDispatcher)

    override suspend fun refresh(force: Boolean) = refreshLock.withLock {
        val at = now()
        val last = lastRefreshAttemptAt
        if (!force && last != null && at - last < refreshCooldownMillis) return@withLock
        // A failed try waits out the cooldown too, so an offline server isn't asked on every visit.
        lastRefreshAttemptAt = at
        val contents = client.fetchShelves() ?: return@withLock
        val kept = io { dao.getLists(sourceType.name, kind.name).associateBy(ServerListEntity::id) }
        // A list read without its books keeps the ones held here, unless its count says they changed.
        val fetched = mutableListOf<String>()
        val itemsByList = contents.associate { (shelf, itemIds) ->
            val id = serverListId(sourceType, kind, shelf.remoteId)
            val ids = itemIds ?: io { dao.getItems(id) }.map(ServerListItemEntity::itemId).takeIf { held ->
                // An omitted count also arrives as zero. It cannot confirm an empty cache.
                kept[id] != null && held.isNotEmpty() && held.size == shelf.itemCount
            } ?: client.fetchItems(shelf.remoteId).also { fetched += id }
            id to ids
        }
        io {
            val items = mutableListOf<ServerListItemEntity>()
            val lists = contents.map { (shelf, _) ->
                val id = serverListId(sourceType, kind, shelf.remoteId)
                val ids = itemsByList.getValue(id).distinct()
                ids.mapIndexedTo(items) { index, itemId -> ServerListItemEntity(id, itemId, index) }
                shelf.toEntity(id, sourceType, kind, kept[id], at).withMembershipSize(ids.size)
            }
            dao.replaceKind(sourceType.name, kind.name, lists, items)
        }
        fetched.forEach { id -> listRefreshedAt[id] = at }
    }

    override suspend fun refreshList(listId: String, force: Boolean) = refreshLock.withLock {
        refreshListLocked(listId, force)
    }

    private suspend fun refreshListLocked(listId: String, force: Boolean) {
        val at = now()
        val last = listRefreshedAt[listId]
        if (!force && last != null && at - last < refreshCooldownMillis) return
        val list = io { dao.getList(listId) } ?: return
        val itemIds = client.fetchItems(list.remoteId)
        io {
            val ids = itemIds.distinct()
            dao.replaceItems(listId, ids)
            val updated = list.withMembershipSize(ids.size)
            if (updated != list) dao.upsertList(updated)
        }
        listRefreshedAt[listId] = at
    }

    override suspend fun reorder(listId: String, orderedItemIds: List<String>) = refreshLock.withLock {
        if (!client.isOrdered) return@withLock
        val list = io { dao.getList(listId) } ?: return@withLock
        val current = io { dao.getItems(listId) }.map(ServerListItemEntity::itemId).toMutableList()
        val target = fullOrder(current, orderedItemIds)
        target.forEachIndexed { index, itemId ->
            if (current[index] == itemId) return@forEachIndexed
            val from = current.indexOf(itemId)
            client.move(list.remoteId, itemId, fromPosition = from, toPosition = index)
            current.removeAt(from)
            current.add(index, itemId)
            // Kept as each move lands, so a failure part way leaves what the server holds.
            io { dao.replaceItems(listId, current.toList()) }
        }
    }

    override suspend fun createShelf(name: String, items: List<ReadableItem>): String = refreshLock.withLock {
        val shelf = client.createShelf(name.trim())
        val id = serverListId(sourceType, kind, shelf.remoteId)
        val created = shelf.toEntity(id, sourceType, kind, kept = null, atEpochMillis = now())
        io { dao.upsertList(created.withConfirmedTotal(shelf.itemCount)) }
        // The shelf is kept before its books go on it, so a failure there still leaves it listed.
        changeShelf(id, items.ownIds(), onShelf = true)
        id
    }

    override suspend fun createRuled(name: String, rules: ListRules): String = refreshLock.withLock {
        val shelf = client.createRuled(name.trim(), rules)
        val id = serverListId(sourceType, kind, shelf.remoteId)
        io { dao.upsertList(shelf.toEntity(id, sourceType, kind, kept = null, atEpochMillis = now())) }
        // The server picks the books; a failure reading them leaves the list, which a refresh fills.
        runSuspendCatching { refreshListLocked(id, force = true) }
        id
    }

    override suspend fun updateRuled(listId: String, name: String, rules: ListRules) = refreshLock.withLock {
        val list = io { dao.getList(listId) } ?: return@withLock
        val updated = client.updateRuled(list.toRemote(), name.trim().ifEmpty { list.name }, rules)
        io { dao.getList(listId)?.let { dao.upsertList(it.copy(name = updated.name, rules = updated.rules)) } }
        refreshListLocked(listId, force = true)
    }

    override suspend fun rename(listId: String, name: String) = refreshLock.withLock {
        val list = io { dao.getList(listId) } ?: return@withLock
        val trimmed = name.trim()
        if (trimmed.isEmpty() || trimmed == list.name) return@withLock
        val renamed = client.renameShelf(list.toRemote(), trimmed)
        io { dao.getList(listId)?.let { dao.upsertList(it.copy(name = renamed.name)) } }
        Unit
    }

    override suspend fun delete(listId: String) = refreshLock.withLock {
        val list = io { dao.getList(listId) } ?: return@withLock
        client.deleteShelf(list.remoteId)
        io { dao.deleteList(listId) }
    }

    override suspend fun setInShelf(listId: String, items: List<ReadableItem>, inShelf: Boolean) = refreshLock.withLock {
        changeShelf(listId, items.ownIds(), inShelf)
    }

    private fun List<ReadableItem>.ownIds() = filter { it.sourceType == sourceType }.map(ReadableItem::id)

    override suspend fun removeFromShelf(listId: String, itemIds: Collection<String>) = refreshLock.withLock {
        changeShelf(listId, itemIds.toList(), onShelf = false)
    }

    private suspend fun changeShelf(listId: String, itemIds: List<String>, onShelf: Boolean) {
        val ids = itemIds.distinct()
        if (ids.isEmpty()) return
        val list = io { dao.getList(listId) } ?: return
        // Reading lists accept one issue at a time. Flush the confirmed prefix even if the next
        // request fails, without making Room reread the entire list for every addition.
        val accepted = mutableListOf<String>()
        try {
            if (client.isOrdered && onShelf) {
                ids.forEach { id ->
                    currentCoroutineContext().ensureActive()
                    client.setOnShelf(list.remoteId, listOf(id), onShelf = true)
                    accepted += id
                }
            } else {
                client.setOnShelf(list.remoteId, ids, onShelf)
                accepted += ids
            }
        } finally {
            if (accepted.isNotEmpty()) withContext(NonCancellable) {
                io { dao.applyMembershipChange(list, accepted, onShelf) }
            }
        }
        currentCoroutineContext().ensureActive()
    }

    override suspend fun setOrder(listId: String, order: UserListOrder) = updateLocal(listId) {
        it.copy(orderMode = order.name)
    }

    override suspend fun setHideFinished(listId: String, hideFinished: Boolean) = updateLocal(listId) {
        it.copy(hideFinished = hideFinished)
    }

    private suspend fun updateLocal(listId: String, change: (ServerListEntity) -> ServerListEntity) = refreshLock.withLock {
        io { dao.getList(listId)?.let { dao.upsertList(change(it)) } }
        Unit
    }

    private suspend fun <T> io(block: () -> T): T = withContext(ioDispatcher) { block() }
}

/** "grimmory:shelf:3", "kavita:shelf:4": a server list's id here, from its source and its id on the server. */
fun serverShelfId(sourceType: SourceType, remoteId: String): String = "${sourceType.name.lowercase()}:shelf:$remoteId"

/**
 * A server list's id here: shelves and reading lists as [serverShelfId] made them (so lists kept
 * before keep their ids), "grimmory:magic:5" and "kavita:collection:2" for the kinds that came later.
 */
fun serverListId(sourceType: SourceType, kind: UserListKind, remoteId: String): String = when (kind) {
    UserListKind.ServerMagicShelf -> "${sourceType.name.lowercase()}:magic:$remoteId"
    UserListKind.ServerCollection -> "${sourceType.name.lowercase()}:collection:$remoteId"
    else -> serverShelfId(sourceType, remoteId)
}

/**
 * The shelf as a list: its books are the library's items on it, so a book that left the library
 * leaves it too. Each entry keeps the id the server's list holds, so a collection's book series
 * (looked up as its first book, see [listItemsById]) still names its series when it is taken off.
 */
fun ServerShelf.toUserList(itemsById: Map<String, ReadableItem>): UserList = UserList(
    id = id,
    name = remote.name,
    description = null,
    kind = kind,
    order = order,
    hideFinished = hideFinished,
    createdAtEpochMillis = 0L,
    updatedAtEpochMillis = 0L,
    lastOpenedAtEpochMillis = 0L,
    entries = itemIds.mapNotNull { itemId -> itemsById[itemId]?.let { item -> itemId to item } }.mapIndexed { index, (itemId, item) ->
        item.toUserListEntry(position = index, addedAtEpochMillis = item.addedAtEpochMillis ?: 0L).copy(itemId = itemId)
    },
    server = ServerListRef(sourceType, remote.remoteId, remote.isOwned,
        hasHiddenBooks = sourceType == SourceType.BOOKORBIT &&
            (remote.itemCount > itemIds.size || itemIds.any { it !in itemsById }),
        memberCount = maxOf(remote.itemCount, itemIds.size).takeIf { it > 0 || confirmedEmpty },
    ),
    smart = remote.rules?.let(::decodeListRules)?.let { rules -> SmartListSpec(rules) },
    startYear = remote.startYear,
    endYear = remote.endYear,
)

/** A new shelf starts in the order its server sorts it by: by date added when it says so, else by title. */
internal fun initialShelfOrder(sortField: String?): UserListOrder =
    if (sortField?.contains("added", ignoreCase = true) == true) UserListOrder.DateAdded else UserListOrder.Title

fun RemoteShelf.toEntity(
    id: String,
    sourceType: SourceType,
    kind: UserListKind,
    kept: ServerListEntity?,
    atEpochMillis: Long,
): ServerListEntity {
    val isOrdered = kind == UserListKind.ServerReadingList
    return ServerListEntity(
        id = id,
        sourceType = sourceType.name,
        kind = kind.name,
        remoteId = remoteId,
        name = name,
        icon = icon,
        iconType = iconType,
        isPublic = isPublic,
        isOwned = isOwned,
        remoteSortField = sortField,
        remoteItemCount = itemCount,
        orderMode = if (isOrdered) UserListOrder.Custom.name else kept?.orderMode ?: initialShelfOrder(sortField).name,
        hideFinished = kept?.hideFinished ?: false,
        syncedAtEpochMillis = atEpochMillis,
        rules = rules,
        startYear = startYear,
        endYear = endYear,
    )
}

private fun ServerListEntity.toRemote(): RemoteShelf = RemoteShelf(
    remoteId = remoteId,
    name = name,
    icon = icon,
    iconType = iconType,
    isPublic = isPublic,
    isOwned = isOwned,
    sortField = remoteSortField,
    itemCount = remoteItemCount.coerceAtLeast(0),
    rules = rules,
    startYear = startYear,
    endYear = endYear,
)

internal fun ServerListEntity.toModelOrNull(items: List<ServerListItemEntity>): ServerShelf? {
    val listKind = UserListKind.entries.firstOrNull { it.name == kind } ?: UserListKind.ServerShelf
    val ordered = listKind == UserListKind.ServerReadingList
    return ServerShelf(
        id = id,
        sourceType = SourceType.entries.firstOrNull { it.name == sourceType } ?: return null,
        remote = toRemote(),
        order = if (ordered) {
            UserListOrder.Custom
        } else {
            UserListOrder.entries.firstOrNull { it.name == orderMode }?.takeIf { it != UserListOrder.Custom } ?: UserListOrder.Title
        },
        hideFinished = hideFinished,
        itemIds = items.sortedBy(ServerListItemEntity::position).map(ServerListItemEntity::itemId),
        isOrdered = ordered,
        kind = listKind,
        confirmedEmpty = isConfirmedEmpty,
    )
}

/**
 * The whole list in the order wanted: the books named in [ordered] fill the places books named
 * there held, in that order; a book not named (one the library doesn't hold) keeps its place.
 */
internal fun fullOrder(current: List<String>, ordered: List<String>): List<String> {
    val named = ordered.filter { it in current }.distinct()
    val namedSet = named.toHashSet()
    val queue = ArrayDeque(named)
    return current.map { itemId -> if (itemId in namedSet) queue.removeFirst() else itemId }
}

/** One store per server that keeps lists: Kavita's reading lists, Grimmory's shelves. */
class ServerListStores(val all: List<ServerShelfStore>) {
    /** The store that keeps [list] (its server and kind), or null for a list on this device. */
    fun forList(list: UserList): ServerShelfStore? = forKind(list.server?.sourceType, list.kind)

    fun forKind(sourceType: SourceType?, kind: UserListKind): ServerShelfStore? =
        all.firstOrNull { store -> store.sourceType == sourceType && store.kind == kind }

    /** The store a new list made on [sourceType] by hand goes to: its shelves or its reading lists. */
    fun forNewList(sourceType: SourceType?): ServerShelfStore? = all.firstOrNull { store ->
        store.sourceType == sourceType && (store.kind == UserListKind.ServerShelf || store.kind == UserListKind.ServerReadingList)
    }

    fun forRefresh(fromBook: Boolean) = all.filter { !fromBook || it.sourceType.profile.refreshListsOnBook }

    /** Every server's lists together. */
    val lists: Flow<List<ServerShelf>> = combine(all.map(ServerShelfStore::shelves)) { perServer -> perServer.flatMap { it } }
}
