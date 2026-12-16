package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopMembershipRow
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSectionTitle
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/**
 * Adds [items] to the user's lists: Want to read, then their own lists, then a server's lists
 * ([serverLists], given only when every one of [items] is that server's: Kavita reading lists,
 * Grimmory shelves), each with a checkbox (on when every one of [items] is in it), and New list. A
 * tap saves at once: on adds what is missing, off takes them out. Opened from a book's page
 * ([onBack] returns to it) or from a selection.
 */
@Composable
fun AddToListSheet(
    items: List<ReadableItem>,
    lists: List<UserList>,
    onSetInList: (list: UserList, inList: Boolean) -> Unit,
    onNewList: () -> Unit,
    onDismiss: () -> Unit,
    onBack: (() -> Unit)? = null,
    serverLists: List<UserList> = emptyList(),
    // Said under Want to read when ticking it also changes a server's Want to read.
    wantToReadNote: String? = null,
    itemsById: Map<String, ReadableItem> = emptyMap(),
    cover: ListCover = { item, modifier -> LibraryCover(item, modifier = modifier) },
) {
    val ownServerLists = serverLists.filter(UserList::isEditable)
    val serverSections = ownServerLists
        .groupBy { list -> list.kind to list.server?.sourceType?.displayName().orEmpty() }
        .map { (key, lists) -> (if (key.first == UserListKind.ServerShelf) "${key.second} shelves" else "${key.second} reading lists") to lists }
    // Smart lists and magic shelves pick their own books, so they are not offered here.
    val own = lists
        .filter { list -> list.isEditable && (list.kind == UserListKind.WantToRead || list.kind == UserListKind.User) }
        .sortedBy { list -> if (list.kind == UserListKind.WantToRead) 0 else 1 }
    val sidePanel = currentAppWindowWidth() != AppWindowWidth.Compact
    LoopDetailSheet(onDismissRequest = onDismiss) {
        AppPanelHeader(
            title = "Add to list",
            subtitle = items.singleOrNull()?.libraryBookTitle() ?: bookCountLabel(items.size),
            onBack = onBack?.let { back -> { back() } },
            onClose = { dismiss() },
        )
        Column(modifier = Modifier.weight(1f, fill = sidePanel).verticalScroll(rememberScrollState())) {
            if (own.isNotEmpty()) {
                LoopSectionTitle("Your lists")
                own.forEach { list ->
                    ListCheckRow(
                        list, items, onSetInList, itemsById, cover,
                        note = wantToReadNote.takeIf { list.kind == UserListKind.WantToRead },
                    )
                }
            }
            serverSections.forEach { (title, lists) ->
                AppSheetDivider()
                LoopSectionTitle(title)
                lists.forEach { list -> ListCheckRow(list, items, onSetInList, itemsById, cover) }
            }
            AppSheetDivider()
            AppSettingsRow(
                title = "New list",
                icon = AppIcons.Add,
                onClick = onNewList,
                showChevron = false,
            )
        }
        Box(Modifier.padding(AppLayout.inset)) {
            LoopPrimaryAction("Done", AppIcons.Check, onClick = { this@LoopDetailSheet.dismiss() })
        }
    }
}

@Composable
private fun ListCheckRow(
    list: UserList,
    items: List<ReadableItem>,
    onSetInList: (UserList, Boolean) -> Unit,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    note: String? = null,
) {
    val inList = items.isNotEmpty() && items.all { item -> list.contains(item.id) }
    LoopMembershipRow(
        list.name, note ?: list.checkRowLine(items), inList,
        onChange = { checked -> onSetInList(list, checked) },
        leading = { ListCoverOf(list, itemsById, cover, Modifier.width(36.dp).clearAndSetSemantics {}) },
    )
}

/** "Number 7 of 14" for the one book in a list in Your order, else the list's size. */
private fun UserList.checkRowLine(items: List<ReadableItem>): String {
    val single = items.singleOrNull()
    val ordered = entries.sortedBy(UserListEntry::position)
    val index = single?.let { item -> ordered.indexOfFirst { it.itemId == item.id } } ?: -1
    return if (index >= 0 && isReadingOrder) "Number ${index + 1} of ${ordered.size}" else bookCountLabel(entries.size)
}
