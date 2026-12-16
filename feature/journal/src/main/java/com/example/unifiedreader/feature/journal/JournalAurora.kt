package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors

@Composable
internal fun JournalWhenYouReadPanel(buckets: List<JournalTimeBucket>, pace: String?, modifier: Modifier = Modifier) {
    val peak = buckets.maxByOrNull { it.totalMillis }?.takeIf { it.totalMillis > 0 } ?: return
    val colors = LocalLoopColors.current
    var details by remember(buckets) { mutableStateOf(false) }
    var selectedHour by remember(buckets) { mutableStateOf<Int?>(null) }
    val chosen = buckets.firstOrNull { it.key == selectedHour } ?: peak
    val total = journalOverviewDuration(buckets.sumOf { it.totalMillis })
    AppPanel(modifier = modifier.fillMaxWidth(), color = colors.raised, contentColor = colors.onBackground) {
        Column(
            Modifier.fillMaxWidth().journalLight(colors, calendar = false)
                .padding(AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Text("Reading time", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            JournalReadingTotal(total, pace)
            JournalSectionHeader("By hour", null) {
                AppTextButton(onClick = { details = true }) { Text("Details") }
            }
            JournalHourlyPlot(buckets, peak.totalMillis, chosen.key)
            AppDivider(color = colors.hair)
            val prefix = if (chosen.key == peak.key) "Peak · " else ""
            val duration = if (selectedHour == null) journalOverviewDuration(chosen.totalMillis) else exactJournalTime(chosen.totalMillis)
            JournalValueRow(prefix + chosen.hourRange(), duration)
        }
    }
    if (details) {
        val values = buckets.map { bucket ->
            JournalValue(bucket.hourRange(), bucket.totalMillis) { selectedHour = bucket.key }
        }
        JournalValuesSheet("By hour", JournalBreakdown(values)) { details = false }
    }
}

private const val LargeFontScale = 1.25f

@Composable
private fun JournalReadingTotal(total: String, pace: String?) {
    val type = MaterialTheme.typography
    val enlarged = LocalDensity.current.fontScale > LargeFontScale
    val duration = buildAnnotatedString {
        if (enlarged) {
            append(total)
        } else {
            total.split(' ').forEachIndexed { index, part ->
                val size = when {
                    index == 0 -> 48.sp
                    part.firstOrNull()?.isDigit() == true -> 28.sp
                    else -> 16.sp
                }
                withStyle(SpanStyle(fontSize = size, letterSpacing = (-0.5).sp)) { append(part) }
            }
        }
    }
    val label = Modifier.semantics { contentDescription = total }
    if (enlarged || total.length > 12) {
        Column {
            Text(duration, label, style = type.headlineLarge, fontWeight = FontWeight.ExtraBold)
            if (!pace.isNullOrBlank()) Text(pace, style = type.bodyMedium)
        }
    } else {
        Row(
            Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Text(duration, label, style = type.headlineLarge, fontWeight = FontWeight.ExtraBold)
            if (!pace.isNullOrBlank()) Text(pace, Modifier.weight(1f), style = type.bodySmall, textAlign = TextAlign.End)
        }
    }
}

private const val ClockBase = 60

private fun JournalTimeBucket.hourRange(): String = "$label:00–${(key + 1).toString().padStart(2, '0')}:00"

internal fun journalOverviewDuration(millis: Long): String {
    val seconds = java.time.Duration.ofMillis(millis).seconds
    return when {
        millis <= 0L -> "0 sec"
        seconds == 0L -> "<1 sec"
        seconds < ClockBase -> "$seconds sec"
        else -> formatJournalMinutes(millis).removeSuffix(" 0 min")
    }
}

internal fun exactJournalTime(millis: Long): String {
    val duration = java.time.Duration.ofMillis(millis)
    return "%d:%02d:%02d".format(java.util.Locale.ROOT,
        duration.toHours(), duration.toMinutes() % ClockBase, duration.seconds % ClockBase,
    )
}

@Composable
internal fun JournalChartHeader(title: String, summary: String, rows: () -> JournalBreakdown) {
    var details by remember(title, summary) { mutableStateOf(false) }
    JournalSectionHeader(title, summary) {
        AppTextButton(onClick = { details = true }, modifier = Modifier.semantics { contentDescription = "$title details" }) {
            Text("Details")
        }
    }
    if (details) JournalValuesSheet(title, rows()) { details = false }
}

@Composable
private fun JournalValueRow(label: String, value: String) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = AppLayout.headingGap).semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(AppLayout.headingGap).background(LocalLoopColors.current.journalPeak, RoundedCornerShape(percent = 25)))
        Text(label, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
        Text(value, color = LocalLoopColors.current.journalPeak, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
    }
}

@Composable
internal fun JournalCalendarHeading(overview: JournalPeriodOverview, compact: Boolean) {
    val days = overview.activityDays.count { it.heatValue > 0 }
    val tint = LocalLoopColors.current.positive
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Row(Modifier.semantics(mergeDescendants = true) { heading() }, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            Text(days.toString(), Modifier.alignByBaseline(), color = tint,
                style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.ExtraBold)
            Text(if (days == 1) "day read" else "days read", Modifier.alignByBaseline(), color = tint,
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
        }
        Text(
            if (compact) "Tap a day for what you read" else "Minutes each day · tap a day for what you read",
            style = MaterialTheme.typography.bodyMedium,
        )
    }
}

private const val RayCount = 24
private val glowCenter = 0.78f to 0.37f
private const val GlowAlpha = 0.26f
private const val GlowRadiusFraction = 0.56f
private val beamStart = 0.77f to -0.02f
private val firstBend = Triple(0.38f, 0.23f, 0.29f)
private val secondBend = Triple(0.58f, 1.03f, -0.34f)
private val beamEnd = 0.68f to 0.06f

internal fun Modifier.journalLight(colors: LoopColors, calendar: Boolean): Modifier {
    if (colors.highContrast) return this
    val tint = if (calendar) colors.positive else colors.journalGlow
    return drawWithCache {
        val light = Brush.linearGradient(
            listOf(colors.background, tint.copy(alpha = if (calendar) 0.2f else 0.32f), colors.background.copy(alpha = 0.8f)),
        )
        val beam = Brush.horizontalGradient(
            listOf(colors.action.copy(alpha = 0.24f), colors.primary.copy(alpha = 0.08f), colors.positive.copy(alpha = 0.15f)),
        )
        val w = size.width
        val h = size.height
        val glow = Brush.radialGradient(
            colors = listOf(tint.copy(alpha = GlowAlpha), tint.copy(alpha = 0f)),
            center = Offset(w * glowCenter.first, h * glowCenter.second), radius = (w * GlowRadiusFraction).coerceAtLeast(1f),
        )
        val path = Path()
        if (!calendar) repeat(RayCount) { index ->
            val f = index.toFloat() / (RayCount - 1)
            path.moveTo(0f, h * (beamStart.first + beamStart.second * f))
            path.cubicTo(
                w * firstBend.first, h * (firstBend.second + firstBend.third * f),
                w * secondBend.first, h * (secondBend.second + secondBend.third * f),
                w, h * (beamEnd.first + beamEnd.second * f),
            )
        }
        val stroke = Stroke(width = 1.dp.toPx())
        onDrawBehind {
            drawRect(light)
            drawRect(glow)
            if (!calendar) drawPath(path, beam, style = stroke)
        }
    }
}
