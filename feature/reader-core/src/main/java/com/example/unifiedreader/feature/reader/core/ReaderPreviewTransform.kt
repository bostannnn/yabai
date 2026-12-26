package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Immutable
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopReaderDefaults

/** The centre is in the original viewport's pixels, just like the unscaled page. */
@Immutable
data class ReaderPreviewTransform(val scale: Float, val center: Offset)

/**
 * Fit the live page beside a wide panel or above a phone sheet, preserving the page's proportions.
 * [page] is the part of the viewport the page fills, so black bars around it don't make the preview smaller.
 */
fun readerPreviewTransform(
    width: Float,
    height: Float,
    density: Float = 1f,
    page: Size = Size(width, height),
): ReaderPreviewTransform {
    val center = Offset(width / 2f, height / 2f)
    val unchanged = ReaderPreviewTransform(1f, center)
    val drawn = width > 0f && density > 0f && page.width > 0f && page.height > 0f
    if (!drawn || height < AppWindowHeight.MediumMinDp * density) return unchanged
    val margin = AppLayout.headingGap.value * density
    fun fit(room: Size) = minOf(room.width / page.width, room.height / page.height, 1f)
    return when {
        width >= AppWindowWidth.ExpandedMinDp * density -> {
            val reserved = LoopReaderDefaults.settingsWidth + AppSideSheetDefaults.margin + AppLayout.gridGap
            val left = AppLayout.gridGap.value * density
            val space = width - reserved.value * density - left
            ReaderPreviewTransform(fit(Size(space, height - 2 * margin)), Offset(left + space / 2f, center.y))
        }
        width < AppWindowWidth.MediumMinDp * density -> {
            val space = height * (1f - ReadingSettingsFraction)
            ReaderPreviewTransform(fit(Size(width - 2 * margin, space - 2 * margin)), Offset(center.x, space / 2f))
        }
        else -> unchanged
    }
}
