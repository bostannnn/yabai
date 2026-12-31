package com.example.unifiedreader

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.lists.FinishedList
import com.example.unifiedreader.feature.lists.ListBookChange
import com.example.unifiedreader.feature.lists.ListMembershipActions
import com.example.unifiedreader.feature.lists.ListPreference
import com.example.unifiedreader.feature.lists.ListPreferencesStore
import com.example.unifiedreader.feature.lists.ListsChoices
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.ListsPlaceChoice
import com.example.unifiedreader.feature.lists.ListsShowing
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.QueuedWantToRead
import com.example.unifiedreader.feature.lists.WantToReadChanges
import com.example.unifiedreader.feature.lists.RoomListPreferencesStore
import com.example.unifiedreader.feature.lists.RoomUserListStore
import com.example.unifiedreader.feature.lists.ServerListStores
import com.example.unifiedreader.feature.lists.ServerShelfStore
import com.example.unifiedreader.feature.lists.SmartListDraft
import com.example.unifiedreader.feature.lists.SmartListSpec
import com.example.unifiedreader.feature.lists.ServerWantToRead
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListDraft
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.UserListStore
import com.example.unifiedreader.feature.lists.launchShelfChange
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.components.SingletonComponent
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

/** The user's lists and the servers' (Kavita's reading lists and collections, Grimmory's magic shelves and shelves); kept out of [AppModule], which should not grow. */
@Module
@InstallIn(SingletonComponent::class)
object AppListsModule {
    @Provides
    @Singleton
    fun provideUserListStore(
        database: UnifiedReaderDatabase,
        mirrors: Set<@JvmSuppressWildcards QueuedWantToRead>,
        @ApplicationScope scope: CoroutineScope,
    ): UserListStore = RoomUserListStore(database.userListDao(), changes = WantToReadChanges(database, mirrors, scope))

    @Provides
    @Singleton
    fun provideServerListStores(
        sources: Map<SourceType, @JvmSuppressWildcards List<ServerShelfStore>>,
    ): ServerListStores = ServerListStores(
        SourceType.entries.flatMap { source -> sources[source].orEmpty() },
    )

    @Provides
    @Singleton
    fun provideListPreferencesStore(
        database: UnifiedReaderDatabase,
    ): ListPreferencesStore = RoomListPreferencesStore(dao = database.listPreferenceDao())
}

