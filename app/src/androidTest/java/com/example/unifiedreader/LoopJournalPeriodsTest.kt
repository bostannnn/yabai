package com.example.unifiedreader

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeDown
import androidx.compose.ui.test.swipeUp
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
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
import kotlin.math.abs
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/** Turning the journal through months and years with the pile scrolled: every period must lay its cards out anew. */
class LoopJournalPeriodsTest {
    @get:Rule val rule = createComposeRule()
    private val period = LoopJournalPeriod(rule)

    @Test
    fun turningPeriodsWhileScrolled() {
        journal()
        var shot = 0
        fun look(what: String) {
            rule.waitForIdle()
            rule.onRoot().captureLoop("periods-%02d-%s".format(shot++, what))
        }
        fun up(distance: Float) = rule.onNode(hasScrollToIndexAction()).performTouchInput {
            swipeUp(bottom - 40f, bottom - 40f - distance, 400)
        }
        fun down(distance: Float) = rule.onNode(hasScrollToIndexAction()).performTouchInput {
            swipeDown(top + 40f, top + 40f + distance, 400)
        }
        fun turn(name: String) {
            rule.onNodeWithContentDescription(name).performClick()
            period.turn(name)
        }
        look("start")
        up(700f)
        look("scrolled")
        repeat(5) {
            turn("Previous period")
            look("previous")
        }
        up(900f)
        look("scrolled-far")
        repeat(3) {
            turn("Next period")
            look("next")
        }
        rule.onNodeWithText("Year").performClick()
        period.switchTo("Year")
        look("year")
        up(900f)
        look("year-scrolled")
        turn("Previous period")
        look("year-previous")
        rule.onNodeWithText("Month").performClick()
        period.switchTo("Month")
        look("month-again")
        repeat(4) {
            turn("Previous period")
            look("previous-again")
        }
        down(600f)
        look("down")
        repeat(3) {
            turn("Next period")
            look("next-again")
        }
    }

    /** The owner's way: taps and swipes that land while the page still moves. */
    @Test
    fun turningPeriodsQuickly() {
        journal()
        rule.waitForIdle()
        var shot = 0
        fun look(what: String) {
            rule.mainClock.autoAdvance = true
            rule.waitForIdle()
            rule.onRoot().captureLoop("quick-%02d-%s".format(shot++, what))
            rule.mainClock.autoAdvance = false
        }
        fun tap(name: String, wait: Long = 90) {
            rule.onNodeWithContentDescription(name).performClick()
            rule.mainClock.advanceTimeBy(wait)
            period.turn(name)
        }
        fun word(name: String, wait: Long = 90) {
            rule.onNodeWithText(name).performClick()
            rule.mainClock.advanceTimeBy(wait)
            period.switchTo(name)
        }
        fun up(distance: Float, wait: Long = 60) {
            rule.onNode(hasScrollToIndexAction()).performTouchInput { swipeUp(bottom - 40f, bottom - 40f - distance, 120) }
            rule.mainClock.advanceTimeBy(wait)
        }
        fun down(distance: Float, wait: Long = 60) {
            rule.onNode(hasScrollToIndexAction()).performTouchInput { swipeDown(top + 40f, top + 40f + distance, 120) }
            rule.mainClock.advanceTimeBy(wait)
        }
        rule.mainClock.autoAdvance = false
        up(900f)
        repeat(4) { tap("Previous period") }
        look("four-back")
        up(700f)
        repeat(3) { tap("Previous period", 40) }
        repeat(2) { tap("Next period", 40) }
        look("three-back-two-forth")
        up(1200f)
        word("Year", 50)
        word("Month", 50)
        look("year-month")
        up(1200f)
        word("Year", 120)
        up(900f)
        tap("Previous period", 50)
        word("Month", 50)
        repeat(3) { tap("Previous period", 30) }
        look("year-previous-month-back")
        up(1500f)
        repeat(6) { tap("Previous period", 20) }
        down(400f)
        repeat(6) { tap("Next period", 20) }
        look("six-back-six-forth")
        up(1500f)
        repeat(3) {
            word("Year", 30)
            word("Month", 30)
        }
        tap("Previous period", 30)
        down(2000f, 30)
        tap("Previous period", 30)
        look("flips-then-down")
        repeat(8) {
            up(600f, 20)
            tap("Previous period", 20)
        }
        look("swipe-tap")
        // Back at the top the first card stands at the top of the page again, on a tablet and on a phone.
        rule.mainClock.autoAdvance = true
        repeat(6) {
            rule.onNode(hasScrollToIndexAction()).performTouchInput { swipeDown(top + 40f, bottom - 40f, 200) }
            rule.waitForIdle()
        }
        rule.onRoot().captureLoop("quick-top")
        val first = rule.onNodeWithText("Reading time").fetchSemanticsNode().boundsInRoot.top
        val page = rule.onNode(hasScrollToIndexAction()).fetchSemanticsNode().boundsInRoot.top
        assertTrue("The first card is not at the top of the page: $first, the page starts at $page", abs(first - page) < 200f)
    }

