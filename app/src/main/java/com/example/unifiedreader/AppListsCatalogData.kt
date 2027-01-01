package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.lists.FinishedBooks
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.finishedBooks
import com.example.unifiedreader.feature.lists.listItemsById
import com.example.unifiedreader.feature.lists.stalledList
import com.example.unifiedreader.feature.lists.toUserList
import com.example.unifiedreader.feature.lists.withSmartBooks
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * The part of the lists that takes the whole catalog: the books by id (with the series Kavita's
 * collections hold), the user's lists with their smart lists' books worked out, Stalled, Finished, and the
 * connected servers' lists. The Lists screen, a book page's In your lists and the Journal's finished
 * lists draw from it.
 */
internal class ListsCatalogData(
    val itemsById: Map<String, ReadableItem>,
    /** The user's lists, each smart list holding the books its rules pick now. */
    val stored: List<UserList>,
    val stalled: UserList,
    val finished: FinishedBooks,
    /** The connected servers' lists. */
    val shelves: List<UserList>,
    private val inputs: ListsCatalogInputs,
) {
    // A null shelf snapshot is provisional. An empty answer is complete.
    fun completeFor(connected: Set<SourceType>) = inputs.storedShelves != null && inputs.connected == connected

    fun forOwners(owners: List<String?>) = takeIf { inputs.owners == owners }
    fun isFor(other: ListsCatalogInputs): Boolean = inputs.isSameAs(other)

    var timing: AppCatalogPerf? = null
    var listsMs = 0.0
    var smartListsMs = 0.0

    inline fun publish(assign: (ListsCatalogData) -> Unit): ListsCatalogData {
        assign(this)
        timing?.let { pass ->
            val published = LibraryPerfLog.startNanos()
            pass.line("listsMs=$listsMs smartListsMs=$smartListsMs" + pass.sinceTap("listsPublishedAtMs", published))
        }
        return this
    }
}

@Composable
internal fun AppListSnapshots.currentSnapshot(): ListSnapshot {
    val observed by state.collectAsStateWithLifecycle()
    return current(observed)
}

/**
 * [ListsCatalogData] for the current lists and catalog. Each part is a pass over the whole catalog,
 * so it is worked out off the main thread whenever its inputs change, and the last result is kept in
 * [AppListsViewModel.catalogData] across screens: opening Lists shows it at once while a fresh one is
 * worked out. With nothing kept yet (Lists opened before the library worked it out), [computeNowWhenMissing]
 * works the first one out at once rather than showing empty lists; without it the value is null until
 * the first one is ready.
 */
@Composable
internal fun rememberListsCatalogData(
    listsViewModel: AppListsViewModel,
    uiState: AppUiState,
    computeNowWhenMissing: Boolean,
): State<ListsCatalogData?> {
    val snapshots = listsViewModel.snapshots
    val current = snapshots.currentSnapshot()
    val inputs = ListsCatalogInputs(
        snapshot = current,
        items = uiState.items,
        progress = uiState.progressByItemId,
        onDevice = uiState.locallyAvailableRemoteItemIds,
        connected = connectedListServers(uiState),
    )
    return key(current.owners) {
        val initial = remember {
            snapshots.retained?.forOwners(current.owners)
                ?: if (computeNowWhenMissing) inputs.catalogData().publish { snapshots.retained = it } else null
        }
        produceState(initial, inputs.stored, inputs.storedShelves, inputs.items, inputs.progress, inputs.onDevice, inputs.connected) {
            if (value?.isFor(inputs) == true) return@produceState
            withContext(Dispatchers.Default) { inputs.catalogData() }.publish {
                snapshots.retained = it
                value = it
            }
        }
    }
}

/** What [ListsCatalogData] is worked out from. */
internal class ListsCatalogInputs(
    snapshot: ListSnapshot,
    val items: List<ReadableItem>,
    val progress: Map<String, ItemProgressSummary>,
    val onDevice: Set<String>,
    val connected: Set<SourceType>,
) {
    val owners = snapshot.owners
    val stored = snapshot.lists
    val storedShelves = snapshot.shelves

    // The same instances, not equal contents: comparing the whole catalog would cost what it saves.
    fun isSameAs(other: ListsCatalogInputs): Boolean =
        stored === other.stored &&
            storedShelves === other.storedShelves &&
            items === other.items &&
            progress === other.progress &&
            onDevice === other.onDevice &&
            connected == other.connected && owners == other.owners

    fun catalogData(): ListsCatalogData {
        val pass = AppCatalogPerf.pass(items, progress)
        val start = LibraryPerfLog.startNanos()
        var smartMs = 0.0
        val shelves = storedShelves.orEmpty()
        val now = System.currentTimeMillis()
        val finished = finishedBooks(items, progress, nowEpochMillis = now)
        val itemsById = listItemsById(items, shelves) + finished.seriesById
        return ListsCatalogData(
            itemsById = itemsById,
            stored = timedLibraryStep({ smartMs = it }) { stored.withSmartBooks(items, progress, onDevice) },
            stalled = stalledList(items, progress, nowEpochMillis = now),
            finished = finished,
            shelves = shelves.filter { shelf -> shelf.sourceType in connected }.map { shelf -> shelf.toUserList(itemsById) },
            inputs = this,
        ).also {
            if (pass != null) {
                it.listsMs = LibraryPerfLog.elapsed(start)
                it.smartListsMs = smartMs
                it.timing = pass
            }
        }
    }
}
