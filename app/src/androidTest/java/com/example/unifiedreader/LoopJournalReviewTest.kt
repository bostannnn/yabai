package com.example.unifiedreader

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.journal.JournalFinishedList
import com.example.unifiedreader.feature.journal.JournalListFinishedDialog
import com.example.unifiedreader.feature.journal.JournalDisplay
import com.example.unifiedreader.feature.journal.JournalScreen
import com.example.unifiedreader.feature.library.VisibleResolvedLibraryCover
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
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopJournalReviewTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun finishedAndUnrated() {
        journal()
        show(hasContentDescription("See all Finished"), "finished")
        rule.onNodeWithText("Waiting for a rating").performClick()
        rule.onNode(hasText("Glass bridges") and hasAnyAncestor(isDialog())).assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("unrated")
    }

    @Test
    fun ratingsAndRemoval() {
        journal()
        show(hasContentDescription("See all ratings"), "ratings")
        rule.onNode(hasText("Rivers") and hasAnyAncestor(isDialog())).performClick()
        rule.onNodeWithText("Remove from journal").performScrollTo().performClick()
        rule.onNodeWithText("Remove this history?").assertIsDisplayed()
        rule.onNode(isDialog() and hasAnyDescendant(hasText("Cancel"))).captureLoop("resetlog")
        rule.onNodeWithText("Cancel").performClick()
    }

    @Test
    fun readingTime() {
        journal()
        show(hasContentDescription("See all What you read"), "readtime")
        rule.onNode(hasText("Rivers") and hasAnyAncestor(isDialog())).assertIsDisplayed()
    }

    @Test
    fun category() {
        journal()
        show(hasContentDescription("All categories"), "taste")
    }

    @Test
    fun scoreGroups() {
        journal()
        show(hasContentDescription("stars:", substring = true), "stacks")
        rule.onNode(hasText("4.5 ★") and hasAnyAncestor(isDialog())).assertIsDisplayed()
    }

    @Test
    fun pagesByDay() {
        journal()
        show(hasContentDescription("Pages per day details"), "daily")
    }

    @Test
    fun readingByMonth() {
        journal()
        rule.onNodeWithText("Year").performClick()
        rule.waitForJournalPeriod(Calendar.getInstance().get(Calendar.YEAR).toString())
        show(hasContentDescription("Reading time by month details"), "monthly")
    }

    @Test
    fun lastActiveYear() {
        journal(lastYear = true)
        rule.onNodeWithText("Year").performClick()
        rule.waitForJournalPeriod(Calendar.getInstance().get(Calendar.YEAR).toString())
        rule.onNodeWithText("No reading in", substring = true).assertIsDisplayed()
        rule.onRoot().captureLoop("quiet")
        val previousYear = (Calendar.getInstance().get(Calendar.YEAR) - 1).toString()
        rule.onNodeWithText("Go to $previousYear").performClick()
        rule.waitForJournalPeriod(previousYear)
        rule.onRoot().captureLoop("quiet-return")
        rule.onNodeWithText("Year").assertIsSelected()
        rule.onNodeWithText(previousYear).assertIsDisplayed()
        rule.onNodeWithText("No reading in", substring = true).assertDoesNotExist()
        rule.onNodeWithText("By hour").assertIsDisplayed()
        val finished = hasContentDescription("See all Finished")
        rule.onNode(hasScrollToIndexAction()).performScrollToNode(finished)
        rule.onNode(finished).assertIsDisplayed()
    }

    /** 0.62.0: after Month the Year's cards scrolled away plainly; only a card that changed its size still piled. */
    @Test
    fun yearPilesAfterMonth() {
        journal()
        rule.onNodeWithText("Year").performClick()
        rule.waitForJournalPeriod(Calendar.getInstance().get(Calendar.YEAR).toString())
        val first = rule.onNodeWithText("Reading time")
        val before = first.fetchSemanticsNode().boundsInRoot.top
        rule.onNode(hasScrollToIndexAction()).performTouchInput { swipeUp(bottom - 40f, bottom - 340f, 400) }
        rule.waitForIdle()
        rule.onRoot().captureLoop("year-pile")
        val after = first.fetchSemanticsNode().boundsInRoot.top
        assertTrue("The first card left its place: $before, then $after", after >= before - 1f)
    }

    @Test
    fun completedList() {
        val summaries = summaries(false)
        val end = summaries.first().events.first().occurredAtEpochMillis
        val list = JournalFinishedList(
            "list", "Rivers and crossings", end - 691_200_000L, end,
            summaries.size, 2, 15_600_000L, summaries.mapNotNull { it.catalogItem },
        )
        var done = false
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                JournalListFinishedDialog(
                    list, cover = { book, modifier ->
                        VisibleResolvedLibraryCover(book, { _, _ -> null }, { _, _ -> }, modifier = modifier)
                    }, onDeleteList = { error("Unexpected deletion") }, onDone = { done = true },
                )
            }
        }
        rule.onNode(isDialog()).captureLoop("listwin")
        rule.onNodeWithText("Done").performClick()
        rule.runOnIdle { assertTrue(done) }
    }

    private fun show(target: SemanticsMatcher, scene: String) {
        rule.onNode(hasScrollToIndexAction()).performScrollToNode(target)
        rule.onNode(target).performClick()
        rule.waitForIdle()
        rule.onNode(isDialog()).captureLoop(scene)
    }

    private fun journal(lastYear: Boolean = false) {
        val items = summaries(lastYear)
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
        LoopJournalPeriod(rule).await()
    }

    private fun summaries(lastYear: Boolean): List<JournalItemSummary> {
        val end = Calendar.getInstance().apply {
            if (lastYear) add(Calendar.YEAR, -1)
            set(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, 12)
        }.timeInMillis
        val names = listOf("Rivers", "The last orchard", "Painted tides", "Glass bridges")
        val genres = listOf("History", "Poetry", "Adventure", "Mystery")
        return names.mapIndexed { index, name ->
            val kind = if (index == 3) ReadableItemKind.COMIC else ReadableItemKind.BOOK
            val media = if (index == 3) JournalMediaType.COMIC else JournalMediaType.BOOK
            val book = ReadableItem(
                name, SourceType.LOCAL, "library", title = name, format = FormatType.PDF, kind = kind,
                bookMetadata = BookMetadata(authors = listOf("A. Rivers"), genres = listOf("Fiction", genres[index])),
            )
            val ref = JournalItemRef(name, SourceType.LOCAL, "library", name, coverUrl = null, itemKind = kind, format = book.format)
            val event = JournalReadingEvent(
                "finish-$index", name, book.sourceType, book.libraryId, name, null, kind, book.format,
                JournalReadingEventType.FINISHED, 0.0, 100.0, 1, 80, 80, end,
            )
            val session = JournalReadingSession(
                "read-$index", name, book.sourceType, book.libraryId, name, null, kind, book.format,
                media, end - 3_900_000L, end, 3_900_000L, null, null, 1, 80, 80,
            )
            val entry = if (index == 3) null else ItemJournalEntry(
                name, book.sourceType, book.libraryId, name, null, kind, book.format, 10 - index, "A private note", end, end,
            )
            JournalItemSummary(ref, listOf(event), listOf(session), book, entry)
        }
    }
}
