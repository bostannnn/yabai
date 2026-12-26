package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Immutable
import androidx.compose.ui.geometry.Offset
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopReaderDefaults

/** The centre is in the original viewport's pixels, just like the unscaled page. */
@Immutable
data class ReaderPreviewTransform(val scale: Float, val center: Offset)

/** Fit the live page beside a wide panel or above a phone sheet, preserving the page's proportions. */
fun readerPreviewTransform(width: Float, height: Float, density: Float = 1f): ReaderPreviewTransform {
    val center = Offset(width / 2f, height / 2f)
    val unchanged = ReaderPreviewTransform(1f, center)
    if (width <= 0f || height < AppWindowHeight.MediumMinDp * density || density <= 0f) return unchanged
    return when {
        width >= AppWindowWidth.ExpandedMinDp * density -> {
            val reserved = LoopReaderDefaults.settingsWidth + AppSideSheetDefaults.margin + AppLayout.gridGap
            val space = width - reserved.value * density
            ReaderPreviewTransform(space / width, Offset(space / 2f, center.y))
        }
        width < AppWindowWidth.MediumMinDp * density -> {
            val space = height * (1f - ReadingSettingsFraction)
            val margin = AppLayout.headingGap.value * density
            ReaderPreviewTransform((space - 2 * margin) / height, Offset(center.x, space / 2f))
        }
        else -> unchanged
    }
}
