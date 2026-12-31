package com.example.unifiedreader.feature.journal

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppPlaceTab
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal class JournalPeriodDisplay(val display: JournalDisplay, val page: JournalPage)

/** Only reuse a page during refreshes of the same visible selection. A new selection starts with placeholders. */
@Composable
internal fun rememberJournalPeriodDisplay(
    display: JournalDisplay,
    sourceOrder: List<SourceType>,
    selection: JournalSelection,
    covers: JournalCovers,
    lists: List<JournalFinishedList>?,
    listCover: JournalListCover?,
    actions: JournalPageActions,
): JournalPeriodDisplay? {
    val period = selection.period
    val start = selection.start
    return key(display.choice, period, start) {
        val result by produceState<JournalPeriodDisplay?>(null, display, sourceOrder, covers, lists, listCover, actions) {
            value = withContext(Dispatchers.Default) {
                val begin = JournalPerfLog.start()
                val reading = display.history.reading
                val overview = reading.overview(display.snapshot, period, start, sourceOrder)
                val bounds = overview.periodStartEpochMillis until overview.periodEndEpochMillis
                val finished = lists?.forJournalSource(display.choice, display.listRecords, reading)
                    ?.filter { it.finishedAtEpochMillis in bounds }
                val page = JournalPage(overview, display.history, covers, finished, listCover, actions)
                JournalPeriodDisplay(display, page).also {
                    JournalPerfLog.line {
                        "period kind=${period.ordinal} lists=${finished?.size ?: 0} ms=${JournalPerfLog.elapsed(begin)}"
                    }
                }
            }
        }
        result
    }
}

internal fun JournalDisplay.tabs(
    order: List<SourceType>,
    onSource: (JournalSourceChoice) -> Unit,
): List<AppPlaceTab> {
    if (!sources.showTabs) return emptyList()
    val choices = listOf(JournalSourceChoice.All) + sources.inTabOrder(order).map(::JournalSourceChoice)
    return choices.map { tab -> AppPlaceTab(tab.label, tab == choice) { onSource(tab) } }
}
