package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.LoopChoice
import com.example.unifiedreader.ui.components.LoopDetailSheet

@Composable
internal fun ListsPlaceOrderSheet(
    sorts: List<ListsSort>,
    choice: ListsPlaceChoice,
    onChange: (ListsPlaceChoice) -> Unit,
    onClose: () -> Unit,
) {
    LoopDetailSheet(onDismissRequest = onClose) {
        AppPanelHeader("Sort lists", onClose = { dismiss() })
        Column(Modifier.padding(horizontal = AppLayout.inset).padding(bottom = AppLayout.contentBottom)) {
            sorts.forEach { sort ->
                val icon = when (sort) {
                    ListsSort.Name -> AppIcons.FormatSize
                    ListsSort.Recent -> AppIcons.Clock
                    ListsSort.Size -> AppIcons.MenuBook
                    ListsSort.Year -> AppIcons.Date
                }
                LoopChoice(
                    sort.label, icon, sort == choice.sort, enabled = true,
                    onClick = {
                        onChange(choice.copy(sort = sort))
                        onClose()
                    },
                )
            }
        }
    }
}
