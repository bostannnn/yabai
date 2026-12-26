package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.LoopNameField
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.followsSheet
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
    Column(modifier.fillMaxWidth()) {
        AppPanelHeader("Smart list", prominent = true, onClose = onClose)
        Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
            LoopNameField(
                "List name", name, onName,
                Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap).followsSheet(),
            )
            AppSettingsRow(
                "Change filters", onClick = onEdit, modifier = Modifier.followsSheet(),
                supporting = "${appCount(shownCount)} match now · ${appCount(requireNotNull(mode.countBefore))} before",
            )
            filters.groupBy { it.panel }.forEach { (panel, picks) ->
                AppSheetDivider(Modifier.followsSheet())
                SavedFilterLine(panel.sectionLabel, picks.joinToString { it.label })
            }
        }
        LibraryFilterListFoot(
            mode.copy(primaryEnabled = mode.primaryEnabled && name.isNotBlank(), onPrimary = { mode.onPrimary(name) }),
        )
    }
}

/** What the list keeps of one section: its name, then the values, which wrap rather than end in dots. */
@Composable
private fun SavedFilterLine(label: String, values: String) {
    val colors = LocalLoopColors.current
    Row(
        Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap).followsSheet(),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        Text(label, Modifier.alignByBaseline(), color = colors.muted, style = MaterialTheme.typography.labelLarge)
        Text(
            values, Modifier.weight(1f).alignByBaseline(), color = colors.onBackground, textAlign = TextAlign.End,
            style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.Bold,
        )
    }
}
