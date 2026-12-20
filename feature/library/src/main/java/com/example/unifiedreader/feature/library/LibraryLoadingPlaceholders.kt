package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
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
import com.example.unifiedreader.ui.components.appSkeletonPulse
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal const val LibraryGridLoadingTag = "library-grid-loading"

/** Use the catalog's actual column count so the jackets keep their place when data arrives. */
@Composable
internal fun LoadingLibraryState(columns: Int, modifier: Modifier = Modifier) {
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
                    Box(
                        Modifier.weight(1f).aspectRatio(LibraryCoverAspectRatio)
                            .appSkeletonPulse().background(LocalLoopColors.current.soft),
                    )
                }
            }
        }
    }
}

private const val GridLoadingRowCount = 3
