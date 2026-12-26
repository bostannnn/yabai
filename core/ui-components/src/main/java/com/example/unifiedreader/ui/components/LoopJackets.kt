package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The books behind a choice as covers that overlap: the first whole and in front, each next one a strip at its side.
 * [slots] keeps the room of a full group, so names line up under one another and nothing moves when covers arrive.
 * They only illustrate: the choice beside them carries the name.
 */
@Composable
fun LoopJackets(
    count: Int,
    width: Dp,
    modifier: Modifier = Modifier,
    slots: Int = count,
    picked: Boolean = false,
    cover: @Composable (index: Int, modifier: Modifier) -> Unit,
) {
    val colors = LocalLoopColors.current
    val step = width * LoopJacketDefaults.STEP
    val shown = count.coerceAtMost(slots)
    Box(
        modifier.size(width + step * (slots - 1).coerceAtLeast(0), width * LoopJacketDefaults.RATIO)
            .clearAndSetSemantics { }
            .then(if (picked) Modifier.pickedRing(width, step * (shown - 1).coerceAtLeast(0)) else Modifier),
    ) {
        val jacket = Modifier.size(width, width * LoopJacketDefaults.RATIO)
        if (shown == 0) Box(jacket.background(colors.soft, RoundedCornerShape(LoopJacketDefaults.corner)))
        // The front cover is drawn last.
        for (index in shown - 1 downTo 0) cover(index, Modifier.offset(x = step * index).then(jacket))
    }
}

@Composable
private fun Modifier.pickedRing(width: Dp, beside: Dp): Modifier {
    val ring = LocalLoopColors.current.action
    return drawWithContent {
        drawContent()
        val gap = LoopJacketDefaults.ringGap.toPx()
        val covers = Size((width + beside).toPx(), size.height)
        drawRoundRect(
            ring, Offset(-gap, -gap), Size(covers.width + gap * 2, covers.height + gap * 2),
            CornerRadius(LoopJacketDefaults.corner.toPx() + gap), Stroke(LoopJacketDefaults.ring.toPx()),
        )
    }
}

/** One value of a grid you can pick several of, told apart by its books: a genre with two of its covers. */
@Composable
fun LoopJacketChoice(
    label: String,
    selected: Boolean,
    count: Int?,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    jackets: (@Composable () -> Unit)? = null,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier.clip(RoundedCornerShape(LoopJacketDefaults.choiceCorner))
            .toggleable(value = selected, enabled = enabled, role = Role.Checkbox, onValueChange = { onToggle() })
            .alpha(if (enabled) 1f else AppChoiceDefaults.unavailableAlpha)
            .heightIn(min = LoopJacketDefaults.choiceHeight),
        horizontalArrangement = Arrangement.spacedBy(LoopJacketDefaults.gap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        jackets?.invoke()
        Text(
            label, Modifier.weight(1f), color = if (selected) colors.action else colors.onBackground,
            style = MaterialTheme.typography.labelLarge.copy(fontSize = 14.sp, lineHeight = 18.sp, letterSpacing = (-0.3).sp),
            fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis,
        )
        LoopChoiceEnd(selected, count)
    }
}

/** A way on, told by its books: a genre or a place that the words of a search name. Its arrow leaves the list. */
@Composable
fun LoopJacketRow(
    title: String,
    supporting: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    jackets: @Composable () -> Unit,
) {
    val colors = LocalLoopColors.current
    Row(
        modifier.fillMaxWidth().clip(RoundedCornerShape(AppBookRowDefaults.cornerRadius))
            .clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = LoopJacketDefaults.rowHeight).padding(vertical = 7.dp),
        horizontalArrangement = Arrangement.spacedBy(AppBookRowDefaults.coverGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        jackets()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                title, color = colors.onBackground, maxLines = 2, overflow = TextOverflow.Ellipsis,
                style = MaterialTheme.typography.bodyLarge.copy(fontSize = 16.sp, lineHeight = 21.sp, letterSpacing = (-0.3).sp),
                fontWeight = FontWeight.Bold,
            )
            AppBookRowLine(supporting)
        }
        Icon(LoopIcons.Diagonal, null, Modifier.size(LoopJacketDefaults.check), tint = colors.muted)
    }
}

/** What ends a choice: how many books it has, or the check once it is picked. */
@Composable
internal fun LoopChoiceEnd(selected: Boolean, count: Int?, size: Dp = LoopJacketDefaults.check) {
    val colors = LocalLoopColors.current
    if (selected) {
        Icon(LoopIcons.Check, null, Modifier.size(size), tint = colors.action)
    } else if (count != null) {
        Text(
            appCount(count), color = colors.muted,
            style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp, fontFeatureSettings = "tnum"),
        )
    }
}

object LoopJacketDefaults {
    /** In a header, a grid of values, a list of them, and a search result. */
    val header: Dp = 22.dp
    val grid: Dp = 22.dp
    val row: Dp = 26.dp
    val result: Dp = 31.dp
    val corner: Dp = 3.dp
    internal const val RATIO = 1.5f
    internal const val STEP = 0.44f
    internal val ring = 2.dp
    internal val ringGap = 2.dp
    internal val gap = 10.dp
    internal val choiceHeight = 50.dp
    internal val rowHeight = 62.dp
    internal val choiceCorner = 8.dp
    internal val check = 17.dp
}
