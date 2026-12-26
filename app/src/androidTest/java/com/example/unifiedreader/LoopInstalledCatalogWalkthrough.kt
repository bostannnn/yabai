package com.example.unifiedreader

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToKey
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import org.junit.Assume.assumeTrue
import org.junit.Test

class LoopInstalledCatalogWalkthrough : LoopInstalledWalkthrough() {
    @Test
    fun breakdowns() {
        open("Journal")
        open("Month")
        find(hasText("By hour"))
        reveal(label("Pages per day details"))
        capture("daily", label("Close"))
    }

    @Test
    fun timeByMonth() {
        open("Journal")
        open("Year")
        find(hasText("By hour"))
        reveal(label("Reading time by month details"))
        capture("monthly", label("Close"))
    }

    @Test
    fun readingDay() {
        open("Journal")
        open("Month")
        find(hasText("By hour"))
        reveal(hasContentDescription("1 finished", substring = true))
        capture("day", hasText("The Lantern Road") and hasAnyAncestor(isDialog()))
    }

    @Test
    fun readingHistory() {
        open("Journal")
        open("Year")
        find(hasText("By hour"))
        reveal(label("See all What you read"))
        find(hasScrollToIndexAction() and hasAnyAncestor(isDialog())).performScrollToNode(hasText("Glass Meridian"))
        find(hasText("Glass Meridian") and hasAnyAncestor(isDialog())).performClick()
        capture("history", hasText("Your rating"))
        find(hasText("Remove from journal")).performScrollTo().performClick()
        capture("resetlog", hasText("Remove this history?"))
        open("Cancel")
    }

    private fun grimmoryLibrary() {
        open("Library")
        val picker = label("Choose library source")
        find(picker)
        if (compose.onAllNodes(picker and hasText("Grimmory")).fetchSemanticsNodes().isEmpty()) {
            open("Choose library source")
            find(hasText("Grimmory") and hasAnyAncestor(isDialog())).performClick()
        }
        find(hasText("Filters") or hasContentDescription("Filters", substring = true))
        compose.waitForIdle()
        val filter = label("Remove Fantasy")
        if (compose.onAllNodes(filter).fetchSemanticsNodes().isNotEmpty()) {
            open("Remove Fantasy")
            compose.waitForIdle()
        }
    }

    private fun hideReadingPane() {
        if (compose.onAllNodes(label("Hide reading pane")).fetchSemanticsNodes().isNotEmpty()) open("Hide reading pane")
    }

    private fun showBook(id: String) {
        grimmoryLibrary()
        hideReadingPane()
        val card = hasTestTag("library-grid-card-grimmory:item:$id")
        if (id == "3") {
            find(hasScrollToIndexAction(), unmerged = true).performScrollToNode(card)
        }
        find(hasContentDescription("More actions") and hasAnyAncestor(card), unmerged = true)
            .performScrollTo().performTouchInput { longClick() }
        open("Book details")
        find(hasText("About") and hasAnyAncestor(isDialog()))
    }

    @Test
    fun journalPeriods() {
        open("Journal")
        open("Month")
        find(hasText("By hour"))
        open("Previous period")
        capture("quiet", hasText("No reading in", substring = true))
        open("Previous period")
        capture("sparse", hasText("day read"))
    }

    @Test
    fun archivedList() {
        open("Journal")
        open("Year")
        find(hasText("By hour"))
        reveal(hasText("The winter shelf"))
        capture("listwin", hasText("Done"))
        open("Done")
    }

    @Test
    fun longTitle() {
        showBook("3")
        capture("long", hasText("The Salt Orchard and", substring = true))
    }

    @Test
    fun readingShelves() {
        grimmoryLibrary()
        val show = label("Show reading pane")
        val toggle = show or label("Hide reading pane")
        assumeTrue("a tablet on its side", compose.onAllNodes(toggle).fetchSemanticsNodes().isNotEmpty())
        if (compose.onAllNodes(show).fetchSemanticsNodes().isNotEmpty()) open("Show reading pane")
        capture("single", hasTestTag("library-pane"))
        val reading = hasContentDescription("In progress") and !isToggleable()
        val pile = find(reading)
        val last = pile.fetchSemanticsNode().config.getOrNull(SemanticsProperties.ProgressBarRangeInfo)?.range?.endInclusive?.toInt() ?: 0
        val next = reading and SemanticsMatcher("next Star Courier issue") {
            val words = it.config.getOrNull(SemanticsProperties.StateDescription).orEmpty()
            "Star Courier" in words && "Up next" in words && ("Issue 2" in words || "#2" in words)
        }
        var index = 0
        while (index < last && compose.onAllNodes(next).fetchSemanticsNodes().isEmpty()) {
            index++
            pile.performSemanticsAction(SemanticsActions.SetProgress) { it(index.toFloat()) }
            compose.waitForIdle()
        }
        capture("next", next)
    }

