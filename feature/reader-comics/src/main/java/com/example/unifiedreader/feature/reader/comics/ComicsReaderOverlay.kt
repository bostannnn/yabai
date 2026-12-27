package com.example.unifiedreader.feature.reader.comics

import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntSize
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ImmersiveReaderOverlay
import com.example.unifiedreader.feature.reader.core.ReaderOverlayState
import com.example.unifiedreader.feature.reader.core.ReaderPageNumber
import com.example.unifiedreader.feature.reader.core.ReaderPageNumberPills
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import com.example.unifiedreader.feature.reader.core.readerSettingsPreview
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.ui.components.LoopReaderDefaults

/** Settings moves the existing page layer. The surface keeps its constraints and its identity. */
@Composable
internal fun ComicsReaderOverlay(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    pagedSpreads: List<ComicPageSpread>,
    metadata: Map<String, ComicPageMetadata>,
    containerSize: IntSize,
    state: ComicsReaderState,
    overlayState: ReaderOverlayState,
    panel: ReaderPanelKind,
    onPanelChanged: (ReaderPanelKind) -> Unit,
    pageNumbersVisible: Boolean,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
    pageSource: ComicPageSource,
    readerWorkCoordinator: ReaderWorkCoordinator?,
    stripLoadingEnabled: Boolean,
    onBack: () -> Unit,
    onFinish: () -> Unit,
    content: @Composable () -> Unit,
) {
    val paged = state.readerMode == ComicReaderMode.Paged
    val position = remember(pagedSpreads, state.currentPage, state.resumeAnchorPage, state.resumeSegment, pages.size, paged) {
        if (paged) pagedSpreads.comicDockPosition(pagedSpreads.resumeSpreadIndex(state), pages.size)
        else ComicDockPosition(state.currentPage, setOf(state.currentPage), pages.size)
    }
    // A wide page or the cover can occupy a whole spread alone.
    SideEffect {
        state.openingPages = if (containerSize.width > containerSize.height && position.indexes.size == 2) 2 else 1
    }
    var dockHeight by remember(item.id) { mutableStateOf(LoopReaderDefaults.barHeight) }
    val pill = remember(state) { MutableTransitionState(false) }
    val zoomed = paged && state.isCurrentPageZoomed && state.activeViewport != null
    pill.targetState = zoomed && panel == ReaderPanelKind.None
    val numbers = pageNumbersVisible && !pill.targetState && !pill.currentState
    ImmersiveReaderOverlay(
        overlayState = overlayState,
        autoHideDelayMillis = 0L,
        pageIndicator = {
            if (numbers) ComicPageIndicator(state, pagedSpreads.getOrNull(position.spreadIndex), pages.size, containerSize)
        },
        sheet = {
            ComicZoomPill(pill, state.activeViewport, position.positionLabel, overlayState.isVisible, dockHeight)
        },
        content = {
            // Scroll always fills the screen, so its preview keeps the screen's shape. Derived, or a pinch would recompose it.
            val share by remember(state, paged) {
                derivedStateOf { state.activeViewport?.takeIf { paged }?.pageShare() ?: Size(1f, 1f) }
            }
            Box(Modifier.fillMaxSize().readerSettingsPreview(panel == ReaderPanelKind.Settings, share)) { content() }
        },
        overlay = {
            val spreads = if (paged) pagedSpreads else rememberScrollPreviews(pages, metadata, state.readingDirection)
            ComicsReaderChrome(
                item, pages, spreads, position, state,
                pageSource = pageSource,
                readerWorkCoordinator = readerWorkCoordinator,
                stripLoadingEnabled = stripLoadingEnabled,
                pageNumbersVisible = pageNumbersVisible,
                panel = panel,
                onPanelChanged = onPanelChanged,
                onPageNumbersVisibleChanged = onPageNumbersVisibleChanged,
                onBack = onBack,
                onFinish = onFinish,
                onDockHeightChanged = { dockHeight = it },
            )
        },
    )
}

/** Scroll only needs the single-page plan while the dock is on screen. */
@Composable
private fun rememberScrollPreviews(
    pages: List<ComicPageSpec>,
    metadata: Map<String, ComicPageMetadata>,
    direction: ComicReadingDirection,
): List<ComicPageSpread> = remember(pages, metadata, direction) {
    buildComicPageSpreads(pages, direction, false, metadata)
}

@Composable
private fun BoxScope.ComicPageIndicator(
    state: ComicsReaderState,
    spread: ComicPageSpread?,
    pageCount: Int,
    containerSize: IntSize,
) {
    ReaderPageNumberPills(
        numbers = spread?.pageNumbers(pageCount, containerSize, state.pageFitMode)
            ?: listOf(ReaderPageNumber(comicPageNumberLabel(state.currentPage, pageCount))),
    )
}
