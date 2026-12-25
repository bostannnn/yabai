package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopFacetButton
import com.example.unifiedreader.ui.components.appCount

@Composable
internal fun LibraryFacetButtons(
    panel: LibraryFilterPanel,
    options: List<LibraryFilterChipOption>,
    onChange: (LibraryFilterState) -> Unit,
) {
    AppSheetLabel(text = panel.label)
    FlowRow(
        Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        options.forEach { option ->
            LoopFacetButton(
                option.label, option.selected, option.count, { onChange(option.toggled) }, enabled = option.available,
            )
        }
    }
}

@Composable
internal fun LibraryGenreGrid(
    options: List<LibraryFilterChipOption>,
    count: Int,
    covers: LibraryFilterSeriesCovers?,
    onChange: (LibraryFilterState) -> Unit,
    onShowAll: () -> Unit,
) {
    val columns = if (LocalDensity.current.fontScale > 1f) 1 else 2
    Column(Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                LibraryFilterPanel.Genre.label, Modifier.weight(1f),
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
            )
            if (count > options.size) {
                AppTextButton(onClick = onShowAll) { Text("All ${appCount(count)}") }
            }
        }
        options.chunked(columns).forEach { pair ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                pair.forEach { option ->
                    val book = covers?.genreCover?.invoke(option.label)
                    LoopFacetButton(
                        option.label, option.selected, option.count, { onChange(option.toggled) },
                        modifier = Modifier.weight(1f), expanded = true,
                        jacket = if (book == null) null else {
                            { modifier -> covers.cover(book, modifier) }
                        },
                    )
                }
                if (pair.size < columns) Spacer(Modifier.weight(1f))
            }
        }
    }
}
