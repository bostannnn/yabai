package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.components.LoopDetailSheet

/** A choice changes only the open draft. The editor owns Done and Cancel. */
@Composable
internal fun <T> ListEditorChoice(
    title: String,
    options: List<T>,
    selected: T,
    label: (T) -> String,
    summary: String = label(selected),
    onSelected: (T) -> Unit,
) {
    var open by remember { mutableStateOf(false) }
    val stacked = LocalDensity.current.fontScale > 1.3f
    val current = label(selected)
    val color = LocalLoopColors.current.action
    AppSettingsRow(
        title = title,
        supporting = if (stacked) current else null,
        supportingColor = color,
        onClick = { open = true },
        horizontalInset = 0.dp,
        showChevron = false,
        trailing = {
            if (!stacked) Text(summary, color = color)
            Icon(AppIcons.KeyboardArrowDown, null, tint = color)
        },
    )
    if (open) {
        LoopDetailSheet(onDismissRequest = { open = false }) {
            AppPanelHeader(title, onClose = { dismiss() })
            Column(
                Modifier.verticalScroll(rememberScrollState()).padding(horizontal = AppLayout.inset)
                    .padding(bottom = AppLayout.contentBottom),
            ) {
                options.forEach { option ->
                    val checked = option == selected
                    AppSettingsRow(
                        title = label(option),
                        modifier = Modifier.semantics { this.selected = checked },
                        showChevron = false,
                        horizontalInset = 0.dp,
                        trailing = { AppRoundCheck(checked = checked) },
                        onClick = {
                            open = false
                            onSelected(option)
                        },
                    )
                }
            }
        }
    }
}
