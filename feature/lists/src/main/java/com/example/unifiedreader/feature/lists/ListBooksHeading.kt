@file:OptIn(ExperimentalLayoutApi::class)

package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.availableLibraryFilterPanels
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryFiltersChip
import com.example.unifiedreader.feature.library.libraryAppliedFilterCount
import com.example.unifiedreader.feature.library.librarySortIsMenu
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.LoopCatalogCommands
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopCommandMenu
import com.example.unifiedreader.ui.components.LoopMenuCheck
import com.example.unifiedreader.ui.components.LoopMenuChoice
import com.example.unifiedreader.ui.components.LoopMenuDivider
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** What stands above the books on the sheet: how many show, Select, and the chips that order and narrow them. */
@Composable
internal fun ListBooksHeading(
    list: UserList,
    narrowing: ListNarrowing,
    picking: ListPicking,
    onEdit: () -> Unit,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
) {
    // Side by side while there is room for both, else the commands go under the count.
    FlowRow(
        modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        itemVerticalAlignment = Alignment.CenterVertically,
    ) {
        BooksCount(list, narrowing, picking)
        BooksCommands(list, narrowing, onEdit, onSetOrder, onSetHideFinished)
    }
}

@Composable
private fun BooksCount(list: UserList, narrowing: ListNarrowing, picking: ListPicking) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        AppSectionHeading(
            text = if (list.kind == UserListKind.ServerCollection) "Series" else "Books",
            count = narrowing.count(),
        )
        if (picking.offersStart && narrowing.shown.isNotEmpty()) {
            AppIconButton(onClick = picking::start) {
                Icon(AppIcons.Check, "Select books", tint = LocalLoopColors.current.action)
            }
        }
    }
}

/** "48", or "3 of 48" while filters or Hide finished leave some out. */
internal fun ListNarrowing.count(): String =
    if (narrows || shown.size != books.size) "${appCount(shown.size)} of ${appCount(books.size)}" else appCount(shown.size)

/**
 * The library's own pair: Filters, then the order (with Hide finished inside), or Hide finished alone where the order
 * isn't yours to choose.
 */
@Composable
internal fun BooksCommands(
    list: UserList,
    narrowing: ListNarrowing,
    onEdit: () -> Unit,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
) {
    // A smart list saved from Filters is its picks: its command opens them (Change filters).
    val savedPicks = list.smart?.filter?.takeIf { list.server == null && list.isEditable }
    val filter: (@Composable () -> Unit)? = when {
        savedPicks != null -> {
            {
                val panels = availableLibraryFilterPanels(savedPicks.sourceType)
                LibraryFiltersChip(appliedCount = libraryAppliedFilterCount(savedPicks.filters, panels), enabled = true, onClick = onEdit)
            }
        }
        narrowing.isOffered -> {
            {
                LibraryFiltersChip(
                    appliedCount = libraryAppliedFilterCount(narrowing.filters, narrowing.panels),
                    enabled = true, selected = narrowing.isOpen, onClick = { narrowing.isOpen = true },
                )
            }
        }
        else -> null
    }
    val order: (@Composable () -> Unit)? = when {
        list.isEditable && list.orders.size > 1 -> { { ListOrderCommand(list, onSetOrder, onSetHideFinished) } }
        list.kind != UserListKind.Finished -> { { HideFinishedCommand(list.hideFinished, onSetHideFinished) } }
        else -> null
    }
    if (filter != null || order != null) LoopCatalogCommands(filter = filter, order = order)
}

@Composable
private fun HideFinishedCommand(hides: Boolean, onChange: (Boolean) -> Unit) {
    LoopCatalogCommand(onClick = { onChange(!hides) }, modifier = Modifier.semantics { selected = hides }, active = hides) {
        CommandLabel("Hide finished")
    }
}

@Composable
private fun CommandLabel(text: String) {
    Text(
        text, color = LocalLoopColors.current.onBackground, maxLines = 1,
        fontSize = 14.sp, letterSpacing = (-0.25).sp, fontWeight = FontWeight(680),
    )
}

