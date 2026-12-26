package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopFacetButton
import com.example.unifiedreader.ui.components.LoopJacketChoice
import com.example.unifiedreader.ui.components.LoopJacketDefaults
import com.example.unifiedreader.ui.components.followsSheet

/** A short section's values side by side: Library, Format, Location, and the four lengths. */
@Composable
internal fun LibraryFacetButtons(
    options: List<LibraryFilterChipOption>,
    onChange: (LibraryFilterState) -> Unit,
    modifier: Modifier = Modifier,
) {
    FlowRow(
        modifier.fillMaxWidth().padding(horizontal = AppLayout.inset).followsSheet(),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        options.forEach { option ->
            LoopFacetButton(
                option.label, option.selected, option.count, { onChange(option.toggled) }, enabled = option.available,
            )
        }
    }
}

/** Genres two by two, each told by two of its books; one by one once the text is too large for a pair. */
@Composable
internal fun LibraryGenreGrid(
    options: List<LibraryFilterChipOption>,
    covers: LibraryFilterCovers?,
    onChange: (LibraryFilterState) -> Unit,
) {
    val columns = if (LocalDensity.current.fontScale > LargeText) 1 else 2
    Column(Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset)) {
        options.chunked(columns).forEach { pair ->
            Row(Modifier.fillMaxWidth().followsSheet(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                pair.forEach { option ->
                    LoopJacketChoice(
                        option.label, option.selected, option.count, { onChange(option.toggled) },
                        modifier = Modifier.weight(1f), enabled = option.available,
                        jackets = covers?.let {
                            {
                                LibraryValueJackets(it, LibraryFilterPanel.Genre, option.label, LoopJacketDefaults.grid, option.selected)
                            }
                        },
                    )
                }
                if (pair.size < columns) Spacer(Modifier.weight(1f))
            }
        }
    }
}

private const val LargeText = 1.15f
