package com.example.unifiedreader.feature.reader.pdf

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.IntSize
import com.example.unifiedreader.feature.reader.core.ReaderBarsOverDark
import com.example.unifiedreader.feature.reader.core.ReaderTapSide
import com.example.unifiedreader.feature.reader.core.ReaderZoomLayout
import com.example.unifiedreader.feature.reader.core.ReaderZoomViewportState
import com.example.unifiedreader.feature.reader.core.detectReaderZoomGestures
import com.example.unifiedreader.feature.reader.core.readerTapSide
import com.example.unifiedreader.feature.reader.core.readerZoomWindow
import com.example.unifiedreader.ui.components.AppCircularProgress
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest

private const val RenderDebounceMillis = 180L
private const val ZoomStep = 1.5f
private const val ZoomPercent = 100f

/** The map and the gestures need the same fitted page, including after a sharper render. */
internal class PdfPageZoom {
    val viewport = ReaderZoomViewportState(maximumScale = 5f)
    private var layout by mutableStateOf(ReaderZoomLayout.Empty)

    fun update(layout: ReaderZoomLayout) {
        this.layout = layout
        viewport.updateLayout(layout)
    }

    fun window() = readerZoomWindow(layout.viewportSize, layout.contentSize, viewport.scale, viewport.offset)
}

@Composable
internal fun PdfPageViewport(
    page: PdfPageRenderState,
    zoom: PdfPageZoom,
    session: PdfReaderSession,
    onToggleOverlay: () -> Unit,
    onRenderRequested: (Int, Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val scope = rememberCoroutineScope()
    val currentSession by rememberUpdatedState(session)
    val toggle by rememberUpdatedState(onToggleOverlay)
    var sizePx by remember { mutableStateOf(IntSize.Zero) }
    val ready = page as? PdfPageRenderState.Ready
    val image = ready?.bitmap
    val imageSize = if (image == null) IntSize.Zero else IntSize(image.width, image.height)
    val layout = remember(sizePx, imageSize) { pdfPageZoomLayout(sizePx, imageSize, contentPaddingPx = 0f) }
    val viewport = zoom.viewport
    DisposableEffect(zoom) { onDispose { viewport.stopAnimation() } }
    RequestSharperPage(ready?.pageIndex, zoom, layout, onRenderRequested)
    Box(
        modifier = modifier.background(UnifiedReaderThemeTokens.colors.readerCanvas).clipToBounds()
            .onSizeChanged { sizePx = it }
            .pointerInput(viewport) {
                detectTapGestures(
                    onTap = { tap ->
                        when (if (viewport.isZoomed) ReaderTapSide.Middle else readerTapSide(tap.x, size.width.toFloat())) {
                            ReaderTapSide.Left -> currentSession.previous()
                            ReaderTapSide.Right -> currentSession.next()
                            ReaderTapSide.Middle -> toggle()
                        }
                    },
                    onDoubleTap = { viewport.animateZoomToggle(scope, it) },
                )
            }
            .pdfZoomGestures(viewport, scope)
            .pdfZoomActions(viewport, scope, sizePx, onToggleOverlay),
        contentAlignment = Alignment.Center,
    ) {
        if (page is PdfPageRenderState.Ready) {
            // A full page is 14 MB, a zoomed one up to 47: free it as soon as the next one is on screen.
            DisposableEffect(page.bitmap) { onDispose { page.bitmap.recycle() } }
            Image(
                bitmap = page.bitmap.asImageBitmap(),
                contentDescription = page.contentDescription,
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxSize().graphicsLayer {
                    scaleX = viewport.scale
                    scaleY = viewport.scale
                    translationX = viewport.offset.x
                    translationY = viewport.offset.y
                },
            )
        } else {
            PdfStatus(page)
        }
    }
}

/** Wait for the pinch to settle before asking the renderer for a larger bitmap. */
@Composable
private fun RequestSharperPage(
    pageIndex: Int?,
    zoom: PdfPageZoom,
    layout: ReaderZoomLayout,
    onRenderRequested: (Int, Int) -> Unit,
) {
    val request by rememberUpdatedState(onRenderRequested)
    LaunchedEffect(zoom, layout, pageIndex) {
        zoom.update(layout)
        if (pageIndex == null || !layout.isReady) return@LaunchedEffect
        val edge = maxOf(layout.contentSize.width, layout.contentSize.height)
        snapshotFlow { zoom.viewport.scale }.collectLatest { scale ->
            delay(RenderDebounceMillis)
            request(pageIndex, pdfRenderLongEdgeBucket((edge * scale).roundToInt()))
        }
    }
}

private fun Modifier.pdfZoomGestures(viewport: ReaderZoomViewportState, scope: CoroutineScope) =
    pointerInput(viewport) {
        detectReaderZoomGestures(
            viewportCenter = { size.center },
            canPan = viewport::canPan,
            onPointerDown = viewport::stopAnimation,
            onTransformStart = {},
            onPan = viewport::onPan,
            onTransform = { centroid, pan, scale -> viewport.onGesture(centroid, scale, pan) },
            onTransformEnd = { velocity, _ -> viewport.launchFling(scope, velocity, this) },
        )
    }

private fun Modifier.pdfZoomActions(
    viewport: ReaderZoomViewportState,
    scope: CoroutineScope,
    size: IntSize,
    toggleOverlay: () -> Unit,
) = semantics(mergeDescendants = true) {
    role = Role.Button
    onClick(label = "Toggle reader controls") {
        toggleOverlay()
        true
    }
    stateDescription = "${(viewport.scale * ZoomPercent).roundToInt()}% zoom"
    customActions = listOf(
        CustomAccessibilityAction("Zoom in") {
            viewport.animateZoomBy(scope, ZoomStep, size.center)
            true
        },
        CustomAccessibilityAction("Zoom out") {
            viewport.animateZoomBy(scope, 1f / ZoomStep, size.center)
            true
        },
        CustomAccessibilityAction("Reset zoom") {
            viewport.animateReset(scope)
            true
        },
    )
}

private val IntSize.center: Offset
    get() = Offset(width / 2f, height / 2f)

/** Only the message and spinner need light ink. The controls keep the app palette. */
@Composable
private fun PdfStatus(page: PdfPageRenderState) {
    ReaderBarsOverDark {
        val ink = LocalLoopColors.current.onBackground
        if (page is PdfPageRenderState.Loading) {
            AppCircularProgress(color = ink)
        } else {
            Text(
                text = (page as? PdfPageRenderState.Error)?.message ?: "No PDF document available.",
                modifier = Modifier.padding(AppLayout.inset),
                style = MaterialTheme.typography.bodyLarge,
                color = ink,
            )
        }
    }
}

internal fun pdfPageZoomLayout(
    viewportSize: IntSize,
    imageSize: IntSize,
    contentPaddingPx: Float,
): ReaderZoomLayout {
    if (minOf(viewportSize.width, viewportSize.height) <= 0 || minOf(imageSize.width, imageSize.height) <= 0) {
        return ReaderZoomLayout.Empty
    }
    val availableWidth = (viewportSize.width - contentPaddingPx * 2f).coerceAtLeast(1f)
    val availableHeight = (viewportSize.height - contentPaddingPx * 2f).coerceAtLeast(1f)
    val baseScale = minOf(
        availableWidth / imageSize.width,
        availableHeight / imageSize.height,
    )
    return ReaderZoomLayout(
        viewportSize = viewportSize,
        contentSize = Size(
            width = imageSize.width * baseScale,
            height = imageSize.height * baseScale,
        ),
    )
}
