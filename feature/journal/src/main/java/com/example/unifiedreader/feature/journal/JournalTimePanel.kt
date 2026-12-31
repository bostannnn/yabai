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
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight

/**
 * Reading time: the period's total and its [pace], and when in the day it was read. The chart stands beside
 * the total where the panel is [wide] and under it elsewhere. A tap or a drag across the chart reads out an hour.
 */
@Composable
internal fun JournalWhenYouReadPanel(
    buckets: List<JournalTimeBucket>,
    pace: String?,
    readingDays: Int,
    wide: Boolean,
    modifier: Modifier = Modifier,
) {
    val peak = remember(buckets) { buckets.maxByOrNull { it.totalMillis }?.takeIf { it.totalMillis > 0 } } ?: return
    val conclusion = remember(buckets, readingDays) { readingTimeConclusion(buckets, readingDays) }
    var details by remember(buckets) { mutableStateOf(false) }
    var selectedHour by remember(buckets) { mutableStateOf<Int?>(null) }
    val total = remember(buckets) { journalTotalDuration(buckets.sumOf { it.totalMillis }) }
    val chart = @Composable { chartModifier: Modifier ->
        HoursOfReading(buckets, peak, selectedHour, { selectedHour = it }, { details = true }, chartModifier)
    }
    JournalPanel(light = LoopLight.time, modifier = modifier, beam = true) {
        if (wide) {
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(TotalWeight), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                    PanelLabel("Reading time")
                    ReadingTotal(total, digits = if (total.isShortTotal()) 92.sp else 60.sp)
                    pace?.let {
                        Text(
                            it, Modifier.journalTimeDescription(it),
                            style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted,
                        )
                    }
                }
                chart(Modifier.weight(ChartWeight))
            }
        } else {
            PanelLabel("Reading time")
            TotalAndPace(total, pace)
            chart(Modifier.padding(top = AppLayout.headingGap))
        }
        JournalConclusion(conclusion)
    }
    if (details) {
        val values = buckets.map { bucket -> JournalValue(bucket.hourRange(), bucket.totalMillis) }
        JournalValuesSheet("By hour", JournalBreakdown(values)) { details = false }
    }
}

@Composable
private fun HoursOfReading(
    buckets: List<JournalTimeBucket>,
    peak: JournalTimeBucket,
    selectedHour: Int?,
    onHour: (Int) -> Unit,
    onDetails: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    val chosen = buckets.firstOrNull { it.key == selectedHour } ?: peak
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { PanelLabel("By hour") }
            JournalPanelLink("Details", "By hour details", onDetails)
        }
        JournalHourlyPlot(buckets, peak.totalMillis, chosen.key, onHour)
        AppDivider(color = colors.hair)
        val prefix = if (chosen.key == peak.key) "Peak · " else ""
        Row(
            Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(AppLayout.headingGap).background(colors.highlight, RoundedCornerShape(percent = 25)))
            Text(prefix + chosen.hourRange(), Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
            val time = journalTotalDuration(chosen.totalMillis)
            Text(
                time, Modifier.journalTimeDescription(time), color = colors.highlight,
                style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
            )
        }
    }
}

@Composable
private fun PanelLabel(text: String) {
    Text(text, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
}

@Composable
private fun TotalAndPace(total: String, pace: String?) {
    val style = MaterialTheme.typography.bodySmall
    val quiet = LocalLoopColors.current.muted
    if (enlargedText() || total.length > LongTotal) {
        ReadingTotal(total, digits = 44.sp)
        pace?.let { Text(it, Modifier.journalTimeDescription(it), style = style, color = quiet) }
    } else {
        Row(
            Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            ReadingTotal(total, digits = if (total.isShortTotal()) 64.sp else 46.sp)
            pace?.let {
                Text(it, Modifier.weight(1f).journalTimeDescription(it), style = style, color = quiet, textAlign = TextAlign.End)
            }
        }
    }
}

/** "18 h 46 min" with its units small, and read out in full. */
@Composable
private fun ReadingTotal(total: String, digits: TextUnit) {
    val label = Modifier.semantics { contentDescription = total.spokenJournalTime() }
    if (enlargedText()) {
        Text(total, label, style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.ExtraBold)
        return
    }
    val text = buildAnnotatedString {
        total.split(' ').forEachIndexed { index, part ->
            val number = part.firstOrNull()?.isDigit() == true
            val size = total.totalPartSize(index, number)
            if (index > 0 && (number || total == ShortTimeLabel)) append(' ')
            withStyle(SpanStyle(fontSize = digits * size, fontWeight = if (number) FontWeight.ExtraBold else FontWeight.Bold)) {
                append(if (index > 1 && part == "min") "m" else part)
            }
        }
    }
    Text(text, label, style = journalFigureStyle(digits), maxLines = 1, softWrap = false)
}

// Numbers after the hours step down, and every unit is smaller than its number.
private fun String.totalPartSize(index: Int, number: Boolean): Float = when {
    index == 0 -> 1f
    index == 1 && isShortTotal() && number -> 1f
    number -> SecondNumber
    index == 1 -> FirstUnit
    else -> SecondUnit
}

private fun String.isShortTotal() = count { it == ' ' } <= 1

@Composable
private fun enlargedText(): Boolean = LocalDensity.current.fontScale > LargeFontScale

private fun JournalTimeBucket.hourRange(): String = "$label:00–${(key + 1).toString().padStart(2, '0')}:00"

internal const val LargeFontScale = 1.25f
private const val LongTotal = 12
private const val TotalWeight = 0.35f
private const val ChartWeight = 0.65f
private const val SecondNumber = 0.62f
private const val FirstUnit = 0.52f
private const val SecondUnit = 0.36f
