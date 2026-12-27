package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appSkeletonPulse
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/** First load and unloaded paging slots reserve the same caption as the grid. */
@Composable
internal fun LibraryGridPlaceholderCard(
    size: LibraryCoverSize,
    modifier: Modifier = Modifier,
    firstLoad: Boolean = false,
) {
    val small = libraryGridCoverImageVariant(size.cellSizeDp) == LibraryCoverImageVariant.Grid
    val caption = gridCaptionHeight(small, size.showsTitle)
    val blockColor = if (firstLoad) LocalLoopColors.current.soft else UnifiedReaderThemeTokens.colors.surfaceRaised
    val coverShape = RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius)
    Column(modifier.fillMaxWidth().appSkeletonPulse()) {
        Box(
            Modifier.fillMaxWidth().aspectRatio(LibraryCoverAspectRatio)
                .then(if (firstLoad) Modifier else Modifier.clip(coverShape))
                .background(blockColor),
        )
        if (firstLoad || !size.showsTitle) {
            Spacer(Modifier.height(caption))
        } else {
            Column(
                Modifier.fillMaxWidth().height(caption),
                verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap, Alignment.CenterVertically),
            ) {
                val line = Modifier.height(12.dp).clip(coverShape).background(blockColor)
                Box(line.fillMaxWidth())
                Box(line.fillMaxWidth(fraction = 0.6f))
            }
        }
    }
}
