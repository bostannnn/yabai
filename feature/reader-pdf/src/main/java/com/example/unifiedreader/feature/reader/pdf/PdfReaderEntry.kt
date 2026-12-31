package com.example.unifiedreader.feature.reader.pdf

import android.net.Uri
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.primaryAuthor
import com.example.unifiedreader.feature.reader.core.ImmersiveReaderOverlay
import com.example.unifiedreader.feature.reader.core.ReaderPageNumber
import com.example.unifiedreader.feature.reader.core.ReaderPageNumberPills
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderPanelKind
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.ReaderZoomOverlay
import com.example.unifiedreader.feature.reader.core.ReaderZoomPill
import com.example.unifiedreader.feature.reader.core.ReportReaderOpening
import com.example.unifiedreader.feature.reader.core.readerCanvasColors
import com.example.unifiedreader.feature.reader.core.rememberReaderActiveSessionTracker
import com.example.unifiedreader.feature.reader.core.rememberReaderDocument
import com.example.unifiedreader.feature.reader.core.rememberReaderOverlayState
import com.example.unifiedreader.feature.reader.preferences.InMemoryReaderPageNumberPreferencesStore
import com.example.unifiedreader.feature.reader.preferences.ReaderPageNumberPreferencesStore
import com.example.unifiedreader.journal.JournalReadingSessionRecorder
import com.example.unifiedreader.ui.components.AppScreenBackHandler
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader

@Composable
fun PdfReaderScreen(
    item: ReadableItem,
    documentUri: Uri? = null,
    documentUriProvider: (suspend (ReadableItem) -> Uri?)? = null,
    sessionStore: ReaderSessionStore? = null,
    journalReadingSessionRecorder: JournalReadingSessionRecorder? = null,
    pageNumberPreferences: ReaderPageNumberPreferencesStore = remember { InMemoryReaderPageNumberPreferencesStore() },
    openMode: ReaderOpenMode = ReaderOpenMode.Default,
    onBack: () -> Unit = {},
    onCompletionRequested: () -> Unit = {},
) {
    // Keep the journal scope alive while the next book replaces this one.
    val tracker = rememberReaderActiveSessionTracker(item, journalReadingSessionRecorder, rememberCoroutineScope())
    key(item.id) {
        var openAttempt by remember { mutableIntStateOf(0) }
        val document by rememberReaderDocument(item, documentUri, documentUriProvider, openAttempt)
        val info by rememberPdfDocumentInfo(item, document)
        val session = rememberPdfReaderSession(
            item = item,
            pageCount = (info as? PdfDocumentInfoState.Ready)?.pageCount ?: 0,
            openMode = openMode,
            store = sessionStore,
            tracker = tracker,
            onBack = onBack,
            onCompletionRequested = onCompletionRequested,
        )
        var longEdge by remember(document.cacheKey, session.pageIndex) { mutableIntStateOf(PDF_RENDER_LONG_EDGE_PX) }
        val page by rememberPdfPage(document, info, session.pageIndex, longEdge)
        var firstPageShown by remember(document.cacheKey) { mutableStateOf(false) }
        LaunchedEffect(page) {
            if (page is PdfPageRenderState.Ready) firstPageShown = true
        }
        ReportReaderOpening(
            status = pdfOpenStatus(info, document, page, firstPageShown, item),
            colors = readerCanvasColors(),
            isFirstPage = session.pageIndex == 0,
            retry = { openAttempt++ },
        )
        val thumbnails = rememberPdfPageThumbnails(document)
        // The render key identifies the page, not its resolution.
        val zoom = remember(document.cacheKey, page.cacheKey) { PdfPageZoom() }
        val numbers by pageNumberPreferences.isVisibleFlow.collectAsStateWithLifecycle()
        PdfReaderContent(item, session, page, zoom, thumbnails, numbers) { index, requested ->
            if (index == session.pageIndex && requested > longEdge) longEdge = requested
        }
    }
}

@Composable
private fun PdfReaderContent(
    item: ReadableItem,
    session: PdfReaderSession,
    page: PdfPageRenderState,
    zoom: PdfPageZoom,
    thumbnails: PdfPageThumbnails,
    showNumbers: Boolean,
    onRenderRequested: (Int, Int) -> Unit,
) {
    val bars = rememberReaderOverlayState("pdf-overlay-${item.id}")
    var panel by rememberSaveable(item.id) { mutableStateOf(ReaderPanelKind.None) }
    LaunchedEffect(bars.isVisible) {
        if (!bars.isVisible) panel = ReaderPanelKind.None
    }
    AppScreenBackHandler(enabled = panel != ReaderPanelKind.None) { panel = ReaderPanelKind.None }
    var dockHeight by remember { mutableStateOf(Reader.barHeight) }
    val zoomed by remember(zoom) { derivedStateOf { zoom.viewport.isZoomed } }
    val pill = remember { MutableTransitionState(false) }
    pill.targetState = zoomed && panel == ReaderPanelKind.None
    val showFolio = showNumbers && session.pageCount > 0
    val label = "${session.pageIndex + 1} / ${session.pageCount}"
    ImmersiveReaderOverlay(
        overlayState = bars,
        autoHideDelayMillis = 0L,
        pageIndicator = if (showFolio && !zoomed && pill.isIdle) {
            { ReaderPageNumberPills(listOf(ReaderPageNumber(label))) }
        } else {
            null
        },
        sheet = {
            PdfZoomPill(pill, zoom, label, if (bars.isVisible) dockHeight else null)
        },
        content = {
            PdfPageViewport(
                page = page,
                zoom = zoom,
                session = session,
                onToggleOverlay = bars::toggle,
                onRenderRequested = onRenderRequested,
                modifier = Modifier.fillMaxSize(),
            )
        },
        overlay = {
            PdfReaderChrome(
                title = item.title,
                author = item.bookMetadata?.primaryAuthor(),
                session = session,
                thumbnails = thumbnails,
                panel = panel,
                onPanelChange = { panel = it },
                onDockHeight = { dockHeight = it },
            )
        },
    )
}

/** Use the measured dock height so the pill clears both thumbnail sizes and the row alone. */
@Composable
private fun BoxScope.PdfZoomPill(
    visibility: MutableTransitionState<Boolean>,
    zoom: PdfPageZoom,
    label: String,
    dockHeight: Dp?,
) {
    val scope = rememberCoroutineScope()
    ReaderZoomOverlay(
        visibleState = visibility,
        dockHeight = dockHeight,
        roundRiseToPixels = true,
        riseLabel = "pdfZoomRise",
    ) {
        ReaderZoomPill(
            positionLabel = label,
            viewport = zoom::window,
            onWholePage = { zoom.viewport.animateReset(scope) },
        )
    }
}