/** Exposes local and server lists and delegates changes to the store that owns each list. */
@HiltViewModel
class AppListsViewModel @Inject constructor(
    private val store: UserListStore,
    private val serverLists: ServerListStores,
    serverWantToRead: ServerWantToRead,
    private val listPreferences: ListPreferencesStore,
    orbitStore: BookOrbitCredentialStore? = null,
    reader: ReaderSessionStore? = null,
) : ViewModel() {
    internal val wantedSources: (List<ReadableItem>, Set<SourceType>) -> Set<SourceType> =
        if (orbitStore != null && reader != null) BookOrbitWantedSources(orbitStore, reader)::forItems
        else { _, connected -> connected }

    /** Where the Lists screen is; kept here so it is still there after a book from a list closes. */
    val routeState = ListsRouteState()

    internal val snapshots = AppListSnapshots(store, serverLists, viewModelScope) {
        routeState.openListSnapshot = null
    }
    internal val catalogData get() = snapshots.retained

    /** Books Keep the next 3 downloaded has queued in this run of the app, so each is asked for once. */
    val keepDownloadedAsked: MutableSet<String> = HashSet()

    val lists = snapshots.lists
    val shelves = snapshots.shelves
    private val membership = ListMembershipActions(store, serverLists, serverWantToRead, viewModelScope, lists, shelves)

    /** The last catalog shown, used to check whether a series still has a wanted book. */
    var catalog: Map<String, ReadableItem> by membership::catalog

    /** What this device keeps about each list (pinned, hidden, last opened), by list id. */
    val preferences: StateFlow<Map<String, ListPreference>> = listPreferences.preferences.stateIn(
        scope = viewModelScope,
        started = SharingStarted.Eagerly,
        initialValue = emptyMap(),
    )

    /** The Lists screen's choices: each place's kind, sort and Show as, and what it shows. */
    val choices: StateFlow<ListsChoices> = listPreferences.choices.stateIn(
        scope = viewModelScope,
        started = SharingStarted.Eagerly,
        initialValue = ListsChoices(),
    )

    fun setPinned(listIds: List<String>, pinned: Boolean) {
        viewModelScope.launch { listPreferences.setPinned(listIds, pinned) }
    }

    fun setHidden(listIds: List<String>, hidden: Boolean) {
        viewModelScope.launch { listPreferences.setHidden(listIds, hidden) }
    }

    /** A list's page opened: it leads its place's Recent. */
    fun markPageOpened(listId: String) {
        viewModelScope.launch { listPreferences.markOpened(listId) }
    }

    fun setPlaceChoice(filter: ListsFilter, choice: ListsPlaceChoice) {
        viewModelScope.launch { listPreferences.setPlaceChoice(filter, choice) }
    }

    fun setShowing(showing: ListsShowing) {
        viewModelScope.launch { listPreferences.setShowing(showing) }
    }

    /** The lists read to the end, as the journal keeps them; null until the database has answered. */
    val finishedLists: StateFlow<List<FinishedList>?> = store.finishedLists.stateIn(
        scope = viewModelScope,
        started = SharingStarted.Eagerly,
        initialValue = null,
    )

    fun recordFinished(finished: FinishedList) {
        viewModelScope.launch { store.recordFinished(finished) }
    }

    /** Reads every server's lists again unless that was done a few minutes ago; a failure keeps the last copy. */
    fun refreshShelves(fromBook: Boolean = false) {
        serverLists.forRefresh(fromBook).forEach { store -> quietly { store.refresh() } }
    }

    /** Reads one server list's books again as its page opens (at most every few minutes). */
    fun refreshList(list: UserList) {
        val store = serverLists.forList(list) ?: return
        quietly { store.refreshList(list.id) }
    }

    private fun quietly(read: suspend () -> Unit) {
        viewModelScope.launch {
            try {
                read()
            } catch (cancellation: CancellationException) {
                throw cancellation
            } catch (_: Exception) {
                // Offline or refused: what was kept from the last read still shows.
            }
        }
    }

    fun setInList(
        list: UserList,
        items: List<ReadableItem>,
        inList: Boolean,
        additions: List<ReadableItem> = emptyList(),
        onFailure: (String) -> Unit = {},
    ) = membership.setInList(list, items, inList, additions, onFailure)

    fun createList(name: String, items: List<ReadableItem>, onCreated: (String) -> Unit = {}) {
        viewModelScope.launch { onCreated(store.createList(name, items)) }
    }

    /**
     * Makes a smart list from [spec] in [order]: on this device, or, [onServer] given, as a list its
     * server fills by the rules (a Grimmory magic shelf), whose order is kept here.
     */
    fun createSmartList(
        name: String,
        spec: SmartListSpec,
        order: UserListOrder,
        onServer: SourceType? = null,
        onCreated: (String) -> Unit = {},
        onFailure: (String) -> Unit = {},
    ) {
        if (onServer == null) {
            viewModelScope.launch { onCreated(store.createSmartList(name, spec, order)) }
            return
        }
        val serverStore = serverLists.forKind(onServer, UserListKind.ServerMagicShelf) ?: return onFailure("Server unavailable")
        viewModelScope.launchShelfChange(serverStore, onFailure) {
            val id = serverStore.createRuled(name, spec.rules)
            serverStore.setOrder(id, order)
            onCreated(id)
        }
    }

    /**
     * The smart list editor's Create or Done: a new list goes to [createSmartList]; a magic shelf
     * saves its name and rules on its server first (its order here), a smart list here.
     */
    fun saveSmartDraft(
        draft: SmartListDraft,
        onCreated: (String) -> Unit = {},
        onServerSaved: () -> Unit = {},
        onFailure: (String) -> Unit = {},
    ) {
        val listId = draft.listId
        if (listId == null) {
            createSmartList(draft.name, draft.spec, draft.order, onServer = draft.onServer, onCreated = onCreated, onFailure = onFailure)
            return
        }
        val shelf = shelves.value?.firstOrNull { it.id == listId }
        val serverStore = shelf?.let { serverLists.forKind(it.sourceType, it.kind) }
        when {
            shelf == null && draft.onServer == null -> viewModelScope.launch {
                store.updateSmartList(listId, draft.name, draft.spec, draft.order)
            }
            serverStore == null -> onFailure("This magic shelf is unavailable")
            else -> viewModelScope.launchShelfChange(serverStore, onFailure) {
                serverStore.setOrder(listId, draft.order)
                serverStore.updateRuled(listId, draft.name, draft.savedRules)
                onServerSaved()
            }
        }
    }

    /** Whether [sourceType]'s server keeps lists built from rules (Grimmory's magic shelves). */
    fun keepsRuledLists(sourceType: SourceType): Boolean = serverLists.forKind(sourceType, UserListKind.ServerMagicShelf) != null

    /** Makes a list on [sourceType]'s server (a Kavita reading list, a Grimmory shelf) with [items] in it. */
    fun createServerList(
        sourceType: SourceType,
        name: String,
        items: List<ReadableItem>,
        onCreated: (String) -> Unit = {},
        onFailure: (String) -> Unit = {},
    ) {
        val store = serverLists.forNewList(sourceType) ?: return onFailure("Server unavailable")
        viewModelScope.launchShelfChange(store, onFailure) { onCreated(store.createShelf(name, items)) }
    }

    fun setOrder(list: UserList, order: UserListOrder) {
        viewModelScope.launch {
            serverLists.forList(list)?.setOrder(list.id, order) ?: store.setOrder(list.id, order)
        }
    }

    fun setHideFinished(list: UserList, hideFinished: Boolean) {
        viewModelScope.launch {
            serverLists.forList(list)?.setHideFinished(list.id, hideFinished)
                ?: store.setHideFinished(list.id, hideFinished)
        }
    }

    fun setKeepNextDownloaded(list: UserList, keep: Boolean) {
        viewModelScope.launch { store.setKeepNextDownloaded(list.id, keep) }
    }

    fun markOpened(listId: String) {
        viewModelScope.launch { store.markOpened(listId) }
    }

    fun applyDraft(draft: UserListDraft, onServerSaved: () -> Unit = {}, onFailure: (String) -> Unit = {}): Job? =
        membership.applyDraft(draft, onServerSaved, onFailure)

    fun changeBooks(change: ListBookChange, onFailure: (String) -> Unit): () -> Unit =
        membership.changeBooks(change, onFailure)

    fun deleteList(list: UserList, onFailure: (String) -> Unit = {}) {
        if (!list.canDelete) return
        serverLists.forList(list)?.let { serverStore ->
            viewModelScope.launchShelfChange(serverStore, onFailure) { serverStore.delete(list.id) }
            return
        }
        viewModelScope.launch { store.deleteList(list.id) }
    }
}
