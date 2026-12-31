package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

/** One of a set. A sort shows the [order] it runs in ("Newest first"): choosing it again turns that round. */
@Composable
fun LoopChoice(
    label: String,
    icon: ImageVector,
    selected: Boolean,
    enabled: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    order: String? = null,
) {
    val colors = LocalLoopColors.current
    val ink = when {
        !enabled -> colors.muted
        selected -> colors.action
        else -> colors.onBackground
    }
    Row(
        modifier.clip(RoundedCornerShape(AppLayout.gridGap))
            .semantics { if (order != null) onClick("Reverse the order", null) }
            .selectable(selected, enabled = enabled, role = Role.RadioButton, onClick = onClick)
            .heightIn(min = 50.dp).padding(vertical = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, tint = if (selected) ink else colors.muted, modifier = Modifier.size(18.dp))
        Column(Modifier.weight(1f, fill = false)) {
            Text(label, color = ink, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.bodyMedium.copy(fontSize = 15.sp))
            if (order != null) {
                Row(horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(order, color = colors.muted, style = MaterialTheme.typography.bodySmall)
                    Icon(AppIcons.SwapVert, null, tint = ink, modifier = Modifier.size(14.dp))
                }
            }
        }
        if (selected) Icon(LoopIcons.Check, null, tint = ink, modifier = Modifier.size(16.dp))
    }
}

/** The caller supplies one jacket from its loaded window. The kit owns the scale and fallback. */
val LocalScaleJacket = androidx.compose.runtime.staticCompositionLocalOf<(@Composable (Modifier) -> Unit)?> { null }

