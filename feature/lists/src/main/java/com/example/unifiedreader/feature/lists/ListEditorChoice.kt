package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.components.LoopChoice
import com.example.unifiedreader.ui.components.LoopDetailSheet

/** A choice changes only the open draft. The editor owns Done and Cancel. */
@Composable
internal fun <T> ListEditorChoice(
    title: String,
    options: List<T>,
    selected: T,
    label: (T) -> String,
    icon: ImageVector = AppIcons.SwapVert,
    onSelected: (T) -> Unit,
) {
    var open by remember { mutableStateOf(false) }
    AppSettingsRow(
        title = title,
        icon = icon,
        supporting = label(selected),
        supportingColor = LocalLoopColors.current.action,
        onClick = { open = true },
    )
    if (open) {
        LoopDetailSheet(onDismissRequest = { open = false }) {
            AppPanelHeader(title, onClose = { dismiss() })
            Column(
                Modifier.verticalScroll(rememberScrollState()).padding(horizontal = AppLayout.inset)
                    .padding(bottom = AppLayout.contentBottom),
            ) {
                options.forEach { option ->
                    LoopChoice(label(option), icon, option == selected, enabled = true, onClick = {
                        open = false
                        onSelected(option)
                    })
                }
            }
        }
    }
}
