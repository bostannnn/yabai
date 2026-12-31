package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetDoneButton
import com.example.unifiedreader.ui.components.LoopMembershipRow
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
fun NewListMenuButton(onList: () -> Unit, onSmartList: () -> Unit, onImport: () -> Unit, modifier: Modifier = Modifier) {
    var open by remember { mutableStateOf(false) }
    // Commit a choice on the tap. Opening a destination can dispose the sheet before its hide animation finishes.
    fun choose(action: () -> Unit) {
        if (!open) return
        open = false
        action()
    }
    val colors = LocalLoopColors.current
    Box(modifier) {
        AppIconButton(onClick = { open = true }, modifier = Modifier.background(colors.action, CircleShape)) {
            Icon(AppIcons.Add, contentDescription = "New", tint = colors.onAction)
        }
        if (open) {
            LoopDetailSheet(onDismissRequest = { open = false }) {
                AppPanelHeader("New", prominent = true, onClose = { dismiss() })
                LazyColumn(Modifier.weight(1f, fill = false)) {
                    item {
                        AppSettingsRow(
                            title = "List", supporting = "Pick the books yourself", icon = AppIcons.Checklist,
                            onClick = { choose(onList) }, showChevron = false,
                        )
                        AppDivider()
                        AppSettingsRow(
                            title = "Smart list", supporting = "Updates when books match your rules", icon = AppIcons.Tune,
                            onClick = { choose(onSmartList) }, showChevron = false,
                        )
                        AppDivider()
                        AppSettingsRow(
                            title = "Import a reading order", supporting = "From a .cbl file", icon = AppIcons.Description,
                            onClick = { choose(onImport) }, showChevron = false,
                        )
                    }
                }
            }
        }
    }
}

@Composable
internal fun ListsPicker(
    catalog: ListsCatalog,
    shown: ListsFilter,
    selection: Set<String>,
    onSelection: (Set<String>) -> Unit,
    modifier: Modifier = Modifier,
) {
    val lists = remember(catalog, shown) { catalog.listsOf(shown) }
    LazyColumn(modifier) {
        items(lists.filter { catalog.isVisible(it) || it.id in selection }, key = UserList::id) { list ->
            val selected = list.id in selection
            LoopMembershipRow(list.name, list.rowLine(catalog.progressByItemId), selected, onChange = { checked ->
                onSelection(if (checked) selection + list.id else selection - list.id)
            })
        }
    }
}

@Composable
internal fun ListsDoneButton(onDone: () -> Unit) {
    AppSheetDoneButton(onClick = onDone)
}
