package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopMembershipRow

@Composable
fun LibrarySourcePicker(
    sources: List<SourceType>,
    selected: SourceType,
    items: List<ReadableItem>,
    cover: @Composable (ReadableItem, Modifier) -> Unit,
    onSelect: (SourceType) -> Unit,
    onOrder: () -> Unit,
    onAdd: (() -> Unit)?,
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var pending by remember { mutableStateOf<(() -> Unit)?>(null) }
    LoopDetailSheet(
        onDismissRequest = {
            onDismiss()
            pending?.invoke()
        },
        modifier = modifier,
        // Under the source's name, which starts the bar.
        options = AppSheetOptions(AppFloatingPanelPlacement.Start, AppSideSheetDefaults.optionsWidth),
    ) {
        AppPanelHeader("Library", onClose = { dismiss() }, prominent = true)
        Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
            sources.forEach { source ->
                val preview = remember(items, source) { SourceBookPreview(source, items) }
                val sample = preview.sample.take(3)
                LoopMembershipRow(
                    label = source.displayName(),
                    supporting = preview.label,
                    checked = source == selected,
                    leading = {
                        Row(
                            Modifier.width(64.dp).clearAndSetSemantics {},
                            horizontalArrangement = Arrangement.spacedBy((-21).dp),
                        ) {
                            if (sample.isEmpty()) Icon(source.navigationIcon(), null)
                            sample.forEach { cover(it, Modifier.size(34.dp, 51.dp)) }
                        }
                    },
                    onChange = { pending = { onSelect(source) }; this@LoopDetailSheet.dismiss() },
                )
            }
            AppSheetDivider()
            if (onAdd != null) {
                AppSettingsRow("Add a server", icon = AppIcons.Add, onClick = { pending = onAdd; this@LoopDetailSheet.dismiss() })
            }
            AppSettingsRow("Source order", icon = AppIcons.SwapVert, onClick = { pending = onOrder; this@LoopDetailSheet.dismiss() })
        }
    }
}
