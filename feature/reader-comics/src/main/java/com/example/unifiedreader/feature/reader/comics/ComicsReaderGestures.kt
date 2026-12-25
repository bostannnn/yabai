package com.example.unifiedreader.feature.reader.comics

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollDispatcher
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.IntSize
import com.example.unifiedreader.feature.reader.core.ReaderTapZoneMaxWidth
import com.example.unifiedreader.feature.reader.core.detectReaderZoomGestures
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope

internal fun Modifier.comicGestureModifier(
    gestureKey: String,
    containerSize: IntSize,
    imageSize: IntSize,
    viewportState: ComicPageViewportState,
    readingDirection: ComicReadingDirection,
    pageFitMode: ComicPageFitMode,
    animationScope: CoroutineScope,
    nestedScrollDispatcher: NestedScrollDispatcher,
    onInteraction: () -> Unit,
    onToggleOverlay: () -> Unit,
    onNavigatePrevious: () -> Unit,
    onNavigateNext: () -> Unit,
): Modifier = fillMaxSize()
    .clipToBounds()
    .nestedScroll(ReaderZoomNestedScrollConnection, nestedScrollDispatcher)
    .noTapAfterMoving()
    .pointerInput(gestureKey, containerSize, imageSize, readingDirection, pageFitMode) {
        detectTapGestures(
            onTap = { tapOffset ->
                if (containerSize.width == 0) {
                    return@detectTapGestures
                }
                when (
                    resolveReaderTapAction(
                        tapX = tapOffset.x,
                        containerWidth = containerSize.width.toFloat(),
                        maxZoneWidth = ReaderTapZoneMaxWidth.toPx(),
                        readingDirection = readingDirection,
                        isZoomed = viewportState.isZoomed,
                    )
                ) {
                    ReaderTapAction.Previous -> {
                        onInteraction()
                        onNavigatePrevious()
                    }
                    ReaderTapAction.Next -> {
                        onInteraction()
                        onNavigateNext()
                    }
                    ReaderTapAction.ToggleOverlay -> {
                        onToggleOverlay()
                    }
                }
            },
            onDoubleTap = { tapOffset ->
                onInteraction()
                viewportState.animateZoomToggle(
                    coroutineScope = animationScope,
                    focalPoint = tapOffset,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
            },
        )
    }
    .pointerInput(gestureKey, containerSize, imageSize, pageFitMode) {
        detectReaderZoomGestures(
            viewportCenter = { containerSize.center },
            canPan = { panIntent ->
                viewportState.canPan(
                    panIntent = panIntent,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
            },
            onPointerDown = viewportState::stopAnimation,
            onTransformStart = onInteraction,
            onPan = { panChange ->
                viewportState.onPan(
                    panChange = panChange,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
            },
            onTransform = { centroid, panChange, zoomChange ->
                viewportState.onGesture(
                    centroid = centroid,
                    zoomChange = zoomChange,
                    panChange = panChange,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
            },
            onTransformEnd = { flingVelocity, _ ->
                viewportState.launchFling(
                    coroutineScope = animationScope,
                    initialVelocity = flingVelocity,
                    density = this,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
            },
        )
    }
    .semantics {
        stateDescription = "${(viewportState.scale * 100f).roundToInt()}% zoom"
        customActions = listOf(
            CustomAccessibilityAction(label = "Zoom in") {
                viewportState.animateZoomBy(
                    coroutineScope = animationScope,
                    zoomFactor = 1.5f,
                    focalPoint = containerSize.center,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
                true
            },
            CustomAccessibilityAction(label = "Zoom out") {
                viewportState.animateZoomBy(
                    coroutineScope = animationScope,
                    zoomFactor = 1f / 1.5f,
                    focalPoint = containerSize.center,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
                true
            },
            CustomAccessibilityAction(label = "Reset zoom") {
                viewportState.animateReset(
                    coroutineScope = animationScope,
                    containerSize = containerSize,
                    imageSize = imageSize,
                    fitMode = pageFitMode,
                )
                true
            },
        )
    }
    .graphicsLayer {
        scaleX = viewportState.scale
        scaleY = viewportState.scale
        translationX = viewportState.offset.x
        translationY = viewportState.offset.y
    }

/**
 * A swipe that nothing takes (back from the first page in Curl, or up and down) would count as a tap
 * where the finger lifts. The tap detector gives up once a move is consumed; the final pass keeps the
 * move free for everything that reads it before.
 */
private fun Modifier.noTapAfterMoving(): Modifier = pointerInput(Unit) {
    awaitEachGesture {
        val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Final)
        do {
            val event = awaitPointerEvent(PointerEventPass.Final)
            val moved = event.changes.any { change ->
                change.id == down.id && (change.position - down.position).getDistance() > viewConfiguration.touchSlop
            }
            if (moved) event.changes.forEach { it.consume() }
        } while (event.changes.any { it.pressed })
    }
}

private val IntSize.center: Offset
    get() = Offset(width / 2f, height / 2f)

private object ReaderZoomNestedScrollConnection : NestedScrollConnection
