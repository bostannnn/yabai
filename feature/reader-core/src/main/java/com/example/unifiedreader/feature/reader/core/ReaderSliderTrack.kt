package com.example.unifiedreader.feature.reader.core

import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LoopColors

private val TrackHeight = 4.dp
private val ChapterTickWidth = 1.5.dp
private val ChapterTickHeight = 10.dp
private val ChapterTickSpacing = 5.dp
private const val TrackAlpha = 0.15f
private const val ChapterTickAlpha = 0.4f
private const val ChapterTickAlphaHighContrast = 0.8f

/** The slider's track with what is read, and a tick where each chapter begins. */
internal fun DrawScope.drawReaderTrack(
    colors: LoopColors,
    progress: Float,
    isRightToLeft: Boolean,
    chapterMarks: List<Float>,
) {
    val track = Size(size.width, TrackHeight.toPx())
    val start = Offset(0f, center.y - track.height / 2)
    drawRect(colors.onBackground.copy(alpha = TrackAlpha), start, track)
    val offset = if (isRightToLeft) track.width * (1f - progress) else 0f
    drawRect(colors.action, start.copy(x = offset), track.copy(width = track.width * progress))
    if (chapterMarks.isEmpty()) return
    val tick = Size(ChapterTickWidth.toPx(), ChapterTickHeight.toPx())
    forEachChapterTick(chapterMarks, track.width, ChapterTickSpacing.toPx(), isRightToLeft) { mark, x ->
        // Read: the fill's colour. Still ahead: quiet ink. The same on the iPhone.
        val ahead = colors.onBackground.copy(alpha = if (colors.highContrast) ChapterTickAlphaHighContrast else ChapterTickAlpha)
        drawRoundRect(
            color = if (mark <= progress) colors.action else ahead,
            topLeft = Offset(x - tick.width / 2, center.y - tick.height / 2),
            size = tick,
            cornerRadius = CornerRadius(tick.width / 2),
        )
    }
}

/**
 * Thin sorted marks in reading order before mirroring so both directions keep the same chapters. None stands closer
 * than [minSpacing] to the one before or to either end.
 */
internal inline fun forEachChapterTick(
    chapterMarks: List<Float>,
    width: Float,
    minSpacing: Float,
    isRightToLeft: Boolean,
    draw: (mark: Float, x: Float) -> Unit,
) {
    if (width <= 0f) return
    var last = Float.NEGATIVE_INFINITY
    for (mark in chapterMarks) {
        val distance = mark * width
        if (distance >= minSpacing && width - distance >= minSpacing && distance - last >= minSpacing) {
            draw(mark, readerSliderFraction(mark, isRightToLeft) * width)
            last = distance
        }
    }
}
