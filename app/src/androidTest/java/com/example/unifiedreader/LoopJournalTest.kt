package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.journal.JournalDisplay
import com.example.unifiedreader.feature.journal.JournalScreen
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.util.Calendar
import org.junit.Rule
import org.junit.Test

class LoopJournalTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun firstVisit() {
        val display = JournalDisplay(JournalSnapshot())
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    JournalScreen(
                        display, listOf(SourceType.LOCAL),
                        onDeleteItemJournal = {}, onSaveJournalEntry = { _, _, _ -> },
                    )
                }
            }
        }
        rule.waitUntil(5_000) { rule.onAllNodesWithText("Your first page awaits").fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Your first page awaits").assertIsDisplayed()
        rule.onRoot().captureLoop("journal-empty")
    }

    @Test
    fun finishedDayOpensTitleWithPrivateReview() {
        val end = Calendar.getInstance().apply {
            set(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, 13)
            set(Calendar.MINUTE, 30)
        }.timeInMillis
        val duration = 3_900_000L
        val item = JournalItemRef(
            "book", SourceType.LOCAL, "sample", "Ochre", coverUrl = null,
            itemKind = ReadableItemKind.BOOK, format = FormatType.PDF,
        )
        val event = JournalReadingEvent(
            "finish", item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind, item.format,
            JournalReadingEventType.FINISHED, 0.0, 100.0, 1, 82, 82, end,
        )
        val session = JournalReadingSession(
            "session", item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind, item.format,
            JournalMediaType.BOOK, end - duration, end, duration, null, null, null, null, null,
        )
        val entry = ItemJournalEntry(
            item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind, item.format,
            9, "A private note", end, end,
        )
        val summary = JournalItemSummary(item, listOf(event), listOf(session), entry = entry)
        val snapshot = JournalSnapshot(
            events = summary.events, sessions = summary.sessions, entries = listOf(entry), itemSummaries = listOf(summary),
        )
        val display = JournalDisplay(snapshot)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    JournalScreen(display, listOf(SourceType.LOCAL), onDeleteItemJournal = {}, onSaveJournalEntry = { _, _, _ -> })
                }
            }
        }
        rule.waitUntil(5_000) { rule.onAllNodesWithText("By hour").fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("By hour").assertIsDisplayed()
        rule.onRoot().captureLoop("journal-month")
        val finished = hasContentDescription("1 finished", substring = true)
        rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasText("By hour"))).performScrollToNode(finished)
        rule.onNode(finished).performClick()
        rule.waitForIdle()
        rule.onNode(isDialog()).captureLoop("journal-day")
        rule.onNode(hasText("Ochre") and hasAnyAncestor(isDialog())).performClick()
        rule.onNodeWithText("A private note").assertExists()
        rule.onNode(isDialog()).captureLoop("journal-review")
    }

    @Test
    fun oneDayAndYearlyHours() {
        val sessions = listOf(1, 2, 8, 10, 14, 17, 18, 19, 20, 21).map { hour ->
            val start = Calendar.getInstance().apply {
                set(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val duration = (hour % 7 + 1) * 240_000L
            JournalReadingSession(
                "test-$hour", "book", SourceType.LOCAL, "sample", "Ochre", null, ReadableItemKind.BOOK,
                FormatType.PDF, JournalMediaType.BOOK, start, start + duration, duration, null, null, null, null, null,
            )
        }
        val snapshot = JournalSnapshot(sessions = sessions)
        val display = JournalDisplay(snapshot)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    JournalScreen(display, listOf(SourceType.LOCAL), onDeleteItemJournal = {}, onSaveJournalEntry = { _, _, _ -> })
                }
            }
        }
        rule.waitUntil(5_000) { rule.onAllNodesWithText("By hour").fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("By hour").assertIsDisplayed()
        rule.onNodeWithText("Year").performClick()
        rule.waitForJournalPeriod(Calendar.getInstance().get(Calendar.YEAR).toString())
        rule.onRoot().captureLoop("journal")
        rule.onNodeWithContentDescription("By hour details").performClick()
        rule.onNode(hasText("01:00–02:00") and hasAnyAncestor(isDialog())).assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("hours")
        rule.onNodeWithContentDescription("Close").performClick()
        rule.waitForIdle()
        // Tapping an hour's bar names that hour under the chart.
        rule.onNodeWithContentDescription("Mostly", substring = true).performTouchInput { click(Offset(width * 1.5f / 24, height - 1f)) }
        rule.onNode(hasText("01:00–02:00") and hasText("8 min")).assertIsDisplayed()
        rule.onRoot().captureLoop("journal-hour-selected")
    }
}
