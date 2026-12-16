package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** A list name and its edited filters stay together until the reader saves or discards both. */
@Composable
internal fun SavedFilterSummary(
    mode: LibraryFilterListMode,
    name: String,
    onName: (String) -> Unit,
    shownCount: Int,
    filters: List<LibraryAppliedFilter>,
    onEdit: () -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Column(modifier.fillMaxWidth()) {
        AppPanelHeader("Smart list", prominent = true, onClose = onClose)
        Column(
            Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            AppTextField(
                value = name, onValueChange = onName,
                modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
                label = { Text("List name") }, singleLine = true,
            )
            AppSettingsRow(
                "Change filters", onClick = onEdit,
                supporting = "${appCount(shownCount)} match now · ${appCount(requireNotNull(mode.countBefore))} before",
            )
            filters.groupBy { it.panel }.forEach { (panel, picks) ->
                AppDivider(Modifier.padding(horizontal = AppLayout.inset), color = colors.hair)
                AppSettingsRow(panel.label, value = picks.joinToString { it.label })
            }
            AppTextButton(onClick = mode.onCancel) { Text(mode.cancelLabel) }
        }
        LoopPrimaryAction(
            mode.primaryLabel, AppIcons.Check, onClick = { mode.onPrimary(name) },
            enabled = mode.primaryEnabled && name.isNotBlank(), modifier = Modifier.padding(AppLayout.inset),
        )
    }
}