/** Real discrete stops. Keep SetProgress available to adjustable accessibility services. */
@Composable
fun LoopCoverScale(
    labels: List<String>,
    index: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Column(modifier.adjustableCoverSize(labels, index, onSelect), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppSheetLabel("Cover size", Modifier.clearAndSetSemantics {}, value = labels[index], horizontalInset = 0.dp)
        val scale = Modifier.selectableGroup()
        if (LocalDensity.current.fontScale > 1.3f) {
            Column(scale) {
                labels.forEachIndexed { i, label ->
                    LoopChoice(label, LoopIcons.Book, i == index, true, { onSelect(i) }, Modifier.fillMaxWidth())
                }
            }
        } else {
            Row(scale.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                labels.forEachIndexed { i, label ->
                    CoverStop(i, label, i == index, { onSelect(i) }, Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun CoverStop(index: Int, label: String, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val shape = RoundedCornerShape(14.dp)
    val width = 14.dp + 5.dp * index
    Column(
        modifier.clip(shape).background(if (selected) colors.wash else Color.Transparent)
            .border(1.dp, if (selected) colors.edge else Color.Transparent, shape)
            .selectable(selected, role = Role.RadioButton, onClick = onClick)
            .padding(vertical = AppLayout.headingGap),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Box(Modifier.size(52.dp), contentAlignment = Alignment.BottomCenter) {
            val jacket = LocalScaleJacket.current
            val bounds = Modifier.size(width, width * 1.5f).clip(RoundedCornerShape(3.dp)).clearAndSetSemantics {}
            if (jacket != null) {
                jacket(bounds)
            } else {
                Box(bounds.background(colors.action)) {
                    Box(Modifier.width(3.dp).fillMaxHeight().background(colors.onAction.copy(alpha = 0.26f)))
                    Box(Modifier.align(Alignment.Center).size(width * 0.42f).border(1.dp, colors.onAction, CircleShape))
                }
            }
        }
        Text(label, fontWeight = FontWeight.Bold, fontSize = 12.sp, color = if (selected) colors.action else colors.muted)
    }
}

private fun Modifier.adjustableCoverSize(labels: List<String>, index: Int, onSelect: (Int) -> Unit) = semantics {
    contentDescription = "Cover size"
    stateDescription = labels[index]
    progressBarRangeInfo = ProgressBarRangeInfo(index.toFloat(), 0f..labels.lastIndex.toFloat(), labels.size - 2)
    setProgress { value ->
        if (!value.isFinite()) return@setProgress false
        val next = value.roundToInt().coerceIn(labels.indices)
        if (next != index) onSelect(next)
        next != index
    }
}

data class LoopCountOption(val label: String, val count: Int?, val selected: Boolean, val icon: ImageVector? = null)

@Composable
fun LoopCountBands(options: List<LoopCountOption>, onToggle: (Int) -> Unit, modifier: Modifier = Modifier) {
    val total = options.sumOf { it.count ?: 0 }.coerceAtLeast(1)
    val columns = when {
        LocalDensity.current.fontScale > 1.3f -> 1
        currentAppWindowWidth() == AppWindowWidth.Compact -> 3
        else -> options.size.coerceAtLeast(1)
    }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        options.indices.chunked(columns).forEach { indices ->
            Row(Modifier.fillMaxWidth()) {
                indices.forEach { index ->
                    CountBand(index, options[index], total, Modifier.weight(1f)) { onToggle(index) }
                }
                if (indices.size < columns) Box(Modifier.weight((columns - indices.size).toFloat()))
            }
        }
    }
}

@Composable
private fun CountBand(index: Int, option: LoopCountOption, total: Int, modifier: Modifier = Modifier, toggle: () -> Unit) {
    val colors = LocalLoopColors.current
    val accent = when (index) {
        0 -> colors.action
        1 -> colors.positive
        else -> colors.spot
    }
    val available = option.selected || option.count != 0
    Column(
        modifier.clip(RoundedCornerShape(LoopLayout.controlRadius)).alpha(if (available) 1f else LoopMenuDefaults.disabledAlpha)
            .toggleable(value = option.selected, enabled = available, role = Role.Checkbox, onValueChange = { toggle() })
            .padding(AppLayout.headingGap),
    ) {
        Box(Modifier.fillMaxWidth().height(5.dp).clip(CircleShape).background(colors.hair)) {
            Box(Modifier.fillMaxWidth((option.count ?: 0).toFloat() / total).fillMaxHeight().background(accent))
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                option.count?.let(::appCount) ?: "–", modifier = Modifier.weight(1f),
                color = if (option.selected) accent else colors.onBackground,
                style = MaterialTheme.typography.headlineSmall.copy(fontSize = 28.sp, lineHeight = 36.sp, letterSpacing = (-1.4).sp),
                fontWeight = FontWeight(780),
            )
            if (option.selected) Icon(LoopIcons.Check, null, Modifier.size(16.dp), tint = accent)
        }
        val ink = if (option.selected) accent else colors.muted
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(LoopLayout.readingLabelGap)) {
            option.icon?.let { Icon(it, null, Modifier.size(AppLayout.gridGap), tint = ink) }
            Text(option.label, color = ink, style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp))
        }
    }
}

/** A value picked in Filters: a tap opens where it was picked, the cross takes it away. */
@Composable
fun LoopAppliedFilter(label: String, onEdit: () -> Unit, onRemove: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Row(
        modifier.height(IntrinsicSize.Min).drawBehind {
            // The pill is lower than what a finger may hit.
            val slack = 4.dp.toPx()
            val pill = Size(size.width, size.height - slack * 2)
            val corner = CornerRadius(pill.height / 2)
            drawRoundRect(colors.wash, Offset(0f, slack), pill, corner)
            val line = 1.dp.toPx()
            drawRoundRect(
                colors.edge, Offset(line / 2, slack + line / 2), Size(pill.width - line, pill.height - line), corner, Stroke(line),
            )
        },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.clip(CircleShape).clickable(role = Role.Button, onClick = onEdit).heightIn(min = 48.dp)
                .padding(start = AppLayout.gridGap).widthIn(max = 200.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            Text(
                label, maxLines = 1, overflow = TextOverflow.Ellipsis, color = colors.onWash,
                style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold,
            )
        }
        AppIconButton(onClick = onRemove, modifier = Modifier.width(40.dp)) {
            Icon(LoopIcons.Close, "Remove $label", Modifier.size(15.dp), tint = colors.onWash)
        }
    }
}
