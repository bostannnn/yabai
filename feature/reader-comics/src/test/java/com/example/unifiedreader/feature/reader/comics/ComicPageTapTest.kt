package com.example.unifiedreader.feature.reader.comics

import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollDispatcher
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.TouchInjectionScope
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.IntSize
import com.example.unifiedreader.feature.reader.core.curl.PageCurlState
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTapTurner
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTarget
import com.example.unifiedreader.feature.reader.core.curl.pageCurlDragGesture
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** The first page in Curl: nothing lies before it, so the curl leaves a swipe back alone. */
@RunWith(RobolectricTestRunner::class)
class ComicPageTapTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<ComponentActivity>()
    private val actions = mutableListOf<String>()

    @Test
    fun `a swipe back from the first page turns no page, wherever the finger lifts`() {
        showFirstPage()
        touchPage { swipe(at(0.2f, 0.5f), at(0.95f, 0.5f)) }
        touchPage { swipe(at(0.1f, 0.5f), at(0.5f, 0.5f)) }
        assertEquals(emptyList<String>(), actions)
    }

    @Test
    fun `right to left, a swipe back from the first page turns no page`() {
        showFirstPage(ComicReadingDirection.RTL)
        touchPage { swipe(at(0.8f, 0.5f), at(0.05f, 0.5f)) }
        assertEquals(emptyList<String>(), actions)
    }

    @Test
    fun `a swipe up or down turns no page`() {
        showFirstPage()
        touchPage { swipe(at(0.95f, 0.8f), at(0.95f, 0.3f)) }
        touchPage { swipe(at(0.95f, 0.3f), at(0.95f, 0.8f)) }
        assertEquals(emptyList<String>(), actions)
    }

    @Test
    fun `a tap still turns the page, also when the finger rolls a little`() {
        showFirstPage()
        touchPage {
            down(at(0.95f, 0.5f))
            moveBy(Offset(-viewConfiguration.touchSlop / 2, 0f))
            up()
        }
        touchPage {
            down(at(0.5f, 0.5f))
            up()
        }
        assertEquals(listOf("next", "bars"), actions)
    }

    private fun TouchInjectionScope.at(x: Float, y: Float) = Offset(width * x, height * y)

    private fun touchPage(touch: TouchInjectionScope.() -> Unit) {
        composeRule.onNodeWithTag("page").performTouchInput {
            touch()
            // Long enough that the next touch is no double tap.
            advanceEventTime(viewConfiguration.doubleTapTimeoutMillis * 2)
        }
        composeRule.mainClock.advanceTimeBy(1_000)
        composeRule.waitForIdle()
    }

    private fun showFirstPage(direction: ComicReadingDirection = ComicReadingDirection.LTR) {
        composeRule.setContent {
            val scope = rememberCoroutineScope()
            var size by remember { mutableStateOf(IntSize.Zero) }
            Box(
                Modifier.fillMaxSize().onSizeChanged { size = it }.pageCurlDragGesture(
                    enabled = true,
                    rightToLeft = direction == ComicReadingDirection.RTL,
                    state = remember { PageCurlState() },
                    gestureScope = scope,
                    turner = remember { PageCurlTapTurner() },
                    canStartTurn = { it == PageCurlTarget.Next },
                    startTurn = { target, _ -> null.also { actions += "curl $target" } },
                    onTurnSettled = { _, _ -> },
                    onTurnEnded = {},
                ),
            ) {
                Box(
                    Modifier.comicGestureModifier(
                        gestureKey = "page",
                        containerSize = size,
                        imageSize = size,
                        viewportState = rememberComicPageViewportState("page"),
                        readingDirection = direction,
                        pageFitMode = ComicPageFitMode.FitPage,
                        animationScope = scope,
                        nestedScrollDispatcher = remember { NestedScrollDispatcher() },
                        onInteraction = {},
                        onToggleOverlay = { actions += "bars" },
                        onNavigatePrevious = { actions += "previous" },
                        onNavigateNext = { actions += "next" },
                    ).testTag("page"),
                )
            }
        }
    }
}
