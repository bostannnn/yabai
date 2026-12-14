package com.example.unifiedreader.feature.reader.core

import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.setProgress
import kotlin.math.roundToInt
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection

/**
 * The dock's progress row after its leading button: the percentage, the slider and the position
 * ("p. 37 / 412", "2–3 / 8"). The slider is an 8 dp track filled in the accent to the reading
 * position, with 2 × 14 dp ticks at the chapters and a 4 × 20 dp knob. While the knob is
 * dragged the fill follows the finger; the reader only moves on release, so a long drag does not
 * load every page it passes.
 */
@Composable
fun RowScope.ReaderDockProgress(
    progress: Float,
    percentLabel: String,
    positionLabel: String,
    readingDirection: ComicReadingDirection = ComicReadingDirection.LTR,
    chapterMarks: List<Float> = emptyList(),
    pageCount: Int? = null,
    onProgressSelected: ((Float) -> Unit)? = null,
) {
    val tokens = readerOverlayTokens()
    val colors = LocalLoopColors.current
    var dragProgress by remember { mutableStateOf<Float?>(null) }
    val clampedProgress = (dragProgress ?: progress).coerceIn(0f, 1f)
    val metaStyle = MaterialTheme.typography.labelMedium.copy(
        fontSize = 13.sp,
        fontWeight = FontWeight.SemiBold,
        fontFeatureSettings = "tnum",
    )
    Text(
        text = percentLabel,
        modifier = Modifier.clearAndSetSemantics { },
        style = metaStyle,
        color = colors.action,
        maxLines = 1,
        overflow = TextOverflow.Clip,
    )
    Canvas(
        modifier = Modifier
            .weight(1f)
            .height(ReaderDockDefaults.sliderTouchHeight)
            .semantics {
                contentDescription = "Reading position"
                stateDescription = percentLabel
                progressBarRangeInfo = readerSeekRange(progress, pageCount)
                if (onProgressSelected != null && (pageCount == null || pageCount > 1)) {
                    setProgress { requested ->
                        onProgressSelected(requested.coerceIn(0f, 1f))
                        true
                    }
                }
            }
            .readerSeekGestures(readingDirection, onProgressSelected, { dragProgress }, { dragProgress = it }),
    ) {
        drawReaderTrack(tokens, colors.action, clampedProgress, chapterMarks, readingDirection)
    }
    Text(
        text = positionLabel,
        style = metaStyle,
        color = tokens.colors.secondaryText,
        maxLines = 1,
        overflow = TextOverflow.Clip,
    )
}

private fun Modifier.readerSeekGestures(
    direction: ComicReadingDirection,
    select: ((Float) -> Unit)?,
    preview: () -> Float?,
    updatePreview: (Float?) -> Unit,
): Modifier {
    if (select == null) return this
    fun fraction(x: Float, width: Int) = resolveReaderProgressSelection(x / width, direction)
    return pointerInput(select, direction) {
        detectTapGestures { if (size.width > 0) select(fraction(it.x, size.width)) }
    }.pointerInput(select, direction) {
        detectHorizontalDragGestures(
            onDragStart = { if (size.width > 0) updatePreview(fraction(it.x, size.width)) },
            onDragEnd = {
                preview()?.let(select)
                updatePreview(null)
            },
            onDragCancel = { updatePreview(null) },
            onHorizontalDrag = { change, _ ->
                if (size.width > 0) updatePreview(fraction(change.position.x, size.width))
                change.consume()
            },
        )
    }
}

