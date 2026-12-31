package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppHeatGrid
import com.example.unifiedreader.ui.components.AppHeatGridRow
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight

@Composable
internal fun JournalRhythmPanel(rhythm: JournalRhythm, modifier: Modifier = Modifier) {
    val rows = remember(rhythm) { rhythm.heatRows() }
    JournalPanel(light = LoopLight.pages, modifier = modifier) {
        JournalPanelTitle("Your rhythm")
        RhythmHeadline(rhythm.headline, Modifier.padding(top = AppLayout.headingGap))
        AppHeatGrid(rows, HourMarks, Modifier.padding(top = AppLayout.gridGap))
        JournalConclusion(rhythm.conclusion)
    }
}

@Composable
internal fun RhythmHeadline(headline: String, modifier: Modifier = Modifier) {
    val measurer = rememberTextMeasurer()
    val figure = journalFigureStyle(34.sp)
    BoxWithConstraints(modifier) {
        val width = constraints.maxWidth
        val size = remember(headline, width, measurer, figure) {
            // Measure the words on separate lines so either one can use the full panel width.
            val words = headline.replace(' ', '\n')
            (figure.fontSize.value.toInt() downTo 2 step 2).firstOrNull { candidate ->
                measurer.measure(words, style = figure.copy(fontSize = candidate.sp), softWrap = false).size.width <= width
            } ?: 1
        }
        Text(headline, style = journalFigureStyle(size.sp), color = LocalLoopColors.current.action, maxLines = 2)
    }
}

internal fun JournalRhythm.heatRows(): List<AppHeatGridRow> = rows.mapIndexed { index, hours ->
    val weekday = Weekdays[index].journalName()
    val times = hours.mapIndexedNotNull { hour, millis ->
        if (millis > 0) "${hourLabel(hour)}, ${journalTotalDuration(millis).spokenJournalTime()}" else null
    }
    AppHeatGridRow(
        label = weekday.take(1),
        weights = hours.map { it.toFloat() / peakMillis },
        description = "$weekday, " + times.joinToString(". ").ifEmpty { "no reading time" },
    )
}

private val HourMarks = listOf("00", "06", "12", "18", "24")
