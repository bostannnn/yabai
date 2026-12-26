package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** One stop on an [AppTimeline]: a pile (a century, a decade) or, with [period], a named period. */
data class AppTimelineEntry(
    val key: String,
    val label: String,
    val count: Int?,
    val selected: Boolean,
    val period: Boolean = false,
)

/**
 * Time as one line down the start: a dot per pile in time order, the named periods placed where they fall,
 * smaller and in italics. A tap picks or drops the entry.
 */
@Composable
fun AppTimeline(
    entries: List<AppTimelineEntry>,
    onToggle: (AppTimelineEntry) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier.fillMaxWidth()) {
        entries.forEachIndexed { index, entry ->
            AppTimelineRow(
                entry = entry,
                first = index == 0,
                last = index == entries.lastIndex,
                onClick = { onToggle(entry) },
            )
        }
    }
}

@Composable
private fun AppTimelineRow(entry: AppTimelineEntry, first: Boolean, last: Boolean, onClick: () -> Unit) {
    val colors = LocalLoopColors.current
    val lineColor = colors.edge
    val dotSize = when {
        entry.selected -> AppTimelineDefaults.selectedDot
        entry.period -> AppTimelineDefaults.periodDot
        else -> AppTimelineDefaults.dot
    }
    val dotColor = when {
        entry.selected -> colors.action
        else -> colors.muted
    }
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(AppTimelineDefaults.rowHeight)
            .toggleable(value = entry.selected, role = Role.Checkbox, onValueChange = { onClick() }),
        horizontalArrangement = Arrangement.spacedBy(AppTimelineDefaults.gap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            modifier = Modifier
                .width(AppTimelineDefaults.railWidth)
                .fillMaxHeight()
                .drawBehind {
                    val stroke = AppTimelineDefaults.line.toPx()
                    val clear = dotSize.toPx() / 2 + AppTimelineDefaults.ring.toPx()
                    // The line runs from the first dot to the last, not past them, and stops short of each.
                    if (!first) drawLine(lineColor, Offset(center.x, 0f), Offset(center.x, center.y - clear), stroke)
                    if (!last) drawLine(lineColor, Offset(center.x, center.y + clear), Offset(center.x, size.height), stroke)
                    drawCircle(dotColor, dotSize.toPx() / 2)
                },
        )
        Text(
            text = entry.label,
            style = MaterialTheme.typography.bodyLarge.copy(
                fontSize = if (entry.period) 14.sp else 16.sp, letterSpacing = (-0.3).sp,
                fontStyle = if (entry.period) FontStyle.Italic else FontStyle.Normal,
            ),
            fontWeight = if (entry.period) FontWeight.Medium else FontWeight.Bold,
            color = when {
                entry.selected -> colors.action
                entry.period -> colors.muted
                else -> colors.onBackground
            },
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        entry.count?.let {
            Text(
                text = appCount(it),
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp, fontWeight = FontWeight.Normal, fontFeatureSettings = "tnum"),
                color = colors.muted,
            )
        }
    }
}

object AppTimelineDefaults {
    val rowHeight: Dp = 48.dp
    val railWidth: Dp = 20.dp
    val line: Dp = 2.dp
    val dot: Dp = 10.dp
    val periodDot: Dp = 8.dp
    val selectedDot: Dp = 14.dp
    val ring: Dp = 2.dp
    val gap: Dp = 14.dp
}
