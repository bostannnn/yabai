package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import java.util.Calendar
import java.util.Locale
import kotlin.math.min
import kotlin.math.roundToInt

/** Finishes stay visible even when the day contributes nothing to reading time or a streak. */
internal fun JournalActivityDay?.calendarActivity(): JournalActivityDay? =
    this?.takeIf { it.finishedCount > 0 || it.heatValue > 0 }

/**
 * The days read in Month: every day a square lit by its share of the month's longest day, with its minutes
 * on a tablet and a line as long as that share, so the amount never rests on colour alone. A day something
 * was finished is peach with a star, today is ringed, and the days to come are faint.
 */
@Composable
internal fun JournalMonthReadingDaysPanel(
    overview: JournalPeriodOverview,
    summary: JournalSummary,
    nowEpochMillis: Long,
    onDaySelected: (JournalActivityDay) -> Unit,
    modifier: Modifier = Modifier,
) {
    val daysByKey = remember(overview) { overview.activityDays.associateBy(JournalActivityDay::localDayKey) }
    val most = overview.activityDays.maxOfOrNull { day -> day.heatValue } ?: 0
    val today = localDateKey(nowEpochMillis)
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    JournalPanel(light = LoopLight.days, modifier = modifier) {
        DaysHeading(overview, summary)
        Column(Modifier.padding(top = AppLayout.gridGap), verticalArrangement = Arrangement.spacedBy(MonthCellGap)) {
            JournalEqualRow(count = DaysInWeek, gap = MonthCellGap) {
                listOf("M", "T", "W", "T", "F", "S", "S").forEach { label ->
                    Text(
                        text = label, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold,
                        color = LocalLoopColors.current.muted, textAlign = TextAlign.Center,
                    )
                }
            }
            val cells = remember(overview.periodStartEpochMillis) { monthCells(overview.periodStartEpochMillis) }
            // Phones' days are about 44 wide: square, without their minutes.
            val cellSize = Modifier.cellSize(if (compact) 1f else MonthCellAspect, MonthCellMaxHeight)
            cells.chunked(DaysInWeek).forEach { week ->
                JournalEqualRow(count = DaysInWeek, gap = MonthCellGap) {
                    week.forEach { day ->
                        if (day == null) {
                            Spacer(cellSize)
                        } else {
                            val activity = daysByKey[day.localDayKey].calendarActivity()
                            DayCell(
                                day = day, activity = activity, share = (activity?.heatValue ?: 0).toFloat() / most.coerceAtLeast(1),
                                today = day.localDayKey == today, future = day.localDayKey > today, showMinutes = !compact,
                                onClick = activity?.let { { onDaySelected(it) } }, modifier = cellSize,
                            )
                        }
                    }
                }
            }
        }
        JournalStreakLine(summary.streak)
    }
}

/**
 * The days read in Year: the twelve months, [columns] across, every day a dot lit by its share of the
 * longest day. A month opens on a tap: its days are too small to touch one by one.
 */
@Composable
internal fun JournalYearReadingDaysPanel(
    overview: JournalPeriodOverview,
    summary: JournalSummary,
    onMonthSelected: (Int) -> Unit,
    modifier: Modifier = Modifier,
    columns: Int = journalYearMonthColumns(compact = currentAppWindowWidth() == AppWindowWidth.Compact),
) {
    val byMonth = remember(overview) { overview.activityDays.groupBy(JournalActivityDay::month) }
    val most = overview.activityDays.maxOfOrNull { day -> day.heatValue } ?: 0
    JournalPanel(light = LoopLight.days, modifier = modifier) {
        DaysHeading(overview, summary)
        Column(Modifier.padding(top = AppLayout.gridGap), verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
            (Calendar.JANUARY..Calendar.DECEMBER).chunked(columns).forEach { months ->
                JournalEqualRow(count = columns, gap = AppLayout.gridGap) {
                    months.forEach { month ->
                        MonthOfDots(
                            monthStartEpochMillis = monthStartInYear(overview.periodStartEpochMillis, month), month = month,
                            days = byMonth[month].orEmpty(), most = most, onClick = { onMonthSelected(month) },
                        )
                    }
                }
            }
        }
        JournalStreakLine(summary.streak)
    }
}

/** "12 days read", the run they make, and what the star means when a day has one. */
@Composable
private fun DaysHeading(overview: JournalPeriodOverview, summary: JournalSummary) {
    val finished = overview.activityDays.any { it.finishedCount > 0 }
    JournalFigure(
        value = summary.readingDays.toString(),
        label = if (summary.readingDays == 1) "day read" else "days read",
        line = summary.daysLine(overview.period),
        trailing = if (finished) {
            {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap / 2),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(AppIcons.Star, contentDescription = null, modifier = Modifier.size(14.dp), tint = finishedDayColors().first)
                    Text("Finished", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
                }
            }
        } else {
            null
        },
    )
}

