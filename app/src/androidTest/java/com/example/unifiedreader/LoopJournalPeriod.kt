package com.example.unifiedreader

import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onAllNodesWithText
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.util.Locale

// Keep the first column addressable after Reading time is covered and loses its semantics.
internal val journalFirstPile = hasTestTag("journal-overview-0") and hasScrollToIndexAction()
internal val journalSecondPile = hasTestTag("journal-overview-1") and hasScrollToIndexAction()

internal fun journalPileContaining(target: SemanticsMatcher) =
    (journalFirstPile or journalSecondPile) and hasAnyDescendant(target)

/** The header changes before the loading panels give way to the period's lazy list. */
internal fun ComposeTestRule.waitForJournalPeriod(title: String) {
    waitUntil(5_000) {
        if (!mainClock.autoAdvance) mainClock.advanceTimeByFrame()
        onAllNodesWithText(title).fetchSemanticsNodes().isNotEmpty() &&
            onAllNodes(journalFirstPile).fetchSemanticsNodes().isNotEmpty()
    }
}

/** Month and Year each remember their own position in the eighteen-month fixture. */
internal class LoopJournalPeriod(private val rule: ComposeTestRule) {
    private val now = YearMonth.now()
    private val oldest = now.minusMonths(17)
    private var month = now
    private var year = now.year
    private var yearly = false

    fun await() {
        val title = if (yearly) year.toString() else month.format(DateTimeFormatter.ofPattern("MMMM yyyy", Locale.US))
        rule.waitForJournalPeriod(title)
    }

    fun turn(direction: String) {
        val step = if (direction == "Previous period") -1 else 1
        if (yearly) year = (year + step).coerceIn(oldest.year, now.year)
        else month = month.plusMonths(step.toLong()).coerceIn(oldest, now)
        await()
    }

    fun switchTo(label: String) {
        yearly = label == "Year"
        await()
    }
}
