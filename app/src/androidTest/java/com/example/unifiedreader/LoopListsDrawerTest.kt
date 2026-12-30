package com.example.unifiedreader

import androidx.activity.BackEventCompat
import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performScrollToKey
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.settings.ThemeMode
import kotlin.math.abs
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test

/** Lists as folders in a drawer: they lie over each other, the one you touch becomes its page, and Back returns it. */
class LoopListsDrawerTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    private val fixture = LoopListsFixture()
    private val state = fixture.state

    @Before
    fun edgeToEdge() = rule.runOnUiThread { rule.activity.enableEdgeToEdge() }

    @Test
    fun theFoldersLieOverEachOther() {
        launch()
        for (mode in listOf(ThemeMode.Graphite, ThemeMode.Paper)) {
            fixture.theme = mode
            rule.settle()
            rule.onRoot().captureLoop("lists-drawer-$mode")
        }
        fixture.theme = ThemeMode.Graphite
        serverDrawer().performTouchInput { swipe(center, center - Offset(0f, 260.dp.toPx()), 900) }
        rule.settle()
        rule.onRoot().captureLoop("lists-drawer-scrolled")
        serverDrawer().performScrollToKey(lastFolder())
        rule.settle()
        rule.onRoot().captureLoop("lists-drawer-end")
    }

    @Test
    fun searchStartsAtTheTopAndCancelReturnsToTheSameFolder() {
        fixture.servers = fixture.serverLists(400)
        state.filter = ListsFilter.Server(SourceType.KAVITA)
        launch()
        val field = rule.onNodeWithContentDescription("Search lists and books")
        val tools = rule.onNodeWithContentDescription("Sort: Name")
        val before = tools.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        drawer(0).performScrollToIndex(90)
        rule.settle()
        assertEquals(before, tools.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        fun position() = drawer(0).fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange].value()
        val saved = position()
        assertTrue(saved > 0f)
        field.assertIsDisplayed().performClick().performTextReplacement("Kavita list")
        rule.waitUntil(5_000) { rule.onAllNodes(hasText("Kavita list 1")).fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Kavita list 1").assertIsDisplayed()
        rule.onNode(hasScrollToIndexAction()).performScrollToIndex(100)
        field.performTextReplacement("Winter")
        rule.waitUntil(5_000) { rule.onAllNodes(hasText("Winter evenings")).fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Winter evenings").assertIsDisplayed()
        rule.onNodeWithText("Cancel").performClick()
        rule.settle()
        assertEquals(saved, position(), 0f)
        assertEquals(before, tools.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
    }

    @Test
    fun losingTheSelectedServerDuringSearchReturnsTheSingleDrawerToTheTop() {
        fixture.own = fixture.own + List(120) { fixture.list("local-$it", "Local $it", 1..4) }
        fixture.servers = fixture.serverLists(400)
        state.filter = ListsFilter.Server(SourceType.KAVITA)
        launch()
        org.junit.Assume.assumeTrue(!wide())
        drawer(0).performScrollToIndex(90)
        rule.runOnIdle { assertTrue(state.gridState.firstVisibleItemIndex > 0) }
        rule.onNodeWithContentDescription("Search lists and books").performClick().performTextReplacement("Winter")
        rule.waitUntil(5_000) { rule.onAllNodes(hasText("Winter evenings")).fetchSemanticsNodes().isNotEmpty() }
        rule.runOnIdle { fixture.servers = fixture.servers.filter { it.server?.sourceType != SourceType.KAVITA } }
        rule.settle()
        rule.onNodeWithText("Cancel").performClick()
        rule.settle()
        rule.runOnIdle {
            assertEquals(0, state.gridState.firstVisibleItemIndex)
            assertEquals(0, state.gridState.firstVisibleItemScrollOffset)
        }
    }

    /** Jumping to and fro never leaves a gap where a folder should lie. */
    @Test
    fun noFolderIsMissingAfterAJump() {
        launch()
        val missing = mutableListOf<String>()
        repeat(Jumps) { jump ->
            // From rest, and from the middle of a pile, where the next folder is ready but not yet on the screen.
            if (jump % 4 == 0) {
                fixture.theme = ThemeMode.Paper
                rule.settle()
                fixture.theme = ThemeMode.Graphite
            }
            val list = serverDrawer()
            list.performScrollToIndex(0)
            list.performTouchInput { swipe(center, center - Offset(0f, (150 + jump * 9).dp.toPx()), 900) }
            if (jump % 2 == 0) rule.settle()
            list.performScrollToKey(lastFolder())
            rule.settle()
            val picture = rule.onRoot().captureToImage().asAndroidBitmap()
            val ground = picture.getPixel(2, picture.height / 2)
            val gaps = rule.onAllNodes(hasText("Kavita list", substring = true)).fetchSemanticsNodes().filter { node ->
                val spot = node.boundsInRoot
                // Higher up a gap would show the folder before it.
                val y = (spot.top + GapShows * rule.density.density).toInt()
                y in 0 until picture.height && near(picture.getPixel(spot.center.x.toInt(), y), ground)
            }
            if (gaps.isNotEmpty()) {
                rule.onRoot().captureLoop("lists-gap-$jump")
                missing += "$jump: " + gaps.map { it.config[SemanticsProperties.Text] }
            }
        }
        assertEquals(emptyList<String>(), missing)
    }

    @Test
    fun aFolderOpensAndGoesBack() {
        launch()
        val folder = rule.onNode(hasText("Winter evenings", substring = true) and hasClickAction())
        val place = folder.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.mainClock.autoAdvance = false
        folder.performClick()
        film("lists-open", FlightFrames)
        rule.mainClock.autoAdvance = true
        rule.settle()
        rule.onNodeWithText("Winter evenings").assertIsDisplayed()
        rule.onRoot().captureLoop("lists-page")
        rule.mainClock.autoAdvance = false
        rule.runOnUiThread { rule.activity.onBackPressedDispatcher.onBackPressed() }
        film("lists-back", BackFrames)
        rule.mainClock.autoAdvance = true
        rule.settle()
        rule.runOnIdle { assertNull(state.openListId) }
        assertEquals(place, folder.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        fixture.theme = ThemeMode.Paper
        rule.settle()
        folder.performClick()
        rule.settle()
        rule.onRoot().captureLoop("lists-page-Paper")
        rule.onNode(hasScrollToIndexAction()).performTouchInput { swipe(center, center - Offset(0f, 330.dp.toPx()), 900) }
        rule.settle()
        rule.onRoot().captureLoop("lists-page-scrolled")
    }

    /** A swipe back moves the page with the finger; let go early, it opens again. */
    @Test
    fun aSwipeBackCanChangeItsMind() {
        launch()
        rule.onNode(hasText("Winter evenings", substring = true) and hasClickAction()).performClick()
        rule.settle()
        val back = rule.activity.onBackPressedDispatcher
        fun event(progress: Float) = BackEventCompat(0f, 0f, progress, BackEventCompat.EDGE_LEFT)
        rule.runOnUiThread { back.dispatchOnBackStarted(event(0f)) }
        repeat(6) { step ->
            rule.runOnUiThread { back.dispatchOnBackProgressed(event((step + 1) / 6f)) }
            rule.waitForIdle()
        }
        rule.runOnIdle { assertTrue(state.flight.progress < 0.5f) }
        rule.onRoot().captureLoop("lists-swipe-back")
        rule.runOnUiThread { back.dispatchOnBackCancelled() }
        rule.settle()
        rule.runOnIdle {
            assertEquals("winter", state.openListId)
            assertEquals(1f, state.flight.progress)
        }
        rule.runOnUiThread {
            back.dispatchOnBackStarted(event(0f))
            back.dispatchOnBackProgressed(event(0.5f))
        }
        rule.waitForIdle()
        rule.runOnUiThread { back.onBackPressed() }
        rule.settle()
        rule.runOnIdle { assertNull(state.openListId) }
    }

    @Test
    fun anEmptyListAndAPlaceWithHundreds() {
        fixture.servers = fixture.serverLists(400)
        launch()
        if (wide()) {
            val server = drawer(1)
            val short = rule.onNode(hasText("Winter evenings", substring = true) and hasClickAction())
            val held = short.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
            server.performScrollToIndex(200)
            rule.settle()
            assertEquals(held, short.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
            fixture.servers = fixture.serverLists(401)
            rule.settle()
            server.performScrollToIndex(300)
            rule.settle()
            assertEquals(held, short.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
            val laidOut = rule.onAllNodes(hasText("Kavita list", substring = true)).fetchSemanticsNodes()
            assertTrue(laidOut.size in 1 until 100)
            server.performScrollToIndex(0)
            rule.settle()
            assertEquals(held, short.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        }
        state.filter = ListsFilter.Server(SourceType.KAVITA)
        rule.settle()
        rule.onRoot().captureLoop("lists-hundreds")
        drawer(0).performScrollToIndex(90)
        rule.settle()
        rule.onRoot().captureLoop("lists-hundreds-middle")
        state.filter = ListsFilter.Yours
        rule.settle()
        state.openList("empty")
        rule.settle()
        rule.onNodeWithText("Add books").assertIsDisplayed()
        rule.onRoot().captureLoop("lists-page-empty")
    }

    private fun near(one: Int, other: Int): Boolean =
        listOf(16, 8, 0).sumOf { shift -> abs((one shr shift and 0xff) - (other shr shift and 0xff)) } < 24

    private fun drawer(index: Int) = rule.onNodeWithTag("lists-drawer-$index")

    private fun wide() = rule.onAllNodes(hasTestTag("lists-drawer-1")).fetchSemanticsNodes().isNotEmpty()

    private fun serverDrawer() = drawer(if (wide()) 1 else 0)

    private fun lastFolder() = if (wide()) "folder:kavita-4" else "folder:shelf"

    private fun film(name: String, frames: Int) {
        repeat(frames) { frame ->
            rule.mainClock.advanceTimeBy(if (frame == 0) 64 else 96)
            rule.onRoot().captureLoop("$name-$frame")
        }
    }

    private fun ComposeTestRule.settle() {
        waitForIdle()
        mainClock.advanceTimeBy(1_200)
        waitForIdle()
    }

    private fun launch() = rule.setContent { fixture.Content() }

    private companion object {
        const val FlightFrames = 9
        const val BackFrames = 7
        const val Jumps = 24
        const val GapShows = 92
    }
}
