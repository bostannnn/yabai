package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Immutable
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntSize

/** The visible part of a page in page coordinates, from zero to one on each axis. */
@Immutable
data class ReaderZoomWindow(
    val pageAspect: Float,
    val left: Float,
    val top: Float,
    val right: Float,
    val bottom: Float,
)

/** Undo the centred scale and the pan in viewport pixels used by [ReaderZoomViewportState]. */
fun readerZoomWindow(viewportSize: IntSize, contentSize: Size, scale: Float, offset: Offset): ReaderZoomWindow {
    val layout = ReaderZoomLayout(viewportSize, contentSize)
    if (!layout.isReady || scale <= 0f) return ReaderZoomWindow(1f, 0f, 0f, 1f, 1f)
    val width = contentSize.width * scale
    val height = contentSize.height * scale
    val x = (width - viewportSize.width) / 2f - offset.x
    val y = (height - viewportSize.height) / 2f - offset.y
    return ReaderZoomWindow(
        pageAspect = contentSize.width / contentSize.height,
        left = (x / width).coerceIn(0f, 1f),
        top = (y / height).coerceIn(0f, 1f),
        right = ((x + viewportSize.width) / width).coerceIn(0f, 1f),
        bottom = ((y + viewportSize.height) / height).coerceIn(0f, 1f),
    )
}
