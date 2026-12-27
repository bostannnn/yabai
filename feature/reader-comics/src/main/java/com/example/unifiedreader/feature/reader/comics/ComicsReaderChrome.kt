package com.example.unifiedreader.feature.reader.comics

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderBarsOverDark
import com.example.unifiedreader.feature.reader.core.ReaderControlIcon
import com.example.unifiedreader.feature.reader.core.ReaderControlsFrame
import com.example.unifiedreader.feature.reader.core.ReaderDockFinish
import com.example.unifiedreader.feature.reader.core.ReaderDockSeek
import com.example.unifiedreader.feature.reader.core.ReaderHeader
import com.example.unifiedreader.feature.reader.core.ReaderLoopDock
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import com.example.unifiedreader.feature.reader.core.readerPagePosition
import com.example.unifiedreader.feature.reader.core.readerSeekPage
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Keep the dark glass over the comic and the open panels in the app's own theme. */
@Composable
internal fun ComicsReaderChrome(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    spreads: List<ComicPageSpread>,
    position: ComicDockPosition,
    state: ComicsReaderState,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
    stripLoadingEnabled: Boolean,
    pageNumbersVisible: Boolean,
    panel: ReaderPanelKind,
    onPanelChanged: (ReaderPanelKind) -> Unit,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
    onBack: () -> Unit,
    onFinish: () -> Unit,
    onDockHeightChanged: (Dp) -> Unit,
) {
    val titles = remember(item) { comicReaderTitles(item) }
    val rtl = state.readingDirection == ComicReadingDirection.RTL
    val dismiss = { onPanelChanged(ReaderPanelKind.None) }
    val goToPage = { page: Int -> state.goToComicPage(page, spreads, pages.size) }
    ReaderControlsFrame(
        panel = panel,
        onDismissPanel = dismiss,
        header = { ComicHeader(titles, onBack) { onPanelChanged(ReaderPanelKind.Settings) } },
        dock = {
            ReaderBarsOverDark {
                ComicDock(
                    position = position,
                    spreads = spreads,
                    pagesOpen = panel == ReaderPanelKind.Pages,
                    sliderRtl = comicProgressBarDirection(state.readerMode, state.readingDirection) == ComicReadingDirection.RTL,
                    onPages = { onPanelChanged(ReaderPanelKind.Pages) },
                    onPageSelected = goToPage,
                    onFinish = onFinish.takeIf { position.atEnd },
                    onDockHeightChanged = onDockHeightChanged,
                ) { selected ->
                    ComicPagePreviewStrip(
                        item, pages, spreads,
                        currentPage = state.currentPage,
                        selectedIndex = selected,
                        rightToLeft = rtl,
                        pageSource = pageSource,
                        readerWorkCoordinator = readerWorkCoordinator,
                        previewLoadingEnabled = stripLoadingEnabled,
                        onPageSelected = goToPage,
                    )
                }
            }
        },
    ) { slot ->
        ComicPagesPanel(
            item, pages, position,
            rightToLeft = rtl,
            pageSource = pageSource,
            readerWorkCoordinator = readerWorkCoordinator,
            isOpen = panel == ReaderPanelKind.Pages,
            slot = slot,
            onDismissRequest = dismiss,
            onPageSelected = goToPage,
        )
        ComicsReaderPreferencesSheet(
            isOpen = panel == ReaderPanelKind.Settings,
            slot = slot,
            state = state,
            pageNumbersVisible = pageNumbersVisible,
            onPageNumbersVisibleChanged = onPageNumbersVisibleChanged,
        )
    }
}

@Composable
private fun ComicHeader(titles: ComicReaderTitles, onBack: () -> Unit, onSettings: () -> Unit) {
    ReaderBarsOverDark {
        ReaderHeader(titles.title, titles.subtitle, onBack) {
            ReaderControlIcon(LoopIcons.RefineY, "Reading settings", onSettings, tint = LocalLoopColors.current.action)
        }
    }
}

/** Scrubbing moves the labels and strip. Only a release can move the page or reveal Finish. */
@Composable
private fun ComicDock(
    position: ComicDockPosition,
    spreads: List<ComicPageSpread>,
    pagesOpen: Boolean,
    sliderRtl: Boolean,
    onPages: () -> Unit,
    onPageSelected: (Int) -> Unit,
    onFinish: (() -> Unit)?,
    onDockHeightChanged: (Dp) -> Unit,
    strip: @Composable (Int) -> Unit,
) {
    var preview by remember { mutableStateOf<Float?>(null) }
    val count = position.pageCount
    val target = preview?.let { readerSeekPage(it, count) }
    val shown = remember(target, position, spreads) {
        if (target == null) position else spreads.comicDockPosition(spreads.indexOfPage(target), count)
    }
    val density = LocalDensity.current
    ReaderLoopDock(
        modifier = Modifier.onSizeChanged { onDockHeightChanged(with(density) { it.height.toDp() }) },
        strip = { strip(shown.spreadIndex) },
        stripVisible = !pagesOpen && currentAppWindowHeight() != AppWindowHeight.Compact,
    ) {
        ReaderControlIcon(LoopIcons.Grid, "Pages", onPages)
        ReaderDockSeek(
            percentLabel = shown.percentLabel,
            positionLabel = shown.positionLabel,
            position = preview ?: position.position,
            isRightToLeft = sliderRtl,
            onPreview = { preview = it },
            onSeek = { onPageSelected(readerSeekPage(it, count)) },
            pageCount = spreads.size,
            accessibilityPosition = readerPagePosition(position.spreadIndex, spreads.size),
            onAccessibilitySeek = { onPageSelected(spreads.accessiblePage(it, position.spreadIndex)) },
        )
        ReaderDockFinish(onFinish)
    }
}

internal fun ComicsReaderState.goToComicPage(page: Int, spreads: List<ComicPageSpread>, pageCount: Int) {
    when (readerMode) {
        ComicReaderMode.Paged -> {
            // Reselecting the current spread won't trigger a new pager settle.
            val spread = spreads.getOrNull(spreads.indexOfPage(page)) ?: return
            val position = spread.settledReadingPosition(page, pageCount)
            onPageSettled(position.pageIndex, position.resumeAnchorPage, position.segment)
        }
        ComicReaderMode.VerticalScroll -> onContinuousPositionSettled(pageIndex = page, offsetRatio = 0f)
    }
}
