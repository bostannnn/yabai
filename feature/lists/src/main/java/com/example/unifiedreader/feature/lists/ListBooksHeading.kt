@file:OptIn(ExperimentalLayoutApi::class)

package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import com.example.unifiedreader.core.model.availableLibraryFilterPanels
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryFiltersChip
import com.example.unifiedreader.feature.library.libraryAppliedFilterCount
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.currentAppWindowWidth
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
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        // A phone has no room for the heading and three chips on one line: the chips go under it.
        if (currentAppWindowWidth() == AppWindowWidth.Compact) {
            BooksCount(list, narrowing, picking)
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) { BooksChips(list, narrowing, onEdit, onSetOrder, onSetHideFinished) }
        } else {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                BooksCount(list, narrowing, picking, Modifier.weight(1f))
                BooksChips(list, narrowing, onEdit, onSetOrder, onSetHideFinished)
            }
        }
        if (narrowing.shown.isEmpty()) UserListEmpty(list, narrowing.books, narrowed = narrowing.narrows)
    }
}

@Composable
private fun BooksCount(list: UserList, narrowing: ListNarrowing, picking: ListPicking, modifier: Modifier = Modifier) {
    val shown = narrowing.shown.size
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        AppSectionHeading(
            text = if (list.kind == UserListKind.ServerCollection) "Series" else "Books",
            count = if (narrowing.narrows) "${appCount(shown)} of ${appCount(narrowing.books.size)}" else appCount(shown),
            modifier = Modifier.weight(1f),
        )
        if (picking.offersStart && shown > 0) {
            AppIconButton(onClick = picking::start) {
                Icon(AppIcons.Check, "Select books", tint = LocalLoopColors.current.action)
            }
        }
    }
}

/** Filters, then the order (with Hide finished inside), or Hide finished alone where the order isn't yours to choose. */
@Composable
private fun BooksChips(
    list: UserList,
    narrowing: ListNarrowing,
    onEdit: () -> Unit,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
) {
    // A smart list saved from Filters is its picks: its chip opens them (Change filters).
    val savedPicks = list.smart?.filter?.takeIf { list.server == null && list.isEditable }
    if (savedPicks != null) {
        val panels = availableLibraryFilterPanels(savedPicks.sourceType)
        LibraryFiltersChip(appliedCount = libraryAppliedFilterCount(savedPicks.filters, panels), enabled = true, onClick = onEdit)
    } else if (narrowing.isOffered) {
        LibraryFiltersChip(
            appliedCount = libraryAppliedFilterCount(narrowing.filters, narrowing.panels),
            enabled = true,
            selected = narrowing.isOpen,
            onClick = { narrowing.isOpen = true },
        )
    }
    if (list.isEditable && list.orders.size > 1) {
        UserListOrderChip(list, onSetOrder, onSetHideFinished)
    } else if (list.kind != UserListKind.Finished) {
        AppChip(
            selected = list.hideFinished,
            onClick = { onSetHideFinished(!list.hideFinished) },
            label = { Text("Hide finished") },
        )
    }
}

@Composable
private fun UserListOrderChip(
    list: UserList,
    onSetOrder: (UserListOrder) -> Unit,
    onSetHideFinished: (Boolean) -> Unit,
) {
    var expanded by remember(list.id) { mutableStateOf(false) }
    AppChip(
        selected = list.hideFinished,
        onClick = { expanded = true },
        label = { Text(list.order.label) },
        leadingIcon = { Icon(AppIcons.SwapVert, "List order") },
    )
    if (expanded) {
        LoopDetailSheet(onDismissRequest = { expanded = false }) {
            val colors = LocalLoopColors.current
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

