package com.example.unifiedreader.ui.components

import android.graphics.Canvas
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.drawText

internal class BookFilmDrawing(
    val geometry: BookGeometry,
    private val book: AppBookFilmBook,
    private val title: TextLayoutResult?,
    private val author: TextLayoutResult?,
) {
    private val frame = AppBookFilmFrame(geometry)
    private val held = geometry.held.size
    private val paper = BookPaper(held, book, geometry.density)
    private val panels = Array(BookPanel.entries.size) { BookPanelProjection(BookPanel.entries[it], held) }
    private val leaves = arrayOf(BookPanel.Title, BookPanel.Chapter, BookPanel.Last)
    private val base = arrayOf(BookPanel.Shadow, BookPanel.Board, BookPanel.ForeEdge, BookPanel.Foot)
    private val titleTop = (held.height - (title?.size?.height ?: 0) - (author?.size?.height ?: 0)) / 2
    private val bylineTop = titleTop + (title?.size?.height ?: 0) + BylineSpace * geometry.density
    private val titlePosition = Offset((held.width - (title?.size?.width ?: 0)) / 2, titleTop)
    private val bylinePosition = Offset((held.width - (author?.size?.width ?: 0)) / 2, bylineTop)

    fun draw(scope: ContentDrawScope, film: AppBookFilm, offset: Offset) = with(scope) {
        frame.isFirstPage = book.thin && film.isFirstPage
        frame.at(film.progress, film.from, offset)
        val canvas = drawContext.canvas.nativeCanvas
        drawRect(book.tones.night, alpha = frame.dim)
        if (frame.paper > 0f) drawRect(book.paper.page, alpha = frame.paper)
        for (panel in base) {
            if (panel != BookPanel.Shadow && geometry.thin) continue
            if (panels[panel.ordinal].begin(canvas, frame)) {
                paper.base(canvas, panel, frame)
                canvas.restore()
            }
        }
        val both = geometry.spread && if (geometry.thin) frame.open == 1f else frame.leaves.last() >= LeafTurn
        sheet(scope, canvas, both)
        if (!both) turns(scope, canvas)
    }

    /** A tap beside the closing book is meant for the shelf, not for this book. */
    fun isCaught(tap: Offset, film: AppBookFilm, offset: Offset): Boolean =
        film.isClosing && frame.at(film.progress, film.from, offset).holds(tap)

    private fun sheet(scope: ContentDrawScope, canvas: Canvas, both: Boolean) {
        val panel = panels[BookPanel.Sheet.ordinal]
        if (!panel.begin(canvas, frame)) return
        val extra = if (both) held.width else 0f
        val margin = maxOf(held.width, held.height) * bookRamp(frame.read, ClipStart, 1f) * ClipReach
        panel.clip(canvas, frame, extra, margin)
        paper.fill(canvas, left = -extra)
        canvas.save()
        face(canvas)
        val page = geometry.page
        canvas.scale(held.width / page.width, held.height / page.height)
        canvas.translate(-page.left, -page.top)
        scope.drawContent()
        canvas.restore()
        paper.shadeSheet(canvas, frame.shade)
        if (both) {
            canvas.clipRect(-extra, 0f, 0f, held.height)
            val start = if (geometry.thin) ThinReveal else SpreadReveal
            paper.fill(canvas, alpha = 1f - bookRamp(frame.read, start, 1f), left = -extra)
        }
        canvas.restore()
    }

    private fun turns(scope: ContentDrawScope, canvas: Canvas) {
        // Flat backs stack in reading order. Standing fronts cover one another in reverse order.
        if (!frame.showsFront(BookPanel.Jacket)) leaf(scope, canvas, BookPanel.Jacket, frame.jacket, false)
        val angles = frame.leaves
        for (i in angles.indices) if (!frame.showsFront(leaves[i])) leaf(scope, canvas, leaves[i], angles[i], false)
        for (i in angles.lastIndex downTo 0) {
            val uncovered = i == 0 || angles[i - 1] > 0f
            if (uncovered && frame.showsFront(leaves[i])) leaf(scope, canvas, leaves[i], angles[i], true)
        }
    }

    private fun leaf(scope: ContentDrawScope, canvas: Canvas, panel: BookPanel, angle: Float, front: Boolean) {
        if (angle > HiddenAngle && frame.read > ClipStart) return
        val projection = panels[panel.ordinal]
        if (!projection.begin(canvas, frame)) return
        projection.clip(canvas, frame)
        paper.leaf(canvas, angle, front, panel == BookPanel.Jacket && !book.thin)
        if (front) print(scope, canvas, panel)
        canvas.restore()
    }

    private fun print(scope: ContentDrawScope, canvas: Canvas, panel: BookPanel) {
        face(canvas)
        if (panel == BookPanel.Title) {
            title?.let { scope.drawText(it, topLeft = titlePosition) }
            author?.let { scope.drawText(it, topLeft = bylinePosition) }
        } else if (panel == BookPanel.Chapter) {
            paper.chapter(canvas)
        }
    }

    fun front(scope: ContentDrawScope, film: AppBookFilm, offset: Offset) = with(scope) {
        frame.isFirstPage = book.thin && film.isFirstPage
        frame.at(film.progress, film.from, offset)
        val canvas = drawContext.canvas.nativeCanvas
        val picture = film.place?.picture
        val seen = frame.cover > 0f && frame.showsFront(BookPanel.Jacket)
        val panel = panels[BookPanel.Jacket.ordinal]
        if (seen && panel.begin(canvas, frame)) {
            panel.clip(canvas, frame)
            if (frame.cover < 1f) canvas.saveLayerAlpha(0f, 0f, held.width, held.height, (Opaque * frame.cover).toInt())
            face(canvas)
            if (picture != null && picture.size.width > 0 && picture.size.height > 0) {
                canvas.save()
                canvas.scale(held.width / picture.size.width, held.height / picture.size.height)
                drawLayer(picture)
                canvas.restore()
            }
            canvas.scale(held.width / size.width, held.height / size.height)
            drawContent()
            if (frame.cover < 1f) canvas.restore()
            canvas.restore()
        } else if (picture != null) {
            // Android forgets the drawing of a layer that no frame shows, and the cover is recorded long before it is seen.
            clipRect(0f, 0f, 0f, 0f) { drawLayer(picture) }
        }
    }

    private fun face(canvas: Canvas) {
        if (geometry.rightToLeft) {
            canvas.translate(held.width, 0f)
            canvas.scale(-1f, 1f)
        }
    }
}

private const val Opaque = 255
private const val BylineSpace = 12f
private const val ClipStart = 0.9f
private const val ClipReach = 4f
private const val HiddenAngle = 176f
private const val ThinReveal = 0.05f
private const val SpreadReveal = 0.65f
