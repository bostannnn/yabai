package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader
import com.example.unifiedreader.ui.components.loopReaderBar
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

private val ControlSize = 44.dp

/** The header and the dock float on the same glass, even when the dock holds a strip. */
@Composable
fun Modifier.readerGlassBar(): Modifier =
    fillMaxWidth().heightIn(min = Reader.barHeight).loopReaderBar().keepTapsOnBar().padding(Reader.barPadding)

/** A tap between a bar's buttons stays on the bar. Without this it lands on the page below and turns it. */
internal fun Modifier.keepTapsOnBar(): Modifier = pointerInput(Unit) { detectTapGestures { } }

@Composable
fun ReaderControlIcon(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    tint: Color = LocalLoopColors.current.onBackground,
    enabled: Boolean = true,
) {
    AppIconButton(modifier = modifier.size(ControlSize).clip(CircleShape), onClick = onClick, enabled = enabled) {
        Icon(icon, contentDescription = label, tint = if (enabled) tint else tint.copy(alpha = 0.38f), modifier = Modifier.size(21.dp))
    }
}

/** Reserve the same space on both sides so a second action never pushes the title off centre. */
@Composable
fun ReaderHeader(
    title: String,
    subtitle: String?,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    actionCount: Int = 1,
    actions: @Composable RowScope.() -> Unit,
) {
    val colors = LocalLoopColors.current
    val clearance = ControlSize * actionCount.coerceAtLeast(1) + Reader.barGap
    Box(modifier.readerGlassBar()) {
        ReaderControlIcon(LoopIcons.Left, "Back to library", onBack, Modifier.align(Alignment.CenterStart))
        Column(
            modifier = Modifier.align(Alignment.Center).fillMaxWidth().padding(horizontal = clearance),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Text(
                title, color = colors.onBackground, fontWeight = FontWeight(740), fontSize = 15.sp,
                lineHeight = 21.sp, letterSpacing = (-0.3).sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            if (subtitle != null) {
                Text(
                    subtitle, color = colors.muted, fontWeight = FontWeight(510), fontSize = 12.sp,
                    lineHeight = 17.sp, letterSpacing = (-0.3).sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
        }
        Row(Modifier.align(Alignment.CenterEnd), verticalAlignment = Alignment.CenterVertically, content = actions)
    }
}

/** The strip unfolds above the controls so the reader can keep a finger on the slider. */
@Composable
fun ReaderLoopDock(
    modifier: Modifier = Modifier,
    strip: (@Composable () -> Unit)? = null,
    stripVisible: Boolean = true,
    row: @Composable RowScope.() -> Unit,
) {
    Column(modifier.readerGlassBar()) {
        if (strip != null) {
            AnimatedVisibility(
                visible = stripVisible,
                enter = expandVertically(AppMotion.spatial(), expandFrom = Alignment.Bottom) + fadeIn(AppMotion.effects()),
                exit = shrinkVertically(AppMotion.spatial(), shrinkTowards = Alignment.Bottom) + fadeOut(AppMotion.effects()),
            ) { strip() }
        }
        Row(
            Modifier.fillMaxWidth().heightIn(min = ControlSize),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Reader.barGap),
            content = row,
        )
    }
}

/** A page's percentage counts the page itself. Its [position] starts at zero on page one. */
@Composable
fun RowScope.ReaderDockSeek(
    percentLabel: String,
    positionLabel: String,
    position: Float,
    isRightToLeft: Boolean,
    onPreview: (Float?) -> Unit,
    onSeek: (Float) -> Unit,
    modifier: Modifier = Modifier,
    pageCount: Int? = null,
    accessibilityPosition: Float = position,
    onAccessibilitySeek: (Float) -> Unit = onSeek,
    chapterMarks: List<Float> = emptyList(),
) {
    val colors = LocalLoopColors.current
    val style = MaterialTheme.typography.labelMedium.copy(
        fontSize = 13.sp, fontFeatureSettings = "tnum", letterSpacing = (-0.3).sp,
    )
    Row(
        modifier.weight(1f),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Reader.barGap),
    ) {
        Text(percentLabel, color = colors.onBackground, style = style, fontWeight = FontWeight.Bold, maxLines = 1)
        ReaderSlider(
            position, percentLabel, isRightToLeft, onPreview, onSeek, Modifier.weight(1f), pageCount,
            accessibilityPosition = accessibilityPosition,
            onAccessibilitySeek = onAccessibilitySeek,
            chapterMarks = chapterMarks,
        )
        Text(positionLabel, color = colors.onBackground, style = style, fontWeight = FontWeight(520), maxLines = 1)
    }
}

/**
 * Finish shows on the last page only. It slides in, so the slider beside it doesn't jump. While it's away
 * the empty box still counts as a neighbour, whose gap keeps the page count clear of the bar's round corner.
 */
@Composable
fun ReaderDockFinish(onFinish: (() -> Unit)?, modifier: Modifier = Modifier) {
    Box(modifier) {
        FinishButton(onFinish)
    }
}

@Composable
private fun FinishButton(onFinish: (() -> Unit)?) {
    AnimatedVisibility(
        visible = onFinish != null,
        enter = expandHorizontally(AppMotion.spatial()) + fadeIn(AppMotion.effects()),
        exit = shrinkHorizontally(AppMotion.spatial()) + fadeOut(AppMotion.effects()),
    ) {
        ReaderControlIcon(
            LoopIcons.ActionCheck, "Finish book", { onFinish?.invoke() }, tint = LocalLoopColors.current.action,
        )
    }
}
