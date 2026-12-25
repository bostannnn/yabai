package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun EpubDock(
    progress: Double,
    position: String,
    onPreview: (Float?) -> Unit,
    onSeek: (Float) -> Unit,
    onContents: () -> Unit,
    // Null until the book's last page shows: a tick within reach on every page finished books by accident.
    onFinish: (() -> Unit)?,
    isRightToLeft: Boolean,
) {
    val colors = LocalLoopColors.current
    val style = MaterialTheme.typography.labelMedium.copy(
        fontSize = 13.sp, fontFeatureSettings = "tnum", letterSpacing = (-0.3).sp,
    )
    val label = buildEpubPercentLabel(progress)
    Row(
        Modifier.epubGlassBar(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Reader.barGap),
    ) {
        EpubControlIcon(LoopIcons.List, "Table of contents", onContents)
        Text(label, color = colors.onBackground, style = style, fontWeight = FontWeight.Bold, maxLines = 1)
        EpubSlider(progress.toFloat().coerceIn(0f, 1f), label, isRightToLeft, onPreview, onSeek, Modifier.weight(1f))
        Text(position, color = colors.onBackground, style = style, fontWeight = FontWeight(520), maxLines = 1)
        if (onFinish != null) EpubControlIcon(LoopIcons.ActionCheck, "Finish book", onFinish, tint = colors.action)
    }
}

@Composable
private fun EpubSlider(
    progress: Float,
    label: String,
    isRightToLeft: Boolean,
    onPreview: (Float?) -> Unit,
    onSeek: (Float) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    val seek by rememberUpdatedState(onSeek)
    val preview by rememberUpdatedState(onPreview)
    Canvas(
        modifier.height(44.dp).semantics {
            contentDescription = "Reading position"
            stateDescription = label
            progressBarRangeInfo = ProgressBarRangeInfo(progress, 0f..1f)
            setProgress {
                seek(it.coerceIn(0f, 1f))
                true
            }
        }.pointerInput(isRightToLeft) {
            awaitEachGesture {
                val down = awaitFirstDown()
                down.consume()
                val width = size.width.coerceAtLeast(1)
                preview(epubSliderFraction(down.position.x / width, isRightToLeft))
                try {
                    do {
                        val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id && !it.isConsumed } ?: break
                        change.consume()
                        val fraction = epubSliderFraction(change.position.x / width, isRightToLeft)
                        if (change.pressed) preview(fraction) else seek(fraction)
                    } while (change.pressed)
                } finally {
                    preview(null)
                }
            }
        },
    ) {
        val track = Size(size.width, 4.dp.toPx())
        val start = Offset(0f, center.y - track.height / 2)
        drawRect(colors.onBackground.copy(alpha = 0.15f), start, track)
        val offset = if (isRightToLeft) track.width * (1f - progress) else 0f
        drawRect(colors.action, start.copy(x = offset), track.copy(width = track.width * progress))
        val thumb = Size(9.dp.toPx(), 23.dp.toPx())
        val pad = Offset(2.dp.toPx(), 2.dp.toPx())
        val origin = Offset((size.width - thumb.width) * epubSliderFraction(progress, isRightToLeft), center.y - thumb.height / 2)
        val radius = CornerRadius(6.dp.toPx())
        drawRoundRect(colors.edge, origin - Offset(1.dp.toPx(), 1.dp.toPx()), Size(thumb.width + pad.x, thumb.height + pad.y), radius)
        drawRoundRect(colors.raised, origin, thumb, radius)
        drawRoundRect(colors.action, origin + pad, Size(thumb.width - 2 * pad.x, thumb.height - 2 * pad.y), radius)
    }
}
