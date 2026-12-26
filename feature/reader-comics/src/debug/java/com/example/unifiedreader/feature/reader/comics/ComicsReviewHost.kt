package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode

/** Mount the same controls and spread plan without an archive decoder. */
@Composable
fun ComicsReviewHost(item: ReadableItem, source: ComicPageSource, modifier: Modifier = Modifier) {
    val pages = remember(source, item) { source.getPages(item) }
    val state = rememberComicsReaderState(item.id, pages.size, initialPage = pages.size / 4)
    var numbers by rememberSaveable(item.id) { mutableStateOf(true) }
    var panel by rememberSaveable(item.id) { mutableStateOf(ReaderPanelKind.None) }
    BoxWithConstraints(modifier) {
        val paired = state.readerMode == ComicReaderMode.Paged &&
            shouldUseDoublePageSpreads(state.spreadMode, maxWidth.value, maxHeight.value, pages.size)
        val spreads = remember(pages, state.readingDirection, paired) {
            buildComicPageSpreads(pages, state.readingDirection, paired, emptyMap())
        }
        ComicsReaderChrome(
            item = item,
            pages = pages,
            spreads = spreads,
            position = spreads.comicDockPosition(spreads.resumeSpreadIndex(state), pages.size),
            state = state,
            pageSource = source,
            readerWorkCoordinator = null,
            stripLoadingEnabled = true,
            pageNumbersVisible = numbers,
            panel = panel,
            onPanelChanged = { panel = it },
            onPageNumbersVisibleChanged = { numbers = it },
            onBack = {},
            onFinish = {},
            onDockHeightChanged = {},
        )
    }
}