    @Test
    fun classifiedTag() {
        open("Settings")
        find(hasText("Tags")).performScrollTo().performClick()
        find(hasText("Grimmory")).performClick()
        find(hasText("Set in") and hasClickAction()).performScrollTo().performClick()
        val place = hasText("Japan") or hasText("Lisbon") or hasText("Kyoto") or hasText("Portugal") or hasText("Illustrated")
        find(place).performScrollTo().performClick()
        capture("tag", hasText("Show in"))
    }

    @Test
    fun classifiedPlace() {
        showBook("5")
        val tag = hasText("Lisbon") and hasAnyAncestor(isDialog())
        find(tag).performScrollTo().performTouchInput { longClick() }
        capture("tag-place", hasText("Region"))
        open("Done")
    }

    private fun openFilters() {
        grimmoryLibrary()
        hideReadingPane()
        find(hasText("Filters") or hasContentDescription("Filters", substring = true)).performClick()
    }

    private fun filterPage(section: String, link: String) {
        val inSheet = hasAnyAncestor(isDialog())
        find(hasScrollToIndexAction() and inSheet).performScrollToKey("section:$section")
        find(hasText(link, substring = true) and inSheet).performScrollTo().performClick()
    }

    @Test
    fun classifiedFilters() {
        openFilters()
        filterPage("SetIn", " places")
        capture("place", hasText("Done"))
        open("Done")
        find(label("Close filters"))
        filterPage("When", "All periods")
        capture("era", hasText("Done"))
    }

    @Test
    fun noMatches() {
        openFilters()
        filterPage("Pages", "Exact pages")
        val minimum = find(hasText("Minimum") and hasSetTextAction())
        minimum.performClick().performTextReplacement("9999")
        minimum.performImeAction()
        find(hasText("0 books"))
        open("Apply range")
        open("Close filters")
        capture("none", hasText("Show all titles"))
        open("Show all titles")
    }

    @Test
    fun savedFilter() {
        openFilters()
        filterPage("Genre", "All ")
        find(hasText("Fantasy") and hasAnyAncestor(isDialog())).performClick()
        open("Done")
        open("Save as list")
        find(hasSetTextAction() and hasAnyAncestor(isDialog())).performTextReplacement("Saved search")
        open("Create list")
        find(hasText("Saved to Lists"))
        open("Open")
        open("Change filters")
        capture("saved", hasText("Save changes"))
        find(hasSetTextAction() and hasAnyAncestor(isDialog())).performTextReplacement("Retitled")
        find(hasText("Change filters") and hasAnyAncestor(isDialog())).performClick()
        open("Done")
        find(hasText("Retitled") and hasSetTextAction())
        open("Discard")
    }

    @Test
    fun magicShelf() {
        open("Lists")
        find(hasText("Grimmory ", substring = true)).performClick()
        reveal(hasText("Cosy evenings"))
        capture("magic", hasText("magic shelf", substring = true))
    }

    @Test
    fun partialOrder() {
        openOfflineDocument(compose, "Courier run.cbl")
        find(hasText("Imported 2 of 3 issues", substring = true))
        capture("partial", hasText("Courier run"))
    }

    @Test
    fun damagedDownload() {
        grimmoryLibrary()
        hideReadingPane()
        find(hasTestTag("library-grid-card-grimmory:item:5"), unmerged = true)
            .performScrollTo().performTouchInput { click() }
        find(hasText("Download damaged"))
        capture("broken", hasText("Download again"))
        open("Back to library")
    }

    @Test
    fun relatedBook() {
        showBook("5")
        val related = hasContentDescription("Brass Equator", substring = true)
        find(hasScrollToIndexAction() and hasAnyAncestor(isDialog())).performScrollToKey("series")
        find(related).performClick()
        capture("related", label("Previous book"))
        open("Previous book")
        find(hasText("Glass Meridian") and hasAnyAncestor(isDialog())).assertIsDisplayed()
    }
}