    private fun journal() {
        val items = summaries()
        val snapshot = JournalSnapshot(
            events = items.flatMap { it.events }, sessions = items.flatMap { it.sessions },
            entries = items.mapNotNull { it.entry }, itemSummaries = items,
        )
        val display = JournalDisplay(snapshot)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground) {
                    JournalScreen(
                        display, listOf(SourceType.LOCAL),
                        onDeleteItemJournal = { error("Unexpected removal") }, onSaveJournalEntry = { _, _, _ -> },
                    )
                }
            }
        }
        period.await()
    }

    /** Eighteen months back, each with another number of books; two stand empty, some have no ratings or no finishes. */
    private fun summaries(): List<JournalItemSummary> = (0 until 18).flatMap { back ->
        if (back == 4 || back == 9) return@flatMap emptyList()
        val monthStart = Calendar.getInstance().apply {
            add(Calendar.MONTH, -back)
            set(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, 12)
        }.timeInMillis
        List(1 + back * 3 % 5) { index -> summary(back, index, monthStart) }
    }

    private fun summary(back: Int, index: Int, monthStart: Long): JournalItemSummary {
        val name = "Book $back-$index"
        val comic = index % 2 == 1
        val kind = if (comic) ReadableItemKind.COMIC else ReadableItemKind.BOOK
        val media = if (comic) JournalMediaType.COMIC else JournalMediaType.BOOK
        val book = ReadableItem(
            name, SourceType.LOCAL, "library", title = name, format = FormatType.PDF, kind = kind,
            bookMetadata = BookMetadata(authors = listOf("Author $index"), genres = listOf("Fiction", "Genre $index")),
        )
        val ref = JournalItemRef(name, SourceType.LOCAL, "library", name, coverUrl = null, itemKind = kind, format = book.format)
        val day = 86_400_000L
        val sessions = List(1 + (back + index) % 4) { visit ->
            val end = monthStart + (index * 3 + visit) * day % (20 * day)
            JournalReadingSession(
                "read-$back-$index-$visit", name, book.sourceType, book.libraryId, name, null, kind, book.format,
                media, end - 1_500_000L * (visit + 1), end, 1_500_000L * (visit + 1), null, null, 1, 40, 80,
            )
        }
        val finished = back % 3 != 1
        val events = if (finished) {
            val at = sessions.last().endedAtEpochMillis
            listOf(
                JournalReadingEvent(
                    "finish-$back-$index", name, book.sourceType, book.libraryId, name, null, kind, book.format,
                    JournalReadingEventType.FINISHED, 0.0, 100.0, 1, 80, 80, at,
                ),
            )
        } else {
            emptyList()
        }
        val at = sessions.last().endedAtEpochMillis
        val entry = if (back % 2 == 0 && finished) {
            ItemJournalEntry(name, book.sourceType, book.libraryId, name, null, kind, book.format, 4 + index, "", at, at)
        } else {
            null
        }
        return JournalItemSummary(ref, events, sessions, book, entry)
    }
}
