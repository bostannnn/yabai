package com.example.unifiedreader.feature.reader.comics

import androidx.activity.ComponentActivity
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.IntSize
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/** Drive the real controls without decoding pages or starting a reading session. */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w400dp-h800dp")
class ComicsReaderControlsTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()
    private lateinit var reader: ComicsReaderState
    private var finishes = 0
    private var pageTaps = 0

    @Test
    fun `a preview of the last pair cannot finish the issue before release`() {
        showControls()
        val slider = rule.onNodeWithContentDescription("Reading position")
        slider.performTouchInput { down(center) }
        rule.onNodeWithText("2–3 / 5").assertExists()
        rule.onNodeWithText("60%").assertExists()
        slider.performTouchInput { moveTo(Offset(width - 1f, center.y)) }
        rule.onNodeWithText("4–5 / 5").assertExists()
        rule.onNodeWithText("100%").assertExists()
        rule.onNodeWithContentDescription("Finish book").assertDoesNotExist()
        rule.runOnIdle { assertEquals(0, reader.currentPage) }

        slider.performTouchInput { up() }
        rule.runOnIdle {
            assertEquals(4, reader.currentPage)
            assertEquals(0, finishes)
        }
        rule.onNodeWithContentDescription("Finish book").performClick()
        rule.runOnIdle { assertEquals(1, finishes) }
    }

    @Test
    fun `a tap between the bars' buttons does not reach the page`() {
        showControls()
        rule.onNodeWithText("Star Courier").performClick()
        rule.onNodeWithText("1 / 5").performClick()
        rule.runOnIdle { assertEquals(0, pageTaps) }
        rule.onNodeWithTag("page").performTouchInput { click(center) }
        rule.runOnIdle { assertEquals(1, pageTaps) }
    }

    @Test
    fun `the strip number opens a pair and the phone picker marks both pages`() {
        showControls()
        rule.onNodeWithText("2–3").performClick()
        rule.onNodeWithContentDescription("Pages").performClick()
        rule.onNodeWithText("Pages 2–3 of 5 · 60%").assertExists()
        rule.onAllNodesWithTag(ComicPagesCurrentTag).assertCountEquals(2)
        rule.onNodeWithContentDescription("Reading position").assertDoesNotExist()
        press("4")
        rule.onNodeWithText("4–5 / 5").assertExists()
    }

    @Test
    fun `scroll hides the spread choice and paged display choices but keeps direction and page numbers`() {
        showControls()
        rule.onNodeWithContentDescription("Reading settings").performClick()
        press("Scroll")
        rule.onNodeWithText("Direction").assertExists()
        rule.onNodeWithText("Spread").assertDoesNotExist()
        rule.onNodeWithText("Scroll vertically through the issue.", substring = true).assertExists()
        press("Display")
        rule.onNodeWithText("Page turn").assertDoesNotExist()
        rule.onNodeWithText("Fit").assertDoesNotExist()
        rule.onNodeWithText("Page turns and fit are available in Paged mode.").assertExists()
        rule.onNodeWithText("Hide page numbers").assertExists()
    }

    @Test
    fun `whole page resets the live spread and its pan`() {
        val viewport = ComicPageViewportState(2f, 90f, -80f)
        val size = IntSize(800, 800)
        viewport.reconcileLayout(size, size, ComicPageFitMode.FitPage)
        rule.setContent {
            MaterialTheme {
                Box(Modifier.fillMaxSize()) {
                    ComicZoomPill(
                        visible = remember { MutableTransitionState(true) },
                        viewport = viewport,
                        position = "2–3 / 5",
                        dockVisible = false,
                        dockHeight = LoopReaderDefaults.barHeight,
                    )
                }
            }
        }

        rule.onNodeWithText("Whole page").performClick()
        rule.mainClock.advanceTimeBy(1_000)
        rule.runOnIdle {
            assertEquals(1f, viewport.scale, 0f)
            assertEquals(Offset.Zero, viewport.offset)
        }
    }

    /** Robolectric doesn't deliver touches to the sheet's own window, so use its accessibility action. */
    private fun press(text: String) {
        rule.onNodeWithText(text).performSemanticsAction(SemanticsActions.OnClick)
        rule.waitForIdle()
    }

    private fun showControls() {
        val item = ReadableItem(
            id = "comic", sourceType = SourceType.LOCAL, libraryId = "library",
            title = "Star Courier", format = FormatType.CBZ,
        )
        val pages = List(5) { ComicPageSpec("p$it", it, "Star Courier page ${it + 1}") }
        val source = object : ComicPageSource {
            override fun getPages(item: ReadableItem) = pages
            override suspend fun loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) =
                error("Controls must only request previews")
        }
        rule.setContent {
            MaterialTheme {
                val state = rememberComicsReaderState(item.id, pages.size, initialSpreadMode = ComicSpreadMode.Double)
                reader = state
                var panel by remember { mutableStateOf(ReaderPanelKind.None) }
                Box(Modifier.fillMaxSize().testTag("page").clickable { pageTaps++ })
                val spreads = remember { buildComicPageSpreads(pages, ComicReadingDirection.LTR, true, emptyMap()) }
                ComicsReaderChrome(
                    item = item,
                    pages = pages,
                    spreads = spreads,
                    position = spreads.comicDockPosition(spreads.resumeSpreadIndex(state), pages.size),
                    state = state,
                    pageSource = source,
                    readerWorkCoordinator = null,
                    stripLoadingEnabled = false,
                    pageNumbersVisible = true,
                    panel = panel,
                    onPanelChanged = { panel = it },
                    onPageNumbersVisibleChanged = {},
                    onBack = {},
                    onFinish = { finishes++ },
                    onDockHeightChanged = {},
                )
            }
        }
    }
}
