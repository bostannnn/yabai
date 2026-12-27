package com.example.unifiedreader.feature.library

import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.ui.components.AppLayout
import kotlin.math.abs
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** The list, the cover behind it and the bar, in plain colours, so that every frame of a throw can be measured in its pixels. */
@RunWith(AndroidJUnit4::class)
class LibraryFoldTest {
    @get:Rule
    val rule = createComposeRule()

    private lateinit var fold: LibraryFoldState
    private lateinit var metrics: LibraryFoldMetrics
    private var held by mutableStateOf(false)

    @Test
    fun listCoverAndBarStayTogetherInEveryFrameOfAHardThrow() {
        launch()
        throwList(up = true)
        assertTrue("the throw went on into the list", fold.grid.firstVisibleItemIndex > 10)
        // Back down, hard enough to run into the header from deep in the list.
        repeat(3) { throwList(up = false) }
        assertEquals(0, fold.scrolled)
    }

    @Test
    fun aScrollNeverStopsHalfWay() {
        launch()
        // A slow drag that stops: back below 42 % of the way, on above it.
        dragBy(0.3f)
        assertEquals(0, fold.scrolled)
        dragBy(0.55f)
        assertEquals(1f, fold.progress, 0f)
        assertEquals("only as far as the list's first row", ListTop, fold.grid.firstVisibleItemIndex)
        dragBy(-0.3f)
        assertEquals(1f, fold.progress, 0f)
        // A short flick decides by its direction, however short the way was.
        dragBy(-0.2f, flick = true)
        assertEquals(0, fold.scrolled)
        dragBy(0.15f, flick = true)
        assertEquals(1f, fold.progress, 0f)
    }

    @Test
    fun aHeldListComesUpAndStaysUp() {
        launch()
        held = true
        settle()
        assertEquals(1f, fold.progress, 0f)
        dragBy(-0.8f, flick = true)
        assertEquals(1f, fold.progress, 0f)
        held = false
        settle()
        assertEquals("letting go moves nothing", 1f, fold.progress, 0f)
        dragBy(-0.8f)
        assertEquals(0, fold.scrolled)
    }

    private fun launch() {
        rule.setContent {
            Box(Modifier.fillMaxSize().background(Back).testTag("page")) { Page() }
        }
        rule.waitForIdle()
        rule.mainClock.autoAdvance = false
        look("at rest")
        rule.mainClock.autoAdvance = true
    }

