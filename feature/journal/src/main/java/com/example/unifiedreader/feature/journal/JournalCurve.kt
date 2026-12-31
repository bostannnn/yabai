package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight

/**
 * Pages: the period's total, the busiest day (Month) or month (Year), and a line through them all up to
 * today. Pages count from where the reading started, so a jump doesn't make a day.
 */
@Composable
internal fun JournalPagesPanel(
    overview: JournalPeriodOverview,
    summary: JournalSummary,
    nowEpochMillis: Long,
    openDay: (JournalActivityDay) -> Unit,
    openMonth: (Int) -> Unit,
    modifier: Modifier = Modifier,
    stretch: Boolean = false,
) {
    val bars = remember(overview) { overview.pagesBars() }
    val busiest = bars.maxByOrNull(JournalPagesBar::pages)?.takeIf { it.pages > 0 } ?: return
    val month = overview.period == JournalPeriod.MONTH
    val title = if (month) "Pages per day" else "Pages per month"
    val line = "Most ${if (month) "on" else "in"} ${busiest.name} · ${busiest.pages.counted("page")}"
    var details by remember(overview) { mutableStateOf(false) }
    JournalPanel(light = LoopLight.pages, modifier = modifier) {
        JournalFigure(
            value = formatJournalCount(summary.pages),
            label = if (summary.pages == 1) "page" else "pages",
            line = listOfNotNull(line, summary.pagesLine()).joinToString("\n"),
        ) { JournalPanelLink("Details", "$title details") { details = true } }
        JournalCurve(
            values = bars.map { bar -> bar.pages.toLong() },
            last = overview.lastBar(nowEpochMillis),
            // The first of every week in Month, every month's initial in Year.
            labels = bars.mapIndexed { index, bar ->
                if (month) bar.label.takeIf { index % DaysInWeek == 0 } else bar.label.take(1)
            },
            description = "$title. $line",
            stretch = stretch,
        )
    }
    if (details) JournalValuesSheet(title, overview.pagesBreakdown(bars, openDay, openMonth)) { details = false }
}

/** Reading time by month (Year), as the pages are drawn. */
@Composable
internal fun JournalTimeByMonthPanel(
    overview: JournalPeriodOverview,
    nowEpochMillis: Long,
    openMonth: (Int) -> Unit,
    modifier: Modifier = Modifier,
    stretch: Boolean = false,
) {
    val buckets = overview.averageReadingTimeBuckets
    val busiest = journalBusiestMonth(buckets) ?: return
    val most = buckets.first { it.key == busiest }.totalMillis
    val line = "Most in ${longMonthName(busiest)} · ${journalTotalDuration(most)}"
    var details by remember(overview) { mutableStateOf(false) }
    JournalPanel(light = LoopLight.timeByMonth, modifier = modifier) {
        JournalPanelTitle("Time by month", line = line) {
            JournalPanelLink("Details", "Reading time by month details") { details = true }
        }
        JournalCurve(
            values = buckets.map(JournalTimeBucket::totalMillis),
            last = overview.lastBar(nowEpochMillis),
            labels = buckets.map { it.label.take(1) },
            description = "Reading time by month. ${line.spokenJournalTime()}",
            stretch = stretch,
        )
    }
    if (details) {
        JournalValuesSheet("Reading time by month", timeBreakdown(buckets, overview.yearLabel(), openMonth)) { details = false }
    }
}

/**
 * A soft line over its own light, a point for every value with something in it and a larger one at the top.
 * It ends at [last]: the days still to come have no line yet. As tall as its panel lets it when [stretch].
 */
@Composable
private fun ColumnScope.JournalCurve(
    values: List<Long>,
    last: Int,
    labels: List<String?>,
    description: String,
    stretch: Boolean,
) {
    val color = LocalLoopColors.current.action
    val quiet = LocalLoopColors.current.muted
    Column(
        Modifier.fillMaxWidth().padding(top = AppLayout.gridGap)
            .then(if (stretch) Modifier.weight(1f) else Modifier)
            .clearAndSetSemantics { contentDescription = description },
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Spacer(
            Modifier.fillMaxWidth()
                .then(if (stretch) Modifier.weight(1f).heightIn(min = CurveHeight) else Modifier.height(CurveHeight))
                .drawWithCache {
                    val peakRadius = 5.dp.toPx()
                    val points = journalCurvePoints(values, last, size.width, top = peakRadius, bottom = size.height - 2.dp.toPx())
                    val line = smoothPath(points)
                    val area = Path().apply {
                        addPath(line)
                        points.lastOrNull()?.let { lineTo(it.x, size.height) }
                        points.firstOrNull()?.let { lineTo(it.x, size.height) }
                        close()
                    }
                    val shade = Brush.verticalGradient(listOf(color.copy(alpha = 0.5f), color.copy(alpha = 0f)))
                    val stroke = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round)
                    val most = values.maxOrNull() ?: 0L
                    onDrawBehind {
                        if (points.size > 1) {
                            drawPath(area, shade)
                            drawPath(line, color, style = stroke)
                        }
                        points.forEachIndexed { index, point ->
                            val value = values[index]
                            if (value > 0L) drawCircle(color, if (value == most) peakRadius else 2.5.dp.toPx(), point)
                        }
                    }
                },
        )
        Row(Modifier.fillMaxWidth()) {
            labels.forEachIndexed { index, label ->
                Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    Text(
                        text = label.orEmpty(),
                        // A label may be wider than its slot; it spills over the empty neighbours.
                        modifier = Modifier.wrapContentWidth(unbounded = true),
                        style = MaterialTheme.typography.labelSmall,
                        color = if (index > last) quiet.copy(alpha = minOf(quiet.alpha, FutureAlpha)) else quiet,
                        softWrap = false,
                        maxLines = 1,
                    )
                }
            }
        }
    }
}

/** The curve's points up to [last], each in the middle of its label's slot. */
internal fun journalCurvePoints(values: List<Long>, last: Int, width: Float, top: Float, bottom: Float): List<Offset> {
    val most = (values.maxOrNull() ?: 0L).coerceAtLeast(1L)
    val slot = width / values.size.coerceAtLeast(1)
    return values.take(last + 1).mapIndexed { index, value ->
        Offset(x = slot * (index + 0.5f), y = bottom - (bottom - top) * (value.toFloat() / most))
    }
}

/** Level at every point, so the line never dips under a value or rises over one. */
private fun smoothPath(points: List<Offset>): Path = Path().apply {
    points.forEachIndexed { index, point ->
        if (index == 0) {
            moveTo(point.x, point.y)
        } else {
            journalCurveTo(points[index - 1], point)
        }
    }
}

/** Both Journal lines must stay within the two known positions, even at a reversal. */
internal fun Path.journalCurveTo(before: Offset, point: Offset) {
    val middle = (before.x + point.x) / 2f
    cubicTo(middle, before.y, middle, point.y, point.x, point.y)
}

internal val CurveHeight = 84.dp
private const val DaysInWeek = 7
private const val FutureAlpha = 0.7f
