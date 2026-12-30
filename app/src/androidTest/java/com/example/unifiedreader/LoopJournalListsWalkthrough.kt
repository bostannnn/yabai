package com.example.unifiedreader

import android.graphics.Bitmap
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isEnabled
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextReplacement
import androidx.test.core.app.ActivityScenario
import androidx.test.espresso.Espresso
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.After
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test

/** Launches production routes on the offline Loop fixture. Opt in with -e loopOffline true on a disposable phone. */
class LoopJournalListsWalkthrough {
    @get:Rule val compose = createEmptyComposeRule()
    private var scenario: ActivityScenario<MainActivity>? = null

    @Before
    fun openFixture() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        scenario = ActivityScenario.launch(MainActivity::class.java)
    }

    @After
    fun closeFixture() {
        scenario?.close()
    }

    private fun find(matcher: SemanticsMatcher) = compose.onAllNodes(matcher).also { results ->
        compose.waitUntil(15_000) {
            results.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()
        }
    }.onFirst()

    private fun open(text: String) {
        find(hasContentDescription(text) or hasText(text)).performClick()
    }

    private fun capture(scene: String, displayed: String) {
        find(hasText(displayed) or hasContentDescription(displayed)).assertExists()
        compose.waitForIdle()
        if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.waitForIdleSync()
        instrumentation.uiAutomation.waitForIdle(300, 5_000)
        val frame = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
        try {
            File(instrumentation.targetContext.cacheDir, "loop-jl-$scene.png").outputStream().use {
                check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
            }
        } finally {
            frame.recycle()
        }
    }

    @Test
    fun smartListDraft() {
        open("Lists")
        open("New")
        open("Smart list")
        open("Build with rules")
        capture("smart", "Add rule")
        open("Limit")
        capture("smartLimit", "10")
        open("Close")
        open("Sort by")
        capture("smartOrder", "Published, oldest first")
        open("Close")
        open("Add rule")
        capture("changeRule", "Genre")
        open("Genre")
        capture("rule", "Save rule")
    }

    @Test
    fun listOptions() {
        open("Lists")
        open("More")
        open("What Lists shows")
        capture("visible", "Close")
        open("Close")
        open("More")
        open("Select several")
        capture("several", "Select all")
    }

    @Test
    fun catalogLists() {
        open("Lists")
        open("Stalled")
        capture("stalled", "Started, then left for 21 days.")
        open("Back to lists")
        find(hasText("Grimmory ", substring = true)).performClick()
        find(hasContentDescription("Sort: ", substring = true))
        capture("placeLists", "All")
        find(hasContentDescription("Sort: ", substring = true)).performClick()
        capture("placeSort", "Sort lists")
    }

    @Test
    fun listDiscovery() {
        open("Lists")
        find(hasText("Want to read")).performSemanticsAction(SemanticsActions.OnLongClick)
        capture("manage", "List actions")
        open("Close")
        find(hasContentDescription("Search lists and books")).performClick().performTextReplacement("Glass")
        capture("listsearch", "Cancel")
        open("Clear search")
        open("Cancel")
        find(hasContentDescription("New"))
    }

    private fun createLocalList() {
        open("Lists")
        open("New")
        open("List")
        find(hasText("On this device"))
        find(hasSetTextAction() and hasAnyAncestor(isDialog())).performTextReplacement("Winter reading")
        open("Create list")
        find(hasText("Add books"))
    }

    @Test
    fun localList() {
        createLocalList()
        capture("blanklist", "Add books")
        open("More for this list")
        open("Delete list")
        capture("deleteList", "Delete")
        open("Cancel")
        open("Add books")
        find(hasText("0 picked"))
        open("Glass Meridian")
        open("The Salt Orchard")
        capture("add", "2 picked")
        open("Done")
        find(hasText("Glass Meridian"))
        capture("manual", "Edit")
        open("List order")
        capture("listSort", "Hide finished")
        // A phone's sheet has Done; a tablet's menu closes with Back.
        if (compose.onAllNodes(hasText("Done")).fetchSemanticsNodes().isEmpty()) Espresso.pressBack() else open("Done")
        open("Edit")
        capture("edit", "Reading order")
        find(hasContentDescription("Options for The Salt Orchard")).performScrollTo().performClick()
        capture("move", "Remove from list")
        open("Close")
        open("Cancel editing")
        open("More for this list")
        open("Select books")
        open("Select all")
        capture("listpick", "2 selected")
        open("Stop selecting")
        open("Back to lists")
        find(hasContentDescription("Search lists and books")).performClick().performTextReplacement("Glass")
        capture("listsearch", "Books in your lists")
    }

    @Test
    fun smartConditions() {
        open("Lists")
        open("New")
        open("Smart list")
        open("Build with rules")
        find(hasSetTextAction()).performTextReplacement("Winter fantasy")
        open("Add rule")
        saveGenreRule()
        find(hasText("Add group")).performScrollTo().performClick()
        saveGenreRule(exclude = true)
        find(hasText("Add a rule to the group")).performScrollTo()
        capture("group", "And this group")
        find(hasText("No matching books")).performScrollTo()
        capture("zero", "No matching books")
    }

    private fun saveGenreRule(exclude: Boolean = false) {
        // The editor behind the picker has its own Genre row once a rule exists.
        val inSheet = hasAnyAncestor(isDialog())
        find(hasText("Genre") and inSheet).performClick()
        if (exclude) find(hasText("None of") and inSheet).performClick()
        find(hasText("Fantasy") and inSheet).performClick()
        find(hasText("Save rule") and inSheet and isEnabled()).performClick()
        compose.waitUntil(15_000) {
            compose.onAllNodes(isDialog()).fetchSemanticsNodes(atLeastOneRootRequired = false).isEmpty()
        }
    }

    private fun reveal(label: String) = reveal(hasText(label) or hasContentDescription(label))

    private fun reveal(target: SemanticsMatcher) {
        find(journalFirstPile)
        val column = journalPileContaining(target)
        // A previous reveal can have covered the next target, removing it from the semantics tree.
        if (compose.onAllNodes(column).fetchSemanticsNodes().isEmpty()) {
            compose.onNode(journalFirstPile).performScrollToIndex(0)
            if (compose.onAllNodes(journalSecondPile).fetchSemanticsNodes().isNotEmpty()) {
                compose.onNode(journalSecondPile).performScrollToIndex(0)
            }
        }
        find(column).performScrollToNode(target)
        find(target and hasClickAction() and hasAnyAncestor(column)).performClick()
    }

    @Test
    fun journalWithSessions() {
        open("Journal")
        open("Month")
        capture("month", "By hour")
        open("Year")
        capture("journal", "By hour")
        open("By hour details")
        capture("hours", "Close")
        open("Close")
        reveal("See all What you read")
        capture("readtime", "Close")
        open("Close")
        reveal(hasContentDescription("stars:", substring = true))
        capture("stacks", "Ratings")
        open("Close")
        reveal("All categories")
        capture("taste", "Most read")
    }

    @Test
    fun journalBrowsers() {
        open("Journal")
        open("Year")
        reveal("See all Finished")
        capture("finished", "Close")
        open("Waiting for a rating")
        capture("unrated", "Close")
        open("Close")
        reveal("See all ratings")
        capture("ratings", "Close")
        open("The Lantern Road")
        capture("review", "Your rating")
    }
}
