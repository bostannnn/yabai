package com.example.unifiedreader.feature.reader.core

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntSize
import org.junit.Assert.assertEquals
import org.junit.Test

class ReaderZoomWindowTest {
    @Test
    fun centeredZoomShowsTheMiddleOfThePage() {
        assertEquals(
            ReaderZoomWindow(0.5f, 0.25f, 0.25f, 0.75f, 0.75f),
            readerZoomWindow(IntSize(400, 800), Size(400f, 800f), 2f, Offset.Zero),
        )
    }

    @Test
    fun viewportPanIsInPixelsAfterScaling() {
        val viewport = IntSize(400, 800)
        val page = Size(400f, 800f)
        val state = ReaderZoomViewportState(initialScale = 2f)
        state.updateLayout(ReaderZoomLayout(viewport, page))
        state.onPan(Offset(1000f, -1000f))
        assertEquals(
            ReaderZoomWindow(0.5f, 0f, 0.5f, 0.5f, 1f),
            readerZoomWindow(viewport, page, state.scale, state.offset),
        )
        state.onPan(Offset(-1000f, 1000f))
        assertEquals(
            ReaderZoomWindow(0.5f, 0.5f, 0f, 1f, 0.5f),
            readerZoomWindow(viewport, page, state.scale, state.offset),
        )
    }

    @Test
    fun letterboxingDoesNotAddSpaceToTheMap() {
        assertEquals(
            ReaderZoomWindow(2f, 0.25f, 0f, 0.75f, 1f),
            readerZoomWindow(IntSize(400, 800), Size(400f, 200f), 2f, Offset.Zero),
        )
        assertEquals(
            ReaderZoomWindow(0.5f, 0f, 0.25f, 1f, 0.75f),
            readerZoomWindow(IntSize(800, 400), Size(200f, 400f), 2f, Offset.Zero),
        )
    }

    @Test
    fun beforeMeasurementTheMapShowsAWholePage() {
        val whole = ReaderZoomWindow(1f, 0f, 0f, 1f, 1f)
        assertEquals(whole, readerZoomWindow(IntSize.Zero, Size.Zero, 1f, Offset.Zero))
        assertEquals(whole, readerZoomWindow(IntSize(100, 100), Size.Zero, 2f, Offset.Zero))
        assertEquals(whole, readerZoomWindow(IntSize(100, 100), Size(100f, 100f), 0f, Offset.Zero))
    }
}
