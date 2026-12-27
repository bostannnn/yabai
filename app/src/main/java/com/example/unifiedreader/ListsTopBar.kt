package com.example.unifiedreader

import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.lists.ListPreference
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.NewListMenuButton
import com.example.unifiedreader.feature.lists.SmartListDraft
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListDraft
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.books
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppMenu
import com.example.unifiedreader.ui.components.AppMenuItem
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLightStatusIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The Lists bar: the menu, "Search lists", New (List, Smart list, Import a reading order) and ⋯
 * (What Lists shows, Select several) on the lists; Close, how many are picked, Select all, Pin
 * and Hide while several are selected; Back and the list's own ⋯ on a list, in the ink of its colour, with its name once
 * the large one has gone; Cancel or Discard in the editor.
 * Both editors keep their save action in the footer. No glass until
 * something scrolls under it.
 */
@Composable
internal fun ListsTopBar(
    state: ListsRouteState,
    listsViewModel: AppListsViewModel,
    onDrawerClick: (() -> Unit)?,
    // The library's books, for Undo after Remove.
    catalog: List<ReadableItem> = emptyList(),
) {
    val onShelfFailure = rememberShelfFailureToast()
    val preferences by listsViewModel.preferences.collectAsStateWithLifecycle()
    val actions = ListsBarActions(
        onPin = { listId, pinned -> listsViewModel.setPinned(listOf(listId), pinned) },
        onHide = { listId, hidden -> listsViewModel.setHidden(listOf(listId), hidden) },
        onChangeBooks = { list, picked, remove ->
            changeListBooks(list, picked, remove = remove, listsViewModel = listsViewModel, catalog = catalog, onFailure = onShelfFailure)
        },
    )
    val onColour = state.isBarOnColour
    val lightStatusIcons = LocalLightStatusIcons.current
    DisposableEffect(lightStatusIcons, onColour) {
        lightStatusIcons?.value = onColour
        onDispose { lightStatusIcons?.value = false }
    }
    val colors = LocalLoopColors.current
    val ink by animateColorAsState(if (onColour) colors.coverInk else colors.onBackground, AppMotion.effects(), label = "listsBarInk")
    ThemedTopBarContainer(surfaceVisible = state.isBarRaised) {
        CompositionLocalProvider(LocalContentColor provides ink) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(BarGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                ListsBar(state, preferences, actions, onDrawerClick)
            }
        }
    }
}

/** What the bar changes; [onChangeBooks] gives back what takes the change back. */
internal class ListsBarActions(
    val onPin: (listId: String, pinned: Boolean) -> Unit,
    val onHide: (listId: String, hidden: Boolean) -> Unit,
    val onChangeBooks: (list: UserList, picked: Set<String>, remove: Boolean) -> () -> Unit,
)

@Composable
private fun RowScope.ListsBar(
    state: ListsRouteState,
    preferences: Map<String, ListPreference>,
    actions: ListsBarActions,
    onDrawerClick: (() -> Unit)?,
) {
    val draft = state.editDraft
    val smartDraft = state.smartDraft
    val selection = state.selection
    when {
        selection != null && state.openListId == null -> ListsSelectionHeader(state, selection)
        smartDraft != null -> ListsEditorHeader(
            title = smartDraft.barTitle(),
            icon = AppIcons.Close,
            iconLabel = if (smartDraft.isNew) "Cancel the new smart list" else "Cancel editing",
            leaveLabel = "Discard",
            canLeave = !state.saving,
        ) { state.smartDraft = null }
        draft != null -> ListsEditorHeader(
            title = draft.barTitle(), icon = AppIcons.ArrowBack, iconLabel = "Cancel editing",
            leaveLabel = "Cancel", canLeave = !state.saving,
        ) { state.editDraft = null }
        state.openListId != null && state.bookSelection != null -> ListBooksSelectionBar(state, actions.onChangeBooks)
        else -> Crossfade(state.openListId, Modifier.fillMaxWidth(), AppMotion.effects(), label = "listsBar") { listId ->
            if (listId == null) ListsHeader(state, onDrawerClick) else ListPageHeader(listId, state, preferences[listId], actions)
        }
    }
}

private fun SmartListDraft.barTitle() = when {
    isNew -> "New smart list"
    onServer != null -> "Edit magic shelf"
    else -> "Edit smart list"
}

private fun UserListDraft.barTitle() = when (kind) {
    UserListKind.ServerShelf -> "Edit shelf"
    UserListKind.ServerCollection -> "Edit collection"
    UserListKind.ServerReadingList -> "Edit reading list"
    else -> "Edit list"
}

/** The bar over both editors: leaving without saving is on both sides; saving is in the footer. */
@Composable
private fun RowScope.ListsEditorHeader(
    title: String,
    icon: ImageVector,
    iconLabel: String,
    leaveLabel: String,
    canLeave: Boolean,
    onLeave: () -> Unit,
) {
    AppIconButton(onClick = onLeave) { Icon(imageVector = icon, contentDescription = iconLabel) }
    Text(
        text = title,
        style = MaterialTheme.typography.titleMedium,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
        modifier = Modifier.weight(1f),
    )
    AppTextButton(onClick = onLeave, enabled = canLeave) { Text(leaveLabel, fontWeight = FontWeight.SemiBold) }
}

