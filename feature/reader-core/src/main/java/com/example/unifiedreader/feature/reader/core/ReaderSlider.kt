package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors
import kotlin.math.roundToInt

private val TrackHeight = 4.dp
private val ChapterTickWidth = 1.5.dp
private val ChapterTickHeight = 8.dp
private val ChapterTickSpacing = 6.dp
private const val TrackAlpha = 0.15f
private const val ChapterTickAlpha = 0.55f

/** Preview while dragging and commit once on release. Accessibility seeks in reading order. */
@Composable
fun ReaderSlider(
    position: Float,
    label: String,
    isRightToLeft: Boolean,
    onPreview: (Float?) -> Unit,
    onSeek: (Float) -> Unit,
    modifier: Modifier = Modifier,
    pageCount: Int? = null,
    accessibilityPosition: Float = position,
    onAccessibilitySeek: (Float) -> Unit = onSeek,
    chapterMarks: List<Float> = emptyList(),
) {
    val progress = position.coerceIn(0f, 1f)
    val colors = LocalLoopColors.current
    val seek by rememberUpdatedState(onSeek)
    val preview by rememberUpdatedState(onPreview)
    val seekable = pageCount == null || pageCount > 1
    Canvas(
        modifier.height(44.dp).semantics {
            contentDescription = "Reading position"
            stateDescription = label
            progressBarRangeInfo = readerSliderRange(accessibilityPosition, pageCount)
            if (seekable) setProgress {
                onAccessibilitySeek(it.coerceIn(0f, 1f))
                true
            }
        }.pointerInput(isRightToLeft, seekable) {
            if (!seekable) return@pointerInput
            awaitEachGesture {
                val down = awaitFirstDown()
                down.consume()
                val width = size.width.coerceAtLeast(1)
                preview(readerSliderFraction(down.position.x / width, isRightToLeft))
                try {
                    do {
                        val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id && !it.isConsumed } ?: break
                        change.consume()
                        val fraction = readerSliderFraction(change.position.x / width, isRightToLeft)
                        if (change.pressed) preview(fraction) else seek(fraction)
                    } while (change.pressed)
                } finally {
                    preview(null)
                }
            }
        },
    ) {
        drawReaderTrack(colors, progress, isRightToLeft, chapterMarks)
        val thumb = Size(9.dp.toPx(), 23.dp.toPx())
        val pad = Offset(2.dp.toPx(), 2.dp.toPx())
        val origin = Offset((size.width - thumb.width) * readerSliderFraction(progress, isRightToLeft), center.y - thumb.height / 2)
        val radius = CornerRadius(6.dp.toPx())
        drawRoundRect(colors.edge, origin - Offset(1.dp.toPx(), 1.dp.toPx()), Size(thumb.width + pad.x, thumb.height + pad.y), radius)
        drawRoundRect(colors.raised, origin, thumb, radius)
        drawRoundRect(colors.action, origin + pad, Size(thumb.width - 2 * pad.x, thumb.height - 2 * pad.y), radius)
    }
}

private fun DrawScope.drawReaderTrack(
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
        val color = if (mark <= progress) colors.onAction else colors.onBackground
        drawRoundRect(
            color = color.copy(alpha = ChapterTickAlpha),
            topLeft = Offset(x - tick.width / 2, center.y - tick.height / 2),
            size = tick,
            cornerRadius = CornerRadius(tick.width / 2),
        )
    }
}

/** Thin sorted marks in reading order before mirroring so both directions keep the same chapters. */
internal inline fun forEachChapterTick(
    chapterMarks: List<Float>,
    width: Float,
    minSpacing: Float,
    isRightToLeft: Boolean,
    draw: (mark: Float, x: Float) -> Unit,
) {
    if (width <= 0f) return
    var last = -minSpacing
    for (mark in chapterMarks) {
        val distance = mark * width
        if (mark > 0f && mark < 1f && distance - last >= minSpacing) {
            draw(mark, readerSliderFraction(mark, isRightToLeft) * width)
            last = distance
        }
    }
}

/** Mirror only the physical track. Accessibility and saved progress always increase in reading order. */
fun readerSliderFraction(value: Float, isRightToLeft: Boolean): Float =
    (if (isRightToLeft) 1f - value else value).coerceIn(0f, 1f)

internal fun readerSliderRange(position: Float, pageCount: Int?): ProgressBarRangeInfo =
    ProgressBarRangeInfo(position.coerceIn(0f, 1f), 0f..1f, steps = (pageCount ?: 0).coerceAtLeast(2) - 2)

/** The first and last pages sit at the two ends of the track. */
fun readerPagePosition(index: Int, count: Int): Float =
    if (count > 1) index.coerceIn(0, count - 1).toFloat() / (count - 1) else 0f

/** Seek to the nearest page, including a tap exactly on either end. */
fun readerSeekPage(fraction: Float, count: Int): Int =
    if (count > 1) (fraction.coerceIn(0f, 1f) * (count - 1)).roundToInt().coerceAtMost(count - 1) else 0

/** With two stops TalkBack sends a small continuous step because there are no intermediate stops. */
fun readerAccessiblePage(fraction: Float, count: Int, current: Int): Int = when {
    count == 2 && current == 0 && fraction > 0f -> 1
    count == 2 && current == 1 && fraction < 1f -> 0
    else -> readerSeekPage(fraction, count)
}

/** Reading the first page of a one-page book covers the whole book. */
fun readerPagePercent(index: Int, count: Int): Float =
    if (count > 0) (index.coerceIn(0, count - 1) + 1).toFloat() / count else 0f

/** [position] is the one-based last visible page. Only a known final page forces 100%. */
fun readerDockProgress(progress: Double, position: Int, pageCount: Int): Double {
    val clamped = progress.coerceIn(0.0, 1.0)
    if (position <= 0 || pageCount <= 0) return clamped
    return if (position >= pageCount) 1.0 else clamped.coerceAtMost(BeforeLastPageMaxProgress)
}

/** The most a page before the last can show: rounds to 99%. */
private const val BeforeLastPageMaxProgress = 0.994

private const val FullPercent = 100

fun readerPagePercentLabel(index: Int, count: Int): String {
    val progress = readerDockProgress(readerPagePercent(index, count).toDouble(), index + 1, count)
    return "${(progress.toFloat() * FullPercent).roundToInt()}%"
}
