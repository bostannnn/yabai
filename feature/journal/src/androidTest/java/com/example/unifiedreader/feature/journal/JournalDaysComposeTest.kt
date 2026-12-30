package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.requiredWidth
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class JournalDaysComposeTest {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun ratingsAndDaysBothKeepTheirLeadingRowAndOffset() {
        val now = System.currentTimeMillis()
        val snapshot = snapshot(now, JournalPeriod.MONTH, 32)
        val display = JournalDisplay(snapshot)
        rule.setContent {
            MaterialTheme {
                JournalStatsContent(display, emptyList(), {}, { _, _, _ -> }, modifier = Modifier.width(360.dp))
            }
        }
        val list = rule.onNode(hasScrollToIndexAction() and SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange))
        rule.waitUntil(5_000) { rule.onAllNodesWithText("Ratings").fetchSemanticsNodes().isNotEmpty() }
        val ratings = rule.onNodeWithText("Ratings")
        val distance = ratings.getUnclippedBoundsInRoot().top - list.getUnclippedBoundsInRoot().top
        list.performSemanticsAction(SemanticsActions.ScrollBy) { it(0f, with(rule.density) { (distance - 12.dp).toPx() }) }
        val position = ratings.assertIsDisplayed().getUnclippedBoundsInRoot().top
        assertTrue(position - list.getUnclippedBoundsInRoot().top < 32.dp)
        val offset = list.fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange].value()
        assertTrue(offset > 0f)
        rule.onNodeWithText("Days").performClick()
        val rows = journalDays(computePeriodOverview(snapshot, JournalPeriod.MONTH, now), snapshot, now)
        val firstVisit = rows.filterIsInstance<JournalDaysRow.Sitting>().first()
        rule.waitUntil(5_000) { rule.onAllNodesWithContentDescription(firstVisit.description).fetchSemanticsNodes().isNotEmpty() }
        list.performScrollToIndex(8)
        list.performSemanticsAction(SemanticsActions.ScrollBy) { it(0f, 10f) }
        val visit = rule.onNodeWithContentDescription((rows[8] as JournalDaysRow.Sitting).description)
        val daysTop = visit.assertIsDisplayed().getUnclippedBoundsInRoot().top
        rule.onNodeWithText("Overview").performClick()
        assertEquals(position, ratings.assertIsDisplayed().getUnclippedBoundsInRoot().top)
        assertEquals(offset, list.fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange].value(), 1f)
        rule.onNodeWithText("Days").performClick()
        assertEquals(daysTop, visit.assertIsDisplayed().getUnclippedBoundsInRoot().top)
    }

    @Test
    fun largeComicRowKeepsTimeAndPagesWithDurationBelowAndOneSpokenLabel() {
        val now = System.currentTimeMillis()
        val first = snapshot(now, JournalPeriod.MONTH, 1).sessions.single()
        val start = localDate(first.startedAtEpochMillis).atTime(23, 58).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val length = 160 * 60_000L
        val comic = first.copy(
            itemKind = ReadableItemKind.COMIC, mediaType = JournalMediaType.COMIC, format = FormatType.CBZ,
            startedAtEpochMillis = start, endedAtEpochMillis = start + length, durationMillis = length,
            fromPage = 120, toPage = 145,
        )
        val snapshot = JournalStateComputer { now }.snapshot(emptyList(), listOf(comic), emptyList())
        val overview = computePeriodOverview(snapshot, JournalPeriod.MONTH, now)
        val rows = journalDays(overview, snapshot, now).filterIsInstance<JournalDaysRow.Sitting>()
        val page = JournalPage(
            overview, JournalHistory(snapshot), JournalCovers({ _, _ -> null }, { _, _ -> }),
            emptyList(), null, JournalPageActions({}, {}),
        )
        rule.setContent {
            val density = Density(LocalDensity.current.density, fontScale = 2f)
            CompositionLocalProvider(LocalDensity provides density) {
                MaterialTheme { JournalDaysList(page, rows, now, rememberLazyListState(), Modifier.requiredWidth(328.dp)) }
            }
        }
        rule.onNodeWithContentDescription("23:58, The Lantern Road, Pages 120 to 145, 2 hours 40 minutes").assertIsDisplayed()
        val pages = "Pages 120 to 145"
        val duration = "2 h 40 min"
        for (text in listOf("23:58", pages, duration)) {
            val results = mutableListOf<TextLayoutResult>()
            rule.onNodeWithText(text, useUnmergedTree = true)
                .performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(results) }
            val layout = results.single()
            assertFalse(text, layout.hasVisualOverflow)
            assertFalse(text, layout.isLineEllipsized(layout.lineCount - 1))
            if (text == "23:58") assertEquals(1, layout.lineCount)
        }
        val bottom = rule.onNodeWithText(pages, useUnmergedTree = true).getUnclippedBoundsInRoot().bottom
        assertTrue(rule.onNodeWithText(duration, useUnmergedTree = true).getUnclippedBoundsInRoot().top >= bottom)
    }

    @Test
    fun switchingBackToALargeYearReusesTheSameRows() {
        val now = System.currentTimeMillis()
        val history = JournalHistory(snapshot(now, JournalPeriod.YEAR, 5_000))
        val overview = computePeriodOverview(history.snapshot, JournalPeriod.YEAR, now)
        val view = mutableStateOf(JournalView.DAYS)
        var visible = emptyList<JournalDaysRow>()
        rule.setContent {
            val rows = rememberJournalDays(overview, history, now, view.value)
            SideEffect { visible = rows.orEmpty() }
        }
        rule.waitUntil(10_000) { visible.isNotEmpty() }
        val first = rule.runOnIdle { visible }
        assertEquals(5_000, first.count { it is JournalDaysRow.Sitting })
        repeat(3) {
            rule.runOnIdle { view.value = JournalView.OVERVIEW }
            rule.runOnIdle {
                assertTrue(visible.isEmpty())
                view.value = JournalView.DAYS
            }
            rule.runOnIdle { assertSame(first, visible) }
        }
    }

    private fun snapshot(now: Long, period: JournalPeriod, count: Int): JournalSnapshot {
        val first = periodBounds(period, now).first
        val sessions = List(count) { index ->
            val start = first + index * FullHour / 4
            val duration = 3 * 60_000L
            JournalReadingSession(
                id = "visit-$index", itemId = "book", itemTitle = "The Lantern Road", libraryId = "library",
                sourceType = SourceType.LOCAL, coverUrl = null, itemKind = ReadableItemKind.BOOK,
                format = FormatType.EPUB, mediaType = JournalMediaType.BOOK, startedAtEpochMillis = start,
                endedAtEpochMillis = start + duration, durationMillis = duration, fromPercent = null, toPercent = null,
                fromPage = null, toPage = null, pageCount = null,
            )
        }
        val entry = sessions.first().toItemRef().toJournalEntry(8, "", now, now)
        return JournalStateComputer { now }.snapshot(emptyList(), sessions, listOf(entry))
    }
}