/** A month's name, how many days were read in it, and its days as dots, Monday first. */
@Composable
private fun MonthOfDots(monthStartEpochMillis: Long, month: Int, days: List<JournalActivityDay>, most: Int, onClick: () -> Unit) {
    val read = days.count { it.heatValue > 0 }
    val byDay = remember(days) { days.associateBy(JournalActivityDay::localDayKey) }
    val cells = remember(monthStartEpochMillis) { monthCells(monthStartEpochMillis) }
    val empty = CalendarDot(LocalLoopColors.current.onBackground.copy(alpha = EmptyDotAlpha))
    val finished = CalendarDot(finishedDayColors().first, finished = true)
    val star = rememberVectorPainter(AppIcons.Star)
    val tint = ColorFilter.tint(finished.color)
    val dots = cells.map { cell ->
        val day = cell?.let { byDay[it.localDayKey].calendarActivity() }
        when {
            cell == null -> null
            day == null -> empty
            day.finishedCount > 0 -> finished
            else -> CalendarDot(dotColor(day.heatValue.toFloat() / most.coerceAtLeast(1)))
        }
    }
    Column(
        modifier = Modifier
            .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius))
            .then(
                if (read > 0) {
                    Modifier.clickable(role = Role.Button, onClickLabel = "Open the month", onClick = onClick)
                } else {
                    Modifier
                },
            )
            .semantics(mergeDescendants = true) { contentDescription = "${longMonthName(month)}, ${read.counted("day")} read" },
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap / 2),
    ) {
        Row(Modifier.clearAndSetSemantics {}) {
            Text(shortMonthName(month), Modifier.weight(1f), style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
            if (read > 0) Text("${read}d", style = MaterialTheme.typography.labelMedium, color = LocalLoopColors.current.muted)
        }
        // Six weeks high for every month, so the months of a row line up.
        Spacer(
            Modifier.fillMaxWidth().aspectRatio(DaysInWeek.toFloat() / WeeksInMonth).drawBehind {
                val pitch = size.width / DaysInWeek
                dots.forEachIndexed { index, dot ->
                    if (dot == null) return@forEachIndexed
                    val x = pitch * (index % DaysInWeek)
                    val y = pitch * (index / DaysInWeek)
                    if (dot.finished) {
                        translate(x, y) { with(star) { draw(Size(pitch, pitch), colorFilter = tint) } }
                    } else {
                        drawCircle(dot.color, radius = pitch * DotShare, center = Offset(x + pitch / 2, y + pitch / 2))
                    }
                }
            },
        )
    }
}

/** Months across in Year: four on a tablet, three on phones. */
internal fun journalYearMonthColumns(compact: Boolean): Int = if (compact) 3 else 4

internal fun formatJournalCellMinutes(millis: Long): String = formatJournalMinutes(millis, compact = true)

/**
 * A day's square: the width its row gives it, [aspect] (width over height) tall but never taller
 * than [maxHeight], so a calendar across a wide panel stays a calendar's height.
 */
private fun Modifier.cellSize(aspect: Float, maxHeight: Dp): Modifier = layout { measurable, constraints ->
    val width = constraints.maxWidth
    val height = min((width / aspect).roundToInt(), maxHeight.roundToPx())
    val placeable = measurable.measure(Constraints.fixed(width, height))
    layout(width, height) { placeable.place(0, 0) }
}

@Composable
private fun DayCell(
    day: CalendarCell,
    activity: JournalActivityDay?,
    share: Float,
    today: Boolean,
    future: Boolean,
    showMinutes: Boolean,
    onClick: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    val finished = activity != null && activity.finishedCount > 0
    val (square, ink) = if (activity == null) emptyDayColors(future) else readDayColors(finished, share)
    val shape = RoundedCornerShape(UnifiedReaderThemeTokens.presentation.controlCornerRadius)
    val edge = when {
        today -> Modifier.border(2.dp, colors.onBackground, shape)
        activity != null && !finished -> Modifier.border(1.dp, colors.action.copy(alpha = DayEdgeAlpha), shape)
        else -> Modifier
    }
    val read = activity?.let { read ->
        Modifier.timeLine(share, ink).semantics { contentDescription = read.cellDescription() }
    } ?: Modifier
    Box(
        modifier = modifier
            .clip(shape)
            .background(square)
            .then(edge)
            .then(if (onClick != null) Modifier.clickable(role = Role.Button, onClick = onClick) else Modifier)
            .then(read),
    ) {
        if (finished) {
            Icon(
                AppIcons.Star, contentDescription = null, tint = ink,
                modifier = Modifier.align(Alignment.TopEnd).padding(AppLayout.headingGap / 2).size(if (showMinutes) 14.dp else 10.dp),
            )
        }
        if (showMinutes) {
            DayAndMinutes(day.dayOfMonth, activity?.readingMillis ?: 0L, ink)
        } else {
            CellText(day.dayOfMonth.toString(), ink, size = 14f, Modifier.align(Alignment.Center))
        }
    }
}

