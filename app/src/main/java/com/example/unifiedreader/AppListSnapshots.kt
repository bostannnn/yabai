package com.example.unifiedreader

import com.example.unifiedreader.feature.lists.ListCacheOwner
import com.example.unifiedreader.feature.lists.ServerListStores
import com.example.unifiedreader.feature.lists.ServerShelf
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.flow.onStart
import kotlinx.coroutines.flow.stateIn

internal class ListSnapshot(
    val owners: List<String?>,
    val lists: List<UserList> = emptyList(),
    val shelves: List<ServerShelf>? = null,
)

/** Tag both tables together. Never pair a new owner with a replay from either old subscription. */
@OptIn(ExperimentalCoroutinesApi::class)
internal class AppListSnapshots(
    private val sources: List<ListCacheOwner>,
    local: Flow<List<UserList>>,
    remote: Flow<List<ServerShelf>?>,
    scope: CoroutineScope,
    invalidatePage: () -> Unit,
) {
    constructor(store: UserListStore, servers: ServerListStores, scope: CoroutineScope, invalidatePage: () -> Unit) :
        this(servers.all.filterIsInstance<ListCacheOwner>(), store.lists, servers.lists, scope, invalidatePage)

    private val owners = if (sources.isEmpty()) flowOf(emptyList()) else {
        combine(sources.map { it.cacheOwners }) { it.toList() }.distinctUntilChanged()
    }
    private val empty = ListSnapshot(emptyList())
    private var subscribed = false
    val state = owners.onEach {
        if (subscribed) {
            retained = null
            invalidatePage()
        }
        subscribed = true
    }.flatMapLatest { ids ->
        combine(local, remote.onStart { emit(null) }) { lists, shelves ->
            ListSnapshot(ids, lists, shelves)
        }.onStart { emit(ListSnapshot(ids)) }
    }.stateIn(scope, SharingStarted.Eagerly, empty)

    val lists = state.map { it.lists }.stateIn(scope, SharingStarted.Eagerly, empty.lists)
    val shelves = state.map { it.shelves }.stateIn(scope, SharingStarted.Eagerly, empty.shelves)

    // Credentials can change before Room or the lifecycle collector gets its next turn.
    fun current(snapshot: ListSnapshot): ListSnapshot {
        val stale = sources.indices.any { index ->
            val owner = snapshot.owners.getOrNull(index)
            owner != null && owner != sources[index].activeOwner
        }
        return if (stale || snapshot.owners != state.value.owners) empty else snapshot
    }

    var retained: ListsCatalogData? = null
        get() = field?.forOwners(current(state.value).owners)
}
