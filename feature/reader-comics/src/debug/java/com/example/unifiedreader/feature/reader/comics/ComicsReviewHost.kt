package com.example.unifiedreader.feature.reader.comics

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode

/** Mount the internal reader controls with an instrumented source, independent of the archive decoder. */
@Composable
fun ComicsReviewHost(item: ReadableItem, source: ComicPageSource) {
    val pages = remember(source, item) { source.getPages(item) }
    var mode by remember { mutableStateOf(ComicReaderMode.Paged) }
    var direction by remember { mutableStateOf(ComicReadingDirection.LTR) }
    var fit by remember { mutableStateOf(ComicPageFitMode.FitPage) }
    var spread by remember { mutableStateOf(ComicSpreadMode.Auto) }
    var turn by remember { mutableStateOf(PageTurnStyle.Slide) }
    var numbers by remember { mutableStateOf(true) }
    var current by remember { mutableStateOf(pages.size / 4) }
    ComicsReaderChrome(
        item = item, pages = pages, currentPage = current, currentPageIndexes = setOf(current),
        progress = (current + 1f) / pages.size, readerMode = mode, readingDirection = direction,
        pageFitMode = fit, spreadMode = spread, stripSpreadMode = spread,
        spreadPlanState = ComicSpreadPlanState(emptyMap()),
        pageTurnStyle = turn, pageNumbersVisible = numbers, pageSource = source, readerWorkCoordinator = null,
        stripLoadingEnabled = true, overlayVisible = true, onBack = {},
        onPageSelected = { current = it }, onProgressSelected = {},
        onReaderModeChanged = { mode = it }, onReadingDirectionChanged = { direction = it },
        onPageFitModeChanged = { fit = it }, onSpreadModeChanged = { spread = it },
        onPageTurnStyleChanged = { turn = it }, onPageNumbersVisibleChanged = { numbers = it },
    )
}
