package com.example.unifiedreader.ui.components

import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Path
import androidx.compose.ui.geometry.Size

/** Each panel has its own reusable homography. Its local origin is always the spine. */
internal class BookPanelProjection(private val panel: BookPanel, size: Size) {
    private val width = size.width
    private val height = size.height
    private val source = floatArrayOf(0f, 0f, width, 0f, width, height, 0f, height)
    private val points = FloatArray(CornerCount * 2)
    private val matrix = Matrix()
    private val path = Path()

    fun begin(canvas: Canvas, frame: AppBookFilmFrame): Boolean {
        frame.project(panel, points)
        val screen = frame.geometry.screen
        val visible = points.anyXInside(screen) && points.anyYInside(screen)
        if (!visible || !matrix.setPolyToPoly(source, 0, points, 0, CornerCount)) return false
        canvas.save()
        canvas.concat(matrix)
        return true
    }

    fun clip(canvas: Canvas, frame: AppBookFilmFrame, extra: Float = 0f, margin: Float = 0f) {
        val radius = frame.corner * width / frame.width.coerceAtLeast(1f)
        path.rewind()
        path.addRoundRect(-extra - margin, -margin, width + margin, height + margin, radius, radius, Path.Direction.CW)
        canvas.clipPath(path)
    }

    private fun FloatArray.anyXInside(screen: Size) =
        minOf(minOf(this[0], this[2]), minOf(this[BottomRight], this[BottomLeft])) < screen.width &&
            maxOf(maxOf(this[0], this[2]), maxOf(this[BottomRight], this[BottomLeft])) > 0f

    private fun FloatArray.anyYInside(screen: Size) =
        minOf(minOf(this[1], this[TopRightY]), minOf(this[BottomRight + 1], this[BottomLeft + 1])) < screen.height &&
            maxOf(maxOf(this[1], this[TopRightY]), maxOf(this[BottomRight + 1], this[BottomLeft + 1])) > 0f
}

private const val BottomRight = 4
