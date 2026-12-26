package com.example.unifiedreader.feature.reader.pdf

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntSize
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class PdfZoomLayoutTest {
    @Test
    fun `a whole page reaches the limiting edge of the window`() {
        val window = IntSize(1200, 800)
        assertEquals(Size(400f, 800f), pdfPageZoomLayout(window, IntSize(500, 1000), 0f).contentSize)
        assertEquals(Size(1200f, 600f), pdfPageZoomLayout(window, IntSize(2000, 1000), 0f).contentSize)
    }

    @Test
    fun `a sharper render keeps the zoom and the map follows the pan`() {
        val zoom = PdfPageZoom()
        val window = IntSize(1000, 1000)
        zoom.update(pdfPageZoomLayout(window, IntSize(1000, 1000), 0f))
        zoom.viewport.onGesture(Offset(500f, 500f), 2f, Offset(250f, 0f))
        val before = zoom.window()
        assertEquals(0.125f, before.left, 0.0001f)
        assertEquals(0.25f, before.top, 0.0001f)
        zoom.update(pdfPageZoomLayout(window, IntSize(2000, 2000), 0f))
        assertEquals(2f, zoom.viewport.scale, 0f)
        assertEquals(before, zoom.window())
    }

    @Test
    fun `page layout fits inside padded viewport`() {
        val layout = pdfPageZoomLayout(
            viewportSize = IntSize(width = 1000, height = 1000),
            imageSize = IntSize(width = 1000, height = 2000),
            contentPaddingPx = 20f,
        )

        assertEquals(Size(width = 480f, height = 960f), layout.contentSize)
        assertEquals(IntSize(width = 1000, height = 1000), layout.viewportSize)
    }

    @Test
    fun `invalid page layout remains unavailable`() {
        val layout = pdfPageZoomLayout(
            viewportSize = IntSize(width = 1000, height = 1000),
            imageSize = IntSize.Zero,
            contentPaddingPx = 20f,
        )

        assertFalse(layout.isReady)
    }

    @Test
    fun `render resolution increases in bounded buckets`() {
        assertEquals(2200, pdfRenderLongEdgeBucket(1000))
        assertEquals(3200, pdfRenderLongEdgeBucket(3000))
        assertEquals(4096, pdfRenderLongEdgeBucket(9000))
    }
}