    @Composable
    private fun Page() {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            metrics = libraryFoldMetrics(maxWidth, maxHeight, statusBar = 0.dp, fontScale = 1f)
            val grid = rememberLazyGridState()
            fold = rememberLibraryFold(grid, metrics.range, held, remember { LibrarySheetCover(covers = false) })
            Box(
                Modifier.padding(top = LibraryFoldMetrics.CoverTop).fillMaxWidth().height(metrics.cover.height)
                    .libraryFoldedCover(metrics, { fold.pose }, metrics::coverAt),
                contentAlignment = Alignment.TopCenter,
            ) { Spacer(Modifier.size(metrics.cover).background(Cover)) }
            LazyVerticalGrid(
                GridCells.Fixed(2),
                Modifier.padding(top = LibraryFoldBar).libraryFoldSheet(fold, Ground, Ground, 28.dp).testTag("list"),
                grid,
                verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
                flingBehavior = rememberLibraryFoldFling(fold),
            ) {
                item(span = { GridItemSpan(maxLineSpan) }) { Spacer(Modifier.libraryFoldWindow(fold, AppLayout.gridGap)) }
                item(span = { GridItemSpan(maxLineSpan) }) {
                    Box(Modifier.height(60.dp).fillMaxWidth()) {
                        Spacer(Modifier.offset(y = MarkDrop).align(Alignment.TopCenter).size(60.dp, 20.dp).background(Mark))
                    }
                }
                items(400) { Spacer(Modifier.height(180.dp).width(100.dp).background(Color.Gray)) }
            }
        }
    }

    /** [up] throws the list up. Every frame under the finger and after it is looked at. */
    private fun throwList(up: Boolean) {
        rule.mainClock.autoAdvance = false
        val list = rule.onNodeWithTag("list")
        val way = if (up) -1 else 1
        list.performTouchInput { down(Offset(width * .2f, height * (if (up) .9f else .2f))) }
        repeat(4) {
            list.performTouchInput { moveBy(Offset(0f, way * height * .14f), delayMillis = 16) }
            look("finger")
        }
        list.performTouchInput { up() }
        var still = 0
        var frames = 0
        var last = fold.grid.firstVisibleItemIndex to fold.grid.firstVisibleItemScrollOffset
        while (still < 8 && frames < 400) {
            rule.mainClock.advanceTimeByFrame()
            // Deep in the list nothing moves behind it any more.
            if (fold.grid.firstVisibleItemIndex <= 6 || frames % 20 == 0) look("frame $frames")
            val now = fold.grid.firstVisibleItemIndex to fold.grid.firstVisibleItemScrollOffset
            still = if (now == last) still + 1 else 0
            last = now
            frames++
        }
        rule.mainClock.autoAdvance = true
        rule.waitForIdle()
    }

    private fun dragBy(share: Float, flick: Boolean = false) {
        rule.onNodeWithTag("list").performTouchInput {
            val steps = if (flick) 5 else 20
            val slop = viewConfiguration.touchSlop * (if (share > 0) 1 else -1)
            down(Offset(width * .2f, height * (if (share > 0) .9f else .1f)))
            moveBy(Offset(0f, -slop), delayMillis = 16)
            repeat(steps) { moveBy(Offset(0f, -share * fold.range / steps), delayMillis = 16) }
            if (!flick) advanceEventTime(300)
            up()
        }
        settle()
    }

    /** Past the moment that the fold waits for a throw. */
    private fun settle() {
        rule.waitForIdle()
        rule.mainClock.advanceTimeBy(200)
        rule.waitForIdle()
    }

    /** One frame's picture: where the list's edge is, where its first row stands, and whether the cover is where that edge puts it. */
    private fun look(moment: String) {
        val picture = rule.onNodeWithTag("page").captureToImage().asAndroidBitmap()
        val density = rule.density
        val bar = with(density) { LibraryFoldBar.roundToPx() }
        val middle = picture.width / 2
        val edge = (bar until picture.height).firstOrNull { y -> listOf(Ground, Mark).any { picture.near(middle, y, it) } } ?: return
        val mark = (edge until picture.height).firstOrNull { y -> picture.near(middle, y, Mark) }
        val moves = "$moment, list at ${edge - bar}"
        if (edge > bar) {
            val drop = with(density) { MarkDrop.roundToPx() }
            assertEquals("$moves: the first row stands on the list", drop.toFloat(), (mark!! - edge).toFloat(), 1.5f)
        }
        val progress = 1f - (edge - bar) / fold.range.toFloat()
        val at = metrics.coverAt(progress)
        with(density) {
            val half = metrics.cover.width.toPx() * at.scale / 2
            val left = at.centerX.toPx() - half
            val top = at.centerY.toPx() - half * LibraryFoldCoverRatio
            // Just inside the cover it is there, just outside it isn't.
            val row = (top + 6).roundToInt()
            val x = at.centerX.roundToPx()
            if (row + 4 < maxOf(edge, bar)) {
                assertTrue("$moves: cover's top", picture.near(x, (top + 2).roundToInt(), Cover))
                assertTrue("$moves: over the cover", picture.near(x, (top - 3).roundToInt(), Back))
                assertTrue("$moves: cover's start", picture.near((left + 2).roundToInt(), row, Cover))
                assertTrue("$moves: before the cover", picture.near((left - 3).roundToInt(), row, Back))
            }
        }
    }

    private fun Bitmap.near(x: Int, y: Int, color: Color): Boolean {
        val here = getPixel(x.coerceIn(0, width - 1), y.coerceIn(0, height - 1))
        val there = color.toArgb()
        return listOf(16, 8, 0).all { abs(((here shr it) and 0xFF) - ((there shr it) and 0xFF)) < 24 }
    }

    private companion object {
        val Back = Color.Blue
        val Ground = Color.White
        val Cover = Color.Red
        val Mark = Color.Green
        val MarkDrop = 24.dp
        const val ListTop = 1
    }
}
