package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

@Composable
internal fun JournalReadingLogChart(chart: JournalLogChart, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Column(
        modifier.fillMaxWidth().padding(top = AppLayout.gridGap)
            .clearAndSetSemantics { contentDescription = chart.description },
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Spacer(
            Modifier.fillMaxWidth().height(CurveHeight).drawWithCache {
                val radius = EndRadius.toPx()
                val paths = LogPaths(chart, size, radius)
                val stroke = Stroke(width = LineWidth.toPx(), cap = StrokeCap.Round)
                val dash = PathEffect.dashPathEffect(floatArrayOf(DashLength.toPx(), DashSpace.toPx()))
                val dashed = Stroke(width = stroke.width, cap = StrokeCap.Round, pathEffect = dash)
                onDrawBehind {
                    drawLine(colors.hair, Offset(0f, size.height), Offset(size.width, size.height))
                    drawPath(paths.line, colors.action, style = stroke)
                    drawPath(paths.pauses, colors.highlight, style = dashed)
                    drawCircle(colors.action, radius, paths.dot)
                }
            },
        )
        LogChartLabels(chart)
    }
}

/** Real elapsed time on the horizontal axis. A pause holds the preceding place until reading resumes. */
private class LogPaths(chart: JournalLogChart, size: Size, radius: Float) {
    val line = Path()
    val pauses = Path()
    val dot: Offset

    init {
        fun x(at: Long) = radius + chart.fraction(at) * (size.width - 2 * radius)
        fun position(point: JournalLogPoint) = Offset(
            x(point.at), size.height - radius - chart.level(point.share) * (size.height - 2 * radius),
        )
        var before = position(chart.points.first())
        line.moveTo(before.x, before.y)
        var gapIndex = 0
        for (index in 1 until chart.points.size) {
            val point = chart.points[index]
            while (gapIndex < chart.gaps.size && chart.gaps[gapIndex].end <= point.at) {
                val gap = chart.gaps[gapIndex++]
                line.lineTo(x(gap.start), before.y)
                pauses.moveTo(x(gap.start), before.y)
                before = Offset(x(gap.end), before.y)
                pauses.lineTo(before.x, before.y)
                line.moveTo(before.x, before.y)
            }
            val next = position(point)
            line.journalCurveTo(before, next)
            before = next
        }
        dot = before
    }
}

/** Keep the pause caption under the longest dash, clear of the dates even with enlarged text. */
@Composable
private fun LogChartLabels(chart: JournalLogChart) {
    val colors = LocalLoopColors.current
    val style = MaterialTheme.typography.labelSmall
    Layout(
        modifier = Modifier.fillMaxWidth(),
        content = {
            Text(chart.firstLabel, style = style, color = colors.muted)
            Text(chart.endLabel, style = style, color = colors.muted)
            if (chart.longest != null) Text("no reading", style = style, color = colors.highlight)
        },
    ) { children, constraints ->
        val width = constraints.maxWidth
        val gap = AppLayout.headingGap.roundToPx()
        val limit = constraints.copy(minWidth = 0, maxWidth = (width - gap).coerceAtLeast(0) / 2)
        val first = children.first().measure(limit)
        val last = children[1].measure(limit)
        val pause = children.getOrNull(2)?.measure(constraints.copy(minWidth = 0))
        val height = maxOf(first.height, last.height)
        val room = width - first.width - last.width - gap * 2
        val below = pause != null && pause.width > room
        val extra = pause?.height?.takeIf { below } ?: 0
        layout(width, height + extra) {
            first.place(0, 0)
            last.place(width - last.width, 0)
            if (pause != null && chart.longest != null) {
                val center = (chart.fraction(chart.longest.start) + chart.fraction(chart.longest.end)) / 2
                val left = if (below) 0 else first.width + gap
                val right = width - pause.width - if (below) 0 else last.width + gap
                val x = (width * center).roundToInt() - pause.width / 2
                pause.place(x.coerceIn(left, right), if (below) height else 0)
            }
        }
    }
}

private val EndRadius = 4.dp
private val LineWidth = 2.5.dp
private val DashLength = 2.dp
private val DashSpace = 5.dp
