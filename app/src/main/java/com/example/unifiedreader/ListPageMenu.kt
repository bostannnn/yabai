package com.example.unifiedreader

import androidx.compose.foundation.layout.Box
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.lists.ListPreference
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppMenu
import com.example.unifiedreader.ui.components.AppMenuItem
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle

/**
 * ⋯ on a list's page: Change filters (a smart list), Add books and Select books (a list you pick),
 * Rename, Pin to the top (or Unpin), Hide from Lists (or Show again), then Delete list.
 */
@Composable
internal fun ListPageMoreButton(
    listId: String,
    state: ListsRouteState,
    preference: ListPreference?,
    actions: ListsBarActions,
    style: LoopIconStyle = LoopIconStyle.Plain,
) {
    val list = state.openListSnapshot?.takeIf { it.id == listId }
    var open by remember { mutableStateOf(false) }
    val close = { open = false }
    Box {
        LoopIconButton(AppIcons.MoreVert, "More for this list", { open = true }, style = style, tint = LocalContentColor.current)
        AppMenu(expanded = open, onDismissRequest = close) {
            if (list != null) BooksItems(list, state, close)
            if (list != null && list.isEditable && list.kind != UserListKind.WantToRead) {
                AppMenuItem(
                    text = { Text("Rename") },
                    leadingIcon = { Icon(imageVector = AppIcons.Edit, contentDescription = null) },
                    onClick = { close(); state.isRenameOpen = true },
                )
            }
            PlaceItems(listId, preference ?: ListPreference(), actions, close)
            if (list?.canBeDeleted == true) {
                AppMenuItem(
                    text = { Text("Delete list", color = MaterialTheme.colorScheme.error) },
                    supporting = "Its books stay in your library",
                    leadingIcon = { Icon(AppIcons.Delete, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
                    onClick = { close(); state.isDeleteOpen = true },
                )
            }
        }
    }
}

/** What decides which books are in the list: its filters, or your picks. */
@Composable
private fun BooksItems(list: UserList, state: ListsRouteState, close: () -> Unit) {
    if (list.isEditable && list.smart != null) {
        AppMenuItem(
            text = { Text("Change filters") },
            supporting = if (list.changesInFilters) "Opens Filters with this list's picks" else "Its rules",
            leadingIcon = { Icon(imageVector = AppIcons.Tune, contentDescription = null) },
            onClick = { close(); state.isChangeFiltersRequested = true },
        )
    }
    if (list.takesBooksByHand) {
        AppMenuItem(
            text = { Text("Add books") },
            supporting = "Pick them in the library",
            leadingIcon = { Icon(imageVector = AppIcons.Add, contentDescription = null) },
            onClick = { close(); state.isAddBooksRequested = true },
        )
        AppMenuItem(
            text = { Text("Select books") },
            supporting = "To remove them or move them up",
            leadingIcon = { Icon(imageVector = AppIcons.Checklist, contentDescription = null) },
            onClick = { close(); state.bookSelection = emptySet() },
        )
    }
}

/** Where Lists shows the list, if at all. */
@Composable
private fun PlaceItems(listId: String, preference: ListPreference, actions: ListsBarActions, close: () -> Unit) {
    val pinned = preference.isPinned
    AppMenuItem(
        text = { Text(if (pinned) "Unpin" else "Pin to the top") },
        leadingIcon = { Icon(imageVector = if (pinned) AppIcons.KeepOff else AppIcons.Keep, contentDescription = null) },
        onClick = { close(); actions.onPin(listId, !pinned) },
    )
    val hidden = preference.hidden
    AppMenuItem(
        text = { Text(if (hidden) "Show again" else "Hide from Lists") },
        leadingIcon = { Icon(imageVector = AppIcons.VisibilityOff, contentDescription = null) },
        onClick = { close(); actions.onHide(listId, !hidden) },
    )
}

private val UserList.canBeDeleted: Boolean
    get() = isEditable && (kind == UserListKind.User || kind == UserListKind.Smart || server != null)

@Composable
internal fun listsBarActions(listsViewModel: AppListsViewModel, catalog: List<ReadableItem>): ListsBarActions {
    val onShelfFailure = rememberShelfFailureToast()
    return ListsBarActions(
        onPin = { listId, pinned -> listsViewModel.setPinned(listOf(listId), pinned) },
        onHide = { listId, hidden -> listsViewModel.setHidden(listOf(listId), hidden) },
        onChangeBooks = { list, picked, remove ->
            changeListBooks(list, picked, remove = remove, listsViewModel = listsViewModel, catalog = catalog, onFailure = onShelfFailure)
        },
    )
}
