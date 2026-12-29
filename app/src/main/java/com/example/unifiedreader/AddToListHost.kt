package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.feature.lists.AddToListSheet
import com.example.unifiedreader.feature.lists.ListCover
import com.example.unifiedreader.feature.lists.NewListDialog
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.toUserList
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.LocalAppToastState

/**
 * Add to list for [items] (a book's page, or a selection in the library), with New list, which
 * puts them into the list it makes. Grimmory's shelves, and making one, show only while Grimmory
 * is connected and every one of [items] is a Grimmory book; [libraryItems] says which books are
 * on each shelf.
 */
@Composable
internal fun AddToListHost(
    items: List<ReadableItem>,
    libraryItems: List<ReadableItem>,
    cover: ListCover,
    connectedSources: Set<SourceType>,
    listsViewModel: AppListsViewModel,
    onDismiss: () -> Unit,
    onBack: (() -> Unit)?,
) {
    val lists by listsViewModel.lists.collectAsStateWithLifecycle()
    val storedShelves by listsViewModel.shelves.collectAsStateWithLifecycle()
    // A server's lists show when every book going in is that server's (Kavita's: issues, not whole series).
    val server = items.firstOrNull()?.sourceType?.takeIf { source ->
        source in connectedSources && source.profile.newListKind != null &&
            items.all { item -> item.sourceType == source && !item.isSeriesContainer() }
    }
    LaunchedEffect(server) { if (server != null) listsViewModel.refreshShelves(fromBook = true) }
    val itemsById = remember(libraryItems) { libraryItems.associateBy(ReadableItem::id) }
    SideEffect { listsViewModel.catalog = itemsById }
    val shelves = remember(storedShelves, itemsById, server) {
        // Books are put on shelves and reading lists by hand; magic shelves and collections pick or hold their own.
        storedShelves.orEmpty()
            .filter { shelf -> shelf.sourceType == server && (shelf.kind == UserListKind.ServerShelf || shelf.kind == UserListKind.ServerReadingList) }
            .map { shelf -> shelf.toUserList(itemsById) }
    }
    val onShelfFailure = rememberShelfFailureToast()
    var isNewListOpen by rememberSaveable { mutableStateOf(false) }
    AddToListSheet(
        items = items,
        lists = lists,
        serverLists = shelves,
        itemsById = itemsById,
        cover = cover,
        wantToReadNote = items.map { it.sourceType }.distinct().filter {
            it in connectedSources && SourceCapability.WANT_TO_READ in it.profile.capabilities
        }.takeIf { it.isNotEmpty() }?.let { sources ->
            if (sources.size == 1) "Also on ${sources.single().displayName()}'s Want to read"
            else sources.joinToString(" and ", prefix = "Also on ") { it.displayName() }
        },
        onSetInList = { list, inList -> listsViewModel.setInList(list, items, inList, onFailure = onShelfFailure) },
        onNewList = { isNewListOpen = true },
        onDismiss = onDismiss,
        onBack = onBack,
    )
    if (isNewListOpen) {
        val goesIn = items.singleOrNull()?.let { item -> "${item.libraryBookTitle()} goes into it" } ?: "${items.size} books go into it"
        NewListDialog(
            subtitle = if (server != null) "$goesIn." else "$goesIn, in your order.",
            onCreate = { name, chosen ->
                isNewListOpen = false
                if (chosen != null) {
                    listsViewModel.createServerList(chosen.sourceType, name, items, onFailure = onShelfFailure)
                } else {
                    listsViewModel.createList(name, items)
                }
            },
            onDismiss = { isNewListOpen = false },
            servers = newListServers(setOfNotNull(server)),
        )
    }
}

/** Shows what a shelf's server said when it didn't take a change, as an error toast. */
@Composable
internal fun rememberShelfFailureToast(): (String) -> Unit {
    val toasts = LocalAppToastState.current
    return remember(toasts) { { message -> toasts?.show(AppToastMessage(text = message, icon = AppToastIcon.Error)) } }
}
