package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.journal.JournalScreen
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.journal.JournalMediaType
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
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    JournalScreen(snapshot, listOf(SourceType.LOCAL), onDeleteItemJournal = {}, onSaveJournalEntry = { _, _, _ -> })
                }
            }
        }
        rule.onNodeWithText("By hour").assertIsDisplayed()
        rule.onNodeWithText("Year").performClick()
        rule.waitForIdle()
        rule.onRoot().captureLoop("journal")
        rule.onAllNodesWithText("Details")[0].performClick()
        rule.onNodeWithText("01:00–02:00").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("hours")
    }
}
