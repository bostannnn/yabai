package com.example.unifiedreader.feature.library

import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.withSaveLayer
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.ui.components.flightRamp

internal fun spreadListBounds(size: Size, edge: Float, direction: LayoutDirection): Rect =
    if (direction == LayoutDirection.Ltr) Rect(edge, 0f, size.width, size.height)
    else Rect(0f, 0f, size.width - edge, size.height)

internal fun spreadListAlpha(progress: Float) = flightRamp(progress, 0f, ClearOfPane)

/** Neighbours start under the sheet. Reveal just the part that crosses its edge. */
internal fun Modifier.spreadAtEdge(spread: LibrarySpread): Modifier = drawWithCache {
    val paint = Paint()
    val share by derivedStateOf { spreadListAlpha(spread.progress) }
    onDrawWithContent {
        val slide = spread.places.slide
        if (slide == null || share == 1f) {
            drawContent()
        } else {
            val list = spreadListBounds(size, slide.places.edge(slide.progress).toPx(), layoutDirection)
            clipRect(left = list.left, right = list.right, clipOp = ClipOp.Difference) {
                this@onDrawWithContent.drawContent()
            }
            if (share > 0f) clipRect(left = list.left, right = list.right) {
                paint.alpha = share
                drawContext.canvas.withSaveLayer(list, paint) { this@onDrawWithContent.drawContent() }
            }
        }
    }
}

private const val ClearOfPane = 0.16f
