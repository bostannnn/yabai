package com.example.unifiedreader.feature.reader.comics

import androidx.activity.ComponentActivity
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.ReaderZoomOverlay
import com.example.unifiedreader.feature.reader.core.ReaderZoomPill
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w400dp-h800dp-mdpi")
class ComicZoomPillTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()
    private var dockHeight by mutableStateOf<Dp?>(null)
    private var viewport by mutableStateOf<ComicPageViewportState?>(ComicPageViewportState(2f, 0f, 0f))

    @Test
    fun `pill stays centred and follows the measured dock including the strip`() {
        showPill(MutableTransitionState(true))
        assertBottomGap(26.dp)
        rule.runOnIdle { dockHeight = LoopReaderDefaults.barHeight }
        assertBottomGap(94.dp)
        rule.runOnIdle { dockHeight = 136.25.dp }
        assertBottomGap(174.25.dp)
        rule.runOnIdle { dockHeight = null }
        assertBottomGap(26.dp)
    }

    @Test
    fun `the shared host rounds the PDF rise to the nearest pixel`() {
        val visible = MutableTransitionState(true)
        val page = requireNotNull(viewport)
        rule.setContent {
            MaterialTheme {
                Box(Modifier.fillMaxSize().testTag("page")) {
                    ReaderZoomOverlay(
                        visibleState = visible,
                        dockHeight = dockHeight,
                        roundRiseToPixels = true,
                        riseLabel = "pdfZoomRise",
                    ) {
                        ReaderZoomPill("2 / 5", page::zoomWindow, onWholePage = {})
                    }
                }
            }
        }
        assertBottomGap(26.dp, "2")
        rule.runOnIdle { dockHeight = 136.25.dp }
        assertBottomGap(174.dp, "2")
        rule.runOnIdle { dockHeight = 136.75.dp }
        assertBottomGap(175.dp, "2")
    }

    @Test
    fun `the caller's transition shows the pill and removes it after the exit fade`() {
        val visible = MutableTransitionState(false)
        showPill(visible)
        val pill = rule.onNodeWithText("Whole page")
        pill.assertDoesNotExist()
        rule.runOnIdle { visible.targetState = true }
        rule.waitForIdle()
        pill.assertExists()
        assertTrue(visible.isIdle)
        assertTrue(visible.currentState)

        rule.runOnIdle { visible.targetState = false }
        rule.waitForIdle()
        pill.assertDoesNotExist()
        assertTrue(visible.isIdle)
        assertFalse(visible.currentState)
    }

    @Test
    fun `a missing viewport removes the control even while visible`() {
        showPill(MutableTransitionState(true))
        rule.onNodeWithText("Whole page").assertExists()
        rule.runOnIdle { viewport = null }
        rule.onNodeWithText("Whole page").assertDoesNotExist()
    }

    private fun showPill(visible: MutableTransitionState<Boolean>) {
        rule.setContent {
            MaterialTheme {
                Box(Modifier.fillMaxSize().testTag("page")) {
                    ComicZoomPill(
                        visible = visible,
                        viewport = viewport,
                        position = "2–3 / 5",
                        dockVisible = dockHeight != null,
                        dockHeight = dockHeight ?: LoopReaderDefaults.barHeight,
                    )
                }
            }
        }
    }

    private fun assertBottomGap(expected: Dp, position: String = "2–3") {
        rule.mainClock.advanceTimeBy(1_000)
        val page = rule.onNodeWithTag("page").fetchSemanticsNode().boundsInRoot
        val label = rule.onNodeWithContentDescription("Page $position of 5, zoomed in").fetchSemanticsNode().boundsInRoot
        val reset = rule.onNodeWithText("Whole page").fetchSemanticsNode().boundsInRoot
        assertEquals(page.center.x, (label.left + reset.right) / 2f, 0.5f)
        assertEquals(with(rule.density) { expected.toPx() }, page.bottom - reset.bottom, 0.01f)
    }
}
