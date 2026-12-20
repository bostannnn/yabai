package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopMembershipRow
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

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
    // Smart lists and magic shelves pick their own books, so they are not offered here.
    val own = lists
        .filter { list -> list.isEditable && (list.kind == UserListKind.WantToRead || list.kind == UserListKind.User) }
        .sortedBy { list -> if (list.kind == UserListKind.WantToRead) 0 else 1 }
    val sidePanel = currentAppWindowWidth() != AppWindowWidth.Compact
    val inset = if (sidePanel) 25.dp else 22.dp
    AppAdaptiveSheet(onDismissRequest = onDismiss) {
        AppPanelHeader(title = "Add to list", onBack = onBack, onClose = { dismiss() })
        Column(
            Modifier.weight(1f, fill = sidePanel).verticalScroll(rememberScrollState())
                .padding(horizontal = inset).padding(bottom = AppLayout.gridGap),
        ) {
            Text(
                items.singleOrNull()?.libraryBookTitle() ?: bookCountLabel(items.size),
                Modifier.padding(top = AppLayout.headingGap, bottom = AppLayout.gridGap),
                color = LocalLoopColors.current.muted, fontSize = 15.sp, lineHeight = 23.sp,
                fontWeight = FontWeight(510), letterSpacing = (-0.1).sp,
            )
            own.forEach { list ->
                ListCheckRow(list, items, onSetInList, itemsById, cover, wantToReadNote)
            }
            serverLists.filter(UserList::isEditable).forEach { list ->
                ListCheckRow(list, items, onSetInList, itemsById, cover)
            }
            AppTextButton(
                onClick = onNewList,
                modifier = Modifier.fillMaxWidth().heightIn(min = 57.dp),
                contentPadding = PaddingValues(vertical = AppLayout.headingGap),
            ) {
                Box(Modifier.width(38.dp), contentAlignment = Alignment.Center) {
                    Icon(LoopIcons.Plus, null, Modifier.size(23.dp))
                }
                Spacer(Modifier.width(13.dp))
                Text("New list", Modifier.weight(1f), fontSize = 16.sp, lineHeight = 22.sp)
            }
        }
        Box(Modifier.padding(horizontal = inset, vertical = AppLayout.gridGap)) {
            LoopPrimaryAction("Done", AppIcons.Check, onClick = { this@AppAdaptiveSheet.dismiss() })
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
        list.name, list.membershipCaption(items, note), inList,
        onChange = { checked -> onSetInList(list, checked) },
        horizontalInset = 0.dp,
        leading = { ListCoverOf(list, itemsById, cover, Modifier.width(38.dp).clearAndSetSemantics {}) },
    )
}

/** Keep the destination visible even when the list picker has scrolled. */
internal fun UserList.membershipCaption(items: List<ReadableItem>, wantToReadNote: String? = null): String {
    val destination = server?.sourceType?.displayName() ?: "Your lists"
    val item = items.singleOrNull()
    val detail = when {
        kind == UserListKind.WantToRead && wantToReadNote != null -> wantToReadNote
        item == null -> bookCountLabel(entries.size)
        !isReadingOrder || !contains(item.id) -> null
        else -> {
            val index = entries.sortedBy(UserListEntry::position).indexOfFirst { it.itemId == item.id }
            "Number ${index + 1} of ${entries.size}"
        }
    }
    return listOfNotNull(destination, detail).joinToString(" · ")
}