@Composable
private fun ListOrderCommand(
    list: UserList,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
) {
    val asMenu = librarySortIsMenu()
    // A window that is resized closes it: the menu and the sheet don't turn into each other.
    var expanded by remember(list.id, asMenu) { mutableStateOf(false) }
    val colors = LocalLoopColors.current
    Box {
        LoopCatalogCommand(
            onClick = { expanded = true }, active = list.hideFinished, onClickLabel = "Open the list's order",
            modifier = Modifier.semantics {
                contentDescription = "List order: ${list.order.label}" + if (list.hideFinished) ", finished books hidden" else ""
            },
        ) {
            Icon(LoopIcons.CatalogSort, null, Modifier.size(18.dp), tint = colors.spot)
            CommandLabel(list.order.label)
        }
        if (asMenu) ListOrderMenu(expanded, list, onSetOrder, onSetHideFinished) { expanded = false }
    }
    if (expanded && !asMenu) {
        LoopDetailSheet(onDismissRequest = { expanded = false }) {
            AppPanelHeader("List order", onClose = { dismiss() })
            Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
                list.orders.forEach { option ->
                    val checked = option == list.order
                    AppSettingsRow(
                        title = option.label,
                        supporting = if (option == UserListOrder.Custom) "Read next follows this order." else null,
                        modifier = Modifier.semantics { this.selected = checked },
                        onClick = { if (!checked) onSetOrder(option) },
                        showChevron = false,
                        trailing = { AppRoundCheck(checked = checked) },
                    )
                }
                AppSettingsRow(
                    title = "Hide finished", showChevron = false,
                    onClick = { onSetHideFinished(!list.hideFinished) },
                    trailing = { AppSwitch(checked = list.hideFinished, onCheckedChange = onSetHideFinished) },
                )
            }
            AppButton(
                onClick = { dismiss() }, modifier = Modifier.fillMaxWidth().padding(AppLayout.inset),
                colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
            ) {
                Text("Done")
                Icon(AppIcons.Check, null, Modifier.padding(start = AppLayout.headingGap))
            }
        }
    }
}

/** On a tablet the orders open at their button, like the library's. */
@Composable
private fun BoxScope.ListOrderMenu(
    expanded: Boolean,
    list: UserList,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
    onDismiss: () -> Unit,
) {
    LoopCommandMenu(expanded, onDismiss) {
        list.orders.forEach { option ->
            LoopMenuChoice(option.label, selected = option == list.order, onClick = {
                onDismiss()
                if (option != list.order) onSetOrder(option)
            })
        }
        LoopMenuDivider()
        LoopMenuCheck("Hide finished", list.hideFinished, { hides ->
            onDismiss()
            onSetHideFinished(hides)
        })
    }
}

/** Why no book shows: the list has none, or its filters or Hide finished leave none. */
@Composable
internal fun UserListEmpty(list: UserList, books: List<UserListBook>, narrowed: Boolean, modifier: Modifier = Modifier) {
    val server = list.server?.sourceType?.displayName()
    AppPanel(modifier = modifier.fillMaxWidth()) {
        AppSettingsRow(
            title = when {
                narrowed -> "No book here fits these filters"
                books.isNotEmpty() -> "Every book here is finished"
                else -> "No books yet"
            },
            supporting = when {
                narrowed -> "Filters only narrow what shows here; the list keeps its books."
                books.isNotEmpty() -> "Hide finished is on."
                list.kind == UserListKind.Stalled -> "Nothing has stalled: every book you started was opened in the last three weeks."
                list.kind == UserListKind.Finished -> "A book you finish lands here by itself."
                list.kind == UserListKind.Smart -> "Nothing in your library matches these filters now."
                list.kind == UserListKind.ServerMagicShelf -> "Nothing on $server matches these rules now."
                list.kind == UserListKind.ServerCollection -> "Nothing in this collection that your library holds."
                else -> "Nothing here yet, or nothing your library holds."
            },
        )
    }
}