private fun DrawScope.drawReaderTrack(
    tokens: ReaderOverlayTokens,
    accent: Color,
    progress: Float,
    chapterMarks: List<Float>,
    readingDirection: ComicReadingDirection,
) {
    val visualProgress = orientReaderProgress(progress, readingDirection)
    val fillRange = resolveReaderProgressFillRange(progress, readingDirection)
    val centerY = size.height / 2f
    val trackHeight = ReaderDockDefaults.trackHeight.toPx()
    val trackTop = centerY - trackHeight / 2f
    val radius = CornerRadius(trackHeight / 2f)
    drawRoundRect(
        color = tokens.colors.track,
        topLeft = Offset(0f, trackTop),
        size = Size(size.width, trackHeight),
        cornerRadius = radius,
    )
    val fillStart = size.width * fillRange.startFraction
    val fillEnd = size.width * fillRange.endFraction
    if (fillEnd > fillStart) {
        drawRoundRect(
            color = accent,
            topLeft = Offset(fillStart, trackTop),
            size = Size(fillEnd - fillStart, trackHeight),
            cornerRadius = radius,
        )
    }
    val tickWidth = ReaderDockDefaults.tickWidth.toPx()
    val tickHalfHeight = ReaderDockDefaults.tickHeight.toPx() / 2f
    chapterMarks
        .asSequence()
        .map { mark -> orientReaderProgress(progress = mark.coerceIn(0f, 1f), readingDirection = readingDirection) }
        .filter { it > 0f && it < 1f }
        .distinct()
        .forEach { mark ->
            val x = size.width * mark
            // A tick reads against what is under it: the fill or the bare track.
            val onFill = x in fillStart..fillEnd
            drawRoundRect(
                color = if (onFill) tokens.colors.container.copy(alpha = 0.55f) else tokens.colors.secondaryText.copy(alpha = 0.7f),
                topLeft = Offset(x - tickWidth / 2f, centerY - tickHalfHeight),
                size = Size(tickWidth, tickHalfHeight * 2f),
                cornerRadius = CornerRadius(tickWidth / 2f),
            )
        }
    val knobWidth = ReaderDockDefaults.knobWidth.toPx().coerceAtMost(size.width)
    val knobHeight = ReaderDockDefaults.knobHeight.toPx()
    val knobX = (size.width * visualProgress).coerceIn(knobWidth / 2f, size.width - knobWidth / 2f)
    drawRoundRect(
        color = tokens.colors.primaryText,
        topLeft = Offset(knobX - knobWidth / 2f, centerY - knobHeight / 2f),
        size = Size(knobWidth, knobHeight),
        cornerRadius = CornerRadius(knobWidth / 2f),
    )
}

/** Sizes of the dock's row and slider (the 8.7 spec). */
object ReaderDockDefaults {
    val rowHeight: Dp = 60.dp
    val trackHeight: Dp = 8.dp
    val tickWidth: Dp = 2.dp
    val tickHeight: Dp = 14.dp
    val knobWidth: Dp = 4.dp
    val knobHeight: Dp = 20.dp

    /** The slider's touch target; the track is drawn centred in it. */
    val sliderTouchHeight: Dp = 48.dp
}

internal fun orientReaderProgress(
    progress: Float,
    readingDirection: ComicReadingDirection,
): Float = when (readingDirection) {
    ComicReadingDirection.LTR -> progress.coerceIn(0f, 1f)
    ComicReadingDirection.RTL -> 1f - progress.coerceIn(0f, 1f)
}

internal data class ReaderProgressFillRange(
    val startFraction: Float,
    val endFraction: Float,
)

internal fun resolveReaderProgressFillRange(
    progress: Float,
    readingDirection: ComicReadingDirection,
): ReaderProgressFillRange {
    val visualProgress = orientReaderProgress(
        progress = progress,
        readingDirection = readingDirection,
    )
    return when (readingDirection) {
        ComicReadingDirection.LTR -> ReaderProgressFillRange(
            startFraction = 0f,
            endFraction = visualProgress,
        )
        ComicReadingDirection.RTL -> ReaderProgressFillRange(
            startFraction = visualProgress,
            endFraction = 1f,
        )
    }
}

internal fun resolveReaderProgressSelection(
    horizontalFraction: Float,
    readingDirection: ComicReadingDirection,
): Float = when (readingDirection) {
    ComicReadingDirection.LTR -> horizontalFraction.coerceIn(0f, 1f)
    ComicReadingDirection.RTL -> 1f - horizontalFraction.coerceIn(0f, 1f)
}

// The displayed fraction counts the current page. Seek positions start at zero on page one.
internal fun readerSeekRange(progress: Float, pageCount: Int?): ProgressBarRangeInfo {
    if (pageCount == null || pageCount <= 1) return ProgressBarRangeInfo(progress.coerceIn(0f, 1f), 0f..1f)
    val index = ((progress * pageCount).roundToInt() - 1).coerceIn(0, pageCount - 1)
    return ProgressBarRangeInfo(index.toFloat() / (pageCount - 1), 0f..1f, steps = pageCount - 2)
}
