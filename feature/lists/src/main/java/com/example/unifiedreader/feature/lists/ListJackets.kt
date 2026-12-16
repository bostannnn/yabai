package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import com.example.unifiedreader.feature.library.LibraryCoverAspectRatio
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppListCover
import com.example.unifiedreader.ui.components.AppListCoverDefaults
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/** Loop stacks short lists diagonally so even two books are recognisable as a list. */
@Composable
internal fun ListJackets(
    count: Int,
    modifier: Modifier = Modifier,
    cell: @Composable (Int, Modifier) -> Unit,
) {
    val colors = LocalLoopColors.current
    Box(modifier.fillMaxWidth().aspectRatio(LibraryCoverAspectRatio)) {
        if (count in 2 until AppListCoverDefaults.mosaicCount) {
            val shape = RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius)
            repeat(count) { index ->
                val alignment = when (index) {
                    0 -> Alignment.TopStart
                    count - 1 -> Alignment.BottomEnd
                    else -> Alignment.Center
                }
                cell(
                    index,
                    Modifier.align(alignment).fillMaxSize(JacketFraction).clip(shape)
                        .border(AppListCoverDefaults.gap, colors.background, shape),
                )
            }
        } else {
            AppListCover(count, cell = cell)
            if (count == 0) Icon(AppIcons.ViewList, null, Modifier.align(Alignment.Center), tint = colors.action)
        }
    }
}

private const val JacketFraction = 0.76f
