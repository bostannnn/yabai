package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import com.example.unifiedreader.ui.components.AppLayout

internal const val LibraryGridLoadingTag = "library-grid-loading"

/** Use the catalog's actual column count so the jackets keep their place when data arrives. */
@Composable
internal fun LoadingLibraryState(columns: Int, size: LibraryCoverSize, modifier: Modifier = Modifier) {
    Column(
        modifier = modifier.fillMaxWidth().testTag(LibraryGridLoadingTag).semantics {
            contentDescription = "Loading library"
            progressBarRangeInfo = ProgressBarRangeInfo.Indeterminate
            liveRegion = LiveRegionMode.Polite
        },
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        repeat(GridLoadingRowCount) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                repeat(columns) {
                    LibraryGridPlaceholderCard(size, Modifier.weight(1f), firstLoad = true)
                }
            }
        }
    }
}

private const val GridLoadingRowCount = 3
