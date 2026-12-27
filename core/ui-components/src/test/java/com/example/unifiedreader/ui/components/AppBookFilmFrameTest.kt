package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppBookFilmFrameTest {
    private val source = Rect(65f, 80f, 165f, 230f)
    private val phone = Size(390f, 844f)
    private val tablet = Size(1280f, 800f)
    private val points = FloatArray(CornerCount * 2)

    @Test
    fun startsAtSourceAndFinishesExactlyOnReader() {
        val frame = AppBookFilmFrame(BookGeometry(phone, 1f, thin = false, rightToLeft = false, spread = false))
        frame.at(0f, source)
        assertEquals(source, frame.volume)
        frame.project(BookPanel.Jacket, points)
        assertArrayEquals(floatArrayOf(65f, 80f, 165f, 80f, 165f, 230f, 65f, 230f), points, 0.001f)
        frame.at(1f, source)
        assertEquals(Rect(Offset.Zero, phone), frame.volume)
        assertEquals(0f, frame.rotationX, 0f)
        assertEquals(0f, frame.rotationY, 0f)
        frame.project(BookPanel.Sheet, points)
        assertArrayEquals(floatArrayOf(0f, 0f, 390f, 0f, 390f, 844f, 0f, 844f), points, 0.001f)
    }

    @Test
    fun mirroredHingeAndCameraTrackEachOtherThroughoutTheTurn() {
        val left = AppBookFilmFrame(BookGeometry(tablet, 1f, false, false, true))
        val right = AppBookFilmFrame(BookGeometry(tablet, 1f, false, true, true))
        val mirror = FloatArray(points.size)
        val other = Rect(tablet.width - source.right, source.top, tablet.width - source.left, source.bottom)
        for (i in 0..100) {
            left.at(i / 100f, source)
            right.at(i / 100f, other)
            for (panel in BookPanel.entries) {
                left.project(panel, points)
                right.project(panel, mirror)
                for (j in points.indices step 2) {
                    assertEquals(tablet.width - points[j], mirror[j], 0.002f)
                    assertEquals(points[j + 1], mirror[j + 1], 0.002f)
                }
            }
        }
        assertEquals(Rect(0f, 0f, 640f, 800f), right.volume)
        assertEquals(Rect(640f, 0f, 1280f, 800f), left.volume)
    }

    @Test
    fun readBeatOnlyGrowsAndLeavesTurnInOrder() {
        val frame = AppBookFilmFrame(BookGeometry(tablet, 1f, false, false, true))
        var previous = frame.at(0.56f, source).volume
        for (i in 560..1000) {
            frame.at(i / 1000f, source)
            assertTrue(frame.width >= previous.width && frame.height >= previous.height)
            assertTrue(frame.jacket >= frame.leaves.first())
            assertTrue(frame.leaves[0] >= frame.leaves[1] && frame.leaves[1] >= frame.leaves[2])
            previous = frame.volume
        }
    }

    @Test
    fun heldCoverAndThinPagesFitTheirWindows() {
        val comic = BookGeometry(phone, 1f, true, false, false)
        assertEquals(224f, comic.held.width, 0f)
        assertEquals(Rect(0f, 129.5f, 390f, 714.5f), comic.page)
        val spread = BookGeometry(tablet, 1f, true, true, true)
        assertEquals(268f, spread.held.width, 0f)
        assertEquals(640f, spread.page.right, 0.001f)
        assertEquals(800f, spread.page.height, 0.001f)
        val frame = AppBookFilmFrame(spread).at(0.5f, source)
        assertTrue(frame.leaves.isEmpty())
        assertEquals(0f, frame.thickness, 0f)
        assertEquals(0f, frame.board, 0f)
        val small = BookGeometry(Size(800f, 320f), 1f, true, false, false)
        assertEquals(224f, small.held.height, 0.001f)
    }

    @Test
    fun perspectiveForeshortensTheFarEdgeAndTurnsAroundTheSpine() {
        val frame = AppBookFilmFrame(BookGeometry(phone, 1f, false, false, false))
        frame.at(0.26f, source).project(BookPanel.Sheet, points)
        assertTrue(points[5] - points[3] > points[7] - points[1])
        frame.at(0.62f, source).project(BookPanel.Jacket, points)
        assertTrue(points[2] < points[0])
        assertEquals(frame.left, points[0], 1f)
        assertEquals(0.35f, leafShade(90f, front = true), 0.001f)
        assertEquals(0.08f, leafShade(180f, front = false), 0.001f)
    }

    @Test
    fun onlyATapOnTheBookOrItsOpenCoverHoldsIt() {
        for (rightToLeft in listOf(false, true)) {
            val frame = AppBookFilmFrame(BookGeometry(tablet, 1f, false, rightToLeft, false)).at(0.1f, source)
            val shut = frame.volume
            assertTrue(frame.holds(shut.center))
            assertFalse(frame.holds(shut.center - Offset(shut.width, 0f)))
            val open = frame.at(0.62f, source).volume
            val way = if (rightToLeft) -1f else 1f
            assertTrue(frame.holds(open.center - Offset(open.width * way, 0f)))
            assertFalse(frame.holds(open.center + Offset(open.width * way, 0f)))
        }
    }

    @Test
    fun emptyGeometryAndWindowOffsetsAreSafe() {
        val frame = AppBookFilmFrame(BookGeometry(Size.Zero, 1f, false, false, false))
        for (panel in BookPanel.entries) {
            frame.at(0.5f, Rect.Zero).project(panel, points)
            assertTrue(points.all(Float::isFinite))
        }
        assertEquals(Offset.Zero, frame.at(0f, source, source.topLeft).volume.topLeft)
    }

    @Test
    fun theSideOfALeafIsWhatTheTurnedBookShows() {
        for (rightToLeft in listOf(false, true)) {
            val frame = AppBookFilmFrame(BookGeometry(phone, 1f, false, rightToLeft, false))
            assertTrue(frame.at(0f, source).showsFront(BookPanel.Jacket))
            assertFalse(frame.at(0.62f, source).showsFront(BookPanel.Jacket))
            // The book is turned towards the spine, so its cover shows the inside before it stands upright.
            val turned = (0..1000).first { !frame.at(it / 1000f, source).showsFront(BookPanel.Jacket) }
            assertTrue(frame.at(turned / 1000f, source).jacket < 90f)
        }
    }

    @Test
    fun aComicsFirstPageGrowsOutOfItsCoverWithoutATurn() {
        val frame = AppBookFilmFrame(BookGeometry(phone, 1f, thin = true, rightToLeft = false, spread = false))
        frame.isFirstPage = true
        for (i in 0..100) assertEquals(0f, frame.at(i / 100f, source).jacket, 0f)
        assertEquals(1f, frame.at(0.24f, source).cover, 0f)
        assertEquals(0f, frame.at(1f, source).cover, 0f)
        assertEquals(0f, frame.shade, 0f)
    }
}