@Composable
private fun DayAndMinutes(dayOfMonth: Int, readingMillis: Long, color: Color) {
    Column(
        Modifier.fillMaxSize().padding(start = AppLayout.headingGap, top = AppLayout.headingGap / 2, bottom = MinutesBottom),
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        CellText(dayOfMonth.toString(), color, size = 13f)
        if (readingMillis > 0L) CellText(formatJournalCellMinutes(readingMillis), color, size = 12f)
    }
}

/** The line at a day's foot, as long as its [share] of the longest day. */
private fun Modifier.timeLine(share: Float, color: Color): Modifier = drawBehind {
    if (share <= 0f) return@drawBehind
    val inset = size.width * LineInset
    val bottom = size.height - 6.dp.toPx()
    val length = (size.width - inset * 2) * share.coerceIn(MinLine, 1f)
    drawLine(color, Offset(inset, bottom), Offset(inset + length, bottom), 3.dp.toPx(), StrokeCap.Round)
}

@Composable
private fun CellText(text: String, color: Color, size: Float, modifier: Modifier = Modifier) {
    Text(
        text = text,
        modifier = modifier,
        style = MaterialTheme.typography.labelMedium.copy(fontSize = size.sp, lineHeight = (size + 2.5f).sp, fontFeatureSettings = "tnum"),
        fontWeight = FontWeight.Bold,
        color = color,
        maxLines = 1,
        softWrap = false,
    )
}

@Composable
private fun emptyDayColors(future: Boolean): Pair<Color, Color> {
    val colors = LocalLoopColors.current
    return colors.onBackground.copy(alpha = EmptyDayAlpha) to if (future) colors.muted.copy(alpha = FutureAlpha) else colors.muted
}

@Composable
private fun readDayColors(finished: Boolean, share: Float) = if (finished) finishedDayColors() else dayColors(share)

/** A day's square and its text for its [share] of the longest day. */
@Composable
private fun dayColors(share: Float): Pair<Color, Color> {
    val colors = LocalLoopColors.current
    if (!colors.highContrast) return LoopLight.day(share)
    return if (share > 0.5f) colors.positive to colors.background else colors.positive.copy(alpha = PlainDayAlpha) to colors.onBackground
}

@Composable
private fun dotColor(share: Float): Color {
    val colors = LocalLoopColors.current
    return if (colors.highContrast) colors.positive.copy(alpha = maxOf(PlainDotAlpha, share)) else LoopLight.dot(share)
}

@Composable
private fun finishedDayColors(): Pair<Color, Color> {
    val colors = LocalLoopColors.current
    return if (colors.highContrast) colors.highlight to colors.background else LoopLight.finishedDay to LoopLight.onFinishedDay
}

private fun JournalActivityDay.cellDescription(): String = listOfNotNull(
    longLabel(),
    readingMillis.takeIf { it > 0L }?.let(::formatJournalMinutes),
    finishedCount.takeIf { it > 0 }?.let { "$it finished" },
).joinToString(", ")

private class CalendarDot(val color: Color, val finished: Boolean = false)

private data class CalendarCell(val localDayKey: Int, val dayOfMonth: Int)

private fun monthCells(
    monthStartEpochMillis: Long,
): List<CalendarCell?> {
    val calendar = Calendar.getInstance(Locale.US).apply {
        timeInMillis = monthStartEpochMillis
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
        set(Calendar.DAY_OF_MONTH, 1)
    }
    val leadingBlanks = (calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7
    val daysInMonth = calendar.getActualMaximum(Calendar.DAY_OF_MONTH)
    val cells = MutableList<CalendarCell?>(leadingBlanks) { null }
    repeat(daysInMonth) { index ->
        calendar.set(Calendar.DAY_OF_MONTH, index + 1)
        cells += CalendarCell(
            localDayKey = localDateKey(calendar.timeInMillis),
            dayOfMonth = index + 1,
        )
    }
    while (cells.size % 7 != 0) {
        cells += null
    }
    return cells
}

internal fun monthStartInYear(
    yearStartEpochMillis: Long,
    month: Int,
): Long = Calendar.getInstance(Locale.US).apply {
    timeInMillis = yearStartEpochMillis
    set(Calendar.MONTH, month)
    set(Calendar.DAY_OF_MONTH, 1)
}.timeInMillis

// A day in Month: a little wider than tall, and no taller than 64, however wide the panel.
private const val MonthCellAspect = 1.2f
private val MonthCellMaxHeight = 64.dp
private val MonthCellGap = 5.dp
private val MinutesBottom = 12.dp
private const val DaysInWeek = 7
private const val WeeksInMonth = 6
private const val DotShare = 0.4f
private const val EmptyDotAlpha = 0.07f
private const val EmptyDayAlpha = 0.045f
private const val PlainDayAlpha = 0.25f
private const val PlainDotAlpha = 0.5f
private const val DayEdgeAlpha = 0.4f
private const val FutureAlpha = 0.75f
private const val LineInset = 0.13f
private const val MinLine = 0.06f