@Composable
private fun ListsHeader(state: ListsRouteState, onDrawerClick: (() -> Unit)?) {
    Row(horizontalArrangement = Arrangement.spacedBy(BarGap), verticalAlignment = Alignment.CenterVertically) {
        if (onDrawerClick != null) DrawerMenuButton(onClick = onDrawerClick)
        Text(
            "Lists", modifier = Modifier.weight(1f), style = MaterialTheme.typography.headlineLarge,
            fontWeight = FontWeight.ExtraBold,
        )
        NewListMenuButton(
            onList = { state.isNewListOpen = true },
            onSmartList = { state.isSmartSourcePickOpen = true },
            onImport = { state.isImportRequested = true },
        )
        ListsMoreMenuButton(
            onWhatListsShows = { state.isWhatListsShowsOpen = true },
            onSelect = { state.selection = emptySet() },
        )
    }
}

@Composable
private fun ListPageHeader(listId: String, state: ListsRouteState, preference: ListPreference?, actions: ListsBarActions) {
    val name = state.openListSnapshot?.takeIf { it.id == listId }?.name.orEmpty()
    Row(horizontalArrangement = Arrangement.spacedBy(BarGap), verticalAlignment = Alignment.CenterVertically) {
        AppIconButton(onClick = { state.back() }) {
            Icon(imageVector = AppIcons.ArrowBack, contentDescription = "Back to lists")
        }
        Crossfade(if (state.isBarRaised) name else "", Modifier.weight(1f), AppMotion.effects(), label = "listsBarName") { shown ->
            Text(
                shown, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold,
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        ListPageMoreButton(listId, state, preference, actions)
    }
}

/**
 * The bar while books are picked on a list's page: Close, how many, Move to the top (a list with
 * an order of its own) and Remove, each saved at once.
 */
@Composable
private fun RowScope.ListBooksSelectionBar(
    state: ListsRouteState,
    onChangeBooks: (list: UserList, picked: Set<String>, remove: Boolean) -> () -> Unit,
) {
    val picked = state.bookSelection.orEmpty()
    val list = state.openListSnapshot
    val toasts = LocalAppToastState.current
    // Each change is saved at once; its toast takes it back.
    fun change(remove: Boolean) {
        if (list == null) return
        val undo = onChangeBooks(list, picked, remove)
        state.bookSelection = null
        val count = if (picked.size == 1) "1 book" else "${picked.size} books"
        toasts?.show(
            AppToastMessage(
                text = if (remove) "$count removed" else "$count moved to the top",
                icon = if (remove) AppToastIcon.Removed else AppToastIcon.Done,
                actionLabel = "Undo",
                onAction = undo,
            ),
        )
    }
    AppIconButton(onClick = { state.bookSelection = null }) {
        Icon(imageVector = AppIcons.Close, contentDescription = "Stop selecting")
    }
    Text(
        text = "${picked.size} selected",
        style = MaterialTheme.typography.titleMedium,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
        modifier = Modifier.weight(1f),
    )
    if (list != null && picked.size < list.entries.size) {
        AppIconButton(onClick = { state.bookSelection = list.entries.mapTo(LinkedHashSet()) { entry -> entry.itemId } }) {
            Icon(AppIcons.SelectAll, "Select all")
        }
    }
    if (list != null && list.kind != UserListKind.ServerShelf && list.kind != UserListKind.ServerCollection) {
        AppIconButton(onClick = { change(remove = false) }, enabled = picked.isNotEmpty()) {
            Icon(AppIcons.VerticalAlignTop, "Move to the top")
        }
    }
    AppButton(onClick = { change(remove = true) }, enabled = list != null && picked.isNotEmpty()) {
        Text(text = "Remove", fontWeight = FontWeight.SemiBold)
    }
}

/** ⋯ on the lists: What Lists shows, and Select several. */
@Composable
private fun ListsMoreMenuButton(onWhatListsShows: () -> Unit, onSelect: () -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        AppIconButton(onClick = { open = true }) {
            Icon(imageVector = AppIcons.MoreVert, contentDescription = "More")
        }
        AppMenu(expanded = open, onDismissRequest = { open = false }) {
            AppMenuItem(
                text = { Text("What Lists shows") },
                leadingIcon = { Icon(imageVector = AppIcons.VisibilityOff, contentDescription = null) },
                onClick = { open = false; onWhatListsShows() },
            )
            AppMenuItem(
                text = { Text("Select several") },
                leadingIcon = { Icon(imageVector = AppIcons.SelectAll, contentDescription = null) },
                onClick = { open = false; onSelect() },
            )
        }
    }
}

@Composable
private fun RowScope.ListsSelectionHeader(state: ListsRouteState, selection: Set<String>) {
    AppIconButton(onClick = { state.selection = null }) {
        Icon(imageVector = AppIcons.Close, contentDescription = "Stop selecting")
    }
    Text(
        text = if (selection.isEmpty()) "Select lists" else "${selection.size} selected",
        style = MaterialTheme.typography.titleMedium,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
        modifier = Modifier.weight(1f),
    )
    AppIconButton(onClick = { state.selection = state.selectableIds.toSet() }) {
        Icon(imageVector = AppIcons.SelectAll, contentDescription = "Select all")
    }
}

private val BarGap = 4.dp
