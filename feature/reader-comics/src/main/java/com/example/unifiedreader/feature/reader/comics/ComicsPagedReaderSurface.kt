package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.pager.PagerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTapTurner
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTarget
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

@Composable
internal fun ComicsPagedReaderSurface(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    spreads: List<ComicPageSpread>,
    pageSource: ComicPageSource,
    readerState: ComicsReaderState,
    loadedVisiblePageIndexes: Set<Int>,
    onVisiblePagesLoaded: (Collection<Int>) -> Unit,
    onToggleOverlay: () -> Unit,
    onNavigatePastEnd: () -> Unit,
) {
    var lastPrefetchedPageIndex by remember(item.id) { mutableStateOf<Int?>(null) }

    ComicPagerSession(item.id, spreads, pages.size, readerState) { pagerState, coroutineScope ->
        val curlTapTurner = remember { PageCurlTapTurner() }

        LaunchedEffect(pagerState.settledPage, spreads, item.id, loadedVisiblePageIndexes) {
            val settledSpread = spreads.getOrNull(pagerState.settledPage) ?: return@LaunchedEffect
            val settledPosition = settledSpread.settledReadingPosition(
                currentPage = readerState.currentPage,
                pageCount = pages.size,
            )
            if (settledPosition.pageIndex !in loadedVisiblePageIndexes ||
                lastPrefetchedPageIndex == settledPosition.pageIndex
            ) {
                return@LaunchedEffect
            }
            lastPrefetchedPageIndex = settledPosition.pageIndex
            pageSource.prefetchAround(
                item = item,
                settledPageIndex = settledPosition.pageIndex,
                pageCount = pages.size,
            )
        }

        val spreadPagerContent: @Composable (Boolean) -> Unit = {
            ComicSpreadPager(
                item = item,
                spreads = spreads,
                currentPage = readerState.currentPage,
                readingDirection = readerState.readingDirection,
                pageFitMode = readerState.pageFitMode,
                isZoomed = readerState.isCurrentPageZoomed,
                userScrollEnabled = it,
                pageSource = pageSource,
                pagerState = pagerState,
                onVisiblePagesLoaded = onVisiblePagesLoaded,
                onZoomStateChanged = readerState::onCurrentPageZoomChanged,
                onInteraction = {},
                onToggleOverlay = onToggleOverlay,
                onNavigatePrevious = { spreadIndex ->
                    if (spreadIndex > 0) {
                        coroutineScope.launch {
                            if (!curlTapTurner.turn(PageCurlTarget.Previous)) {
                                pagerState.animateScrollToPage(spreadIndex - 1)
                            }
                        }
                    }
                },
                onNavigateNext = { spreadIndex ->
                    if (spreadIndex < spreads.lastIndex) {
                        coroutineScope.launch {
                            if (!curlTapTurner.turn(PageCurlTarget.Next)) {
                                pagerState.animateScrollToPage(spreadIndex + 1)
                            }
                        }
                    } else {
                        onNavigatePastEnd()
                    }
                },
            )
        }
        if (shouldUseComicPageCurlPagerLayer(
                pageTurnStyle = readerState.pageTurnStyle,
                readerMode = readerState.readerMode,
            )
        ) {
            ComicPageCurlPagerBox(
                item = item,
                spreads = spreads,
                readerState = readerState,
                pageSource = pageSource,
                pagerState = pagerState,
                loadedVisiblePageIndexes = loadedVisiblePageIndexes,
                tapTurner = curlTapTurner,
                modifier = Modifier.fillMaxSize(),
                content = spreadPagerContent,
            )
        } else {
            spreadPagerContent(true)
        }
    }
}

// A spread index is meaningful only within one grouping. Dispose taps, drags and slide jobs
// together when that grouping changes. Metadata that leaves grouping intact can arrive mid-turn.
@Composable
internal fun ComicPagerSession(
    itemId: String,
    spreads: List<ComicPageSpread>,
    pageCount: Int,
    readerState: ComicsReaderState,
    content: @Composable (PagerState, CoroutineScope) -> Unit,
) {
    val grouping = remember(spreads) { spreads.map { it.pageIndexes } }
    key(itemId, readerState.readingDirection, grouping) {
        // Only ComicsReaderState survives recreation. A saved pager index could refer to another page.
        val target = spreads.resumeSpreadIndex(readerState)
        val pager = remember { PagerState(currentPage = target, pageCount = { grouping.size }) }
        LaunchedEffect(target) {
            if (pager.currentPage != target) pager.scrollToPage(target)
        }
        LaunchedEffect(pager.settledPage) {
            val spread = spreads.getOrNull(pager.settledPage) ?: return@LaunchedEffect
            val position = spread.settledReadingPosition(readerState.currentPage, pageCount)
            readerState.onPageSettled(position.pageIndex, position.resumeAnchorPage, position.segment)
        }
        content(pager, rememberCoroutineScope())
    }
}
