package com.example.unifiedreader.ui.components

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.toArgb

/** Paints and colour stops live as long as the paper size and palette. */
internal class BookPaper(size: Size, book: AppBookFilmBook, density: Float) {
    private val w = size.width
    private val h = size.height
    private val page = book.paper.page.toArgb()
    // Shadows don't show on black. Leaves of dark paper are a little lighter than the page they turn away from.
    private val leaf = book.paper.run { if (page.luminance() < DarkPaper) lerp(page, text, LeafLight).toArgb() else page.toArgb() }
    private val deep = book.tones.deep.toArgb()
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val frontShade = gradient(FrontEnd)
    private val backShade = gradient(BackEnd)
    private val sheet = LinearGradient(
        0f, 0f, w, 0f, intArrayOf(Spine, Middle, Color.TRANSPARENT),
        floatArrayOf(0f, MidStop, SheetEnd), Shader.TileMode.CLAMP,
    )
    private val inside = LinearGradient(0f, 0f, w, 0f, deep, book.tones.night.toArgb(), Shader.TileMode.CLAMP)
    private val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = book.paper.text.toArgb()
        alpha = Quiet
        strokeWidth = w * Stroke
        strokeCap = Paint.Cap.ROUND
    }
    private val shadow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        val blur = if (book.thin) ThinBlur else Blur
        val drop = if (book.thin) ThinDrop else Drop
        setShadowLayer(blur * density, 0f, drop * density, Shadow)
    }

    private fun gradient(end: Float) =
        LinearGradient(0f, 0f, w * end, 0f, Color.BLACK, Color.TRANSPARENT, Shader.TileMode.CLAMP)

    fun base(canvas: Canvas, panel: BookPanel, frame: AppBookFilmFrame) {
        when (panel) {
            BookPanel.Shadow -> {
                shadow.alpha = (Opaque * frame.ground).toInt()
                canvas.drawRoundRect(0f, 0f, w, h, frame.corner, frame.corner, shadow)
            }
            BookPanel.Board -> {
                paint.shader = null
                paint.color = deep
                paint.alpha = (Opaque * frame.board).toInt()
                canvas.drawRoundRect(0f, 0f, w, h, frame.corner, frame.corner, paint)
            }
            else -> {
                fill(canvas, leaf)
                val side = panel == BookPanel.ForeEdge
                val count = (frame.thickness / 2).toInt()
                for (i in 1..count) {
                    val t = i.toFloat() / count
                    if (side) canvas.drawLine(t * w, 0f, t * w, h, ink) else canvas.drawLine(0f, t * h, w, t * h, ink)
                }
            }
        }
    }

    fun fill(canvas: Canvas, color: Int = page, alpha: Float = 1f, left: Float = 0f) {
        paint.shader = null
        paint.color = color
        paint.alpha = (Opaque * alpha).toInt()
        canvas.drawRect(left, 0f, w, h, paint)
    }

    fun shadeSheet(canvas: Canvas, amount: Float) = wash(canvas, sheet, amount)

    fun leaf(canvas: Canvas, angle: Float, front: Boolean, jacket: Boolean) {
        if (jacket) wash(canvas, inside, 1f) else fill(canvas, leaf)
        wash(canvas, if (front) frontShade else backShade, leafShade(angle, front))
    }

    fun chapter(canvas: Canvas) {
        for (i in 0 until Lines) {
            val y = h * (FirstLine + LineStep * i)
            val end = if (i % Paragraph == Paragraph - 1) Short else LongLine
            canvas.drawLine(Inset * w, y, end * w, y, ink)
        }
    }

    private fun wash(canvas: Canvas, gradient: Shader, amount: Float) {
        paint.shader = gradient
        paint.alpha = (amount * Opaque).toInt()
        canvas.drawRect(0f, 0f, w, h, paint)
    }
}

private const val Opaque = 255
private const val DarkPaper = 0.1f
private const val LeafLight = 0.27f
private const val FrontEnd = 0.6f
private const val BackEnd = 0.7f
private const val Spine = 0xCC000000.toInt()
private const val Middle = 0x55000000
private const val MidStop = 0.26f
private const val SheetEnd = 0.74f
private const val Quiet = 55
private const val Stroke = 0.008f
private const val ThinBlur = 46f
private const val Blur = 60f
private const val ThinDrop = 26f
private const val Drop = 34f
private const val Shadow = 0x80000000.toInt()
private const val Lines = 18
private const val FirstLine = 0.23f
private const val LineStep = 0.034f
private const val Paragraph = 6
private const val Short = 0.62f
private const val LongLine = 0.86f
private const val Inset = 0.14f
