package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.pager.PagerState
import androidx.compose.runtime.AbstractApplier
import androidx.compose.runtime.Composition
import androidx.compose.runtime.Recomposer
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTapTurner
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTarget
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class ComicPagerSessionTest {
    @Test
    fun `regrouping cancels queued turns and starts on the exact page in either direction`() = runTest {
        val pages = List(8) { ComicPageSpec("p$it", it, "Page $it") }
        for (direction in ComicReadingDirection.entries) {
            val state = ComicsReaderState(
                4, pages.size, ComicReaderMode.Paged, direction, ComicPageFitMode.FitPage, ComicSpreadMode.Auto,
                initialSplitWidePages = false, initialResumeAnchorPage = 3,
                initialResumeSegment = null, initialResumeScrollOffsetRatio = null,
            )
            val recomposer = Recomposer(coroutineContext)
            val composition = Composition(object : AbstractApplier<Unit>(Unit) {
                override fun insertBottomUp(index: Int, instance: Unit) = Unit
                override fun insertTopDown(index: Int, instance: Unit) = Unit
                override fun move(from: Int, to: Int, count: Int) = Unit
                override fun remove(index: Int, count: Int) = Unit
                override fun onClear() = Unit
            }, recomposer)
            lateinit var pager: PagerState
            lateinit var scope: CoroutineScope
            fun show(double: Boolean, metadata: Map<String, ComicPageMetadata> = emptyMap()) {
                val spreads = buildComicPageSpreads(pages, direction, double, metadata)
                composition.setContent {
                    ComicPagerSession("book", spreads, pages.size, state) { current, turns ->
                        pager = current
                        scope = turns
                    }
                }
                runCurrent()
            }
            try {
                show(true)
                val original = pager
                assertEquals(2, original.currentPage)
                val prepared = CompletableDeferred<Unit>()
                val turner = PageCurlTapTurner()
                turner.turnHandler = {
                    prepared.await()
                    state.onPageSettled(5)
                    true
                }
                val turns = List(2) { scope.launch { turner.turn(PageCurlTarget.Next) } }
                runCurrent()
                assertTrue(turner.isBusy)
                show(true, mapOf("p4" to ComicPageMetadata(100, 200)))
                assertSame(original, pager)
                show(false)
                prepared.complete(Unit)
                runCurrent()
                assertTrue(turns.all { it.isCancelled })
                assertEquals(4, pager.settledPage)
                assertEquals(4, state.currentPage)
                assertEquals(4, state.resumeAnchorPage)
            } finally {
                composition.dispose()
                recomposer.cancel()
            }
        }
    }
}
