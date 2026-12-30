package com.example.unifiedreader.feature.library

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryFoldMetricsTest {
    @Test
    fun `one position line stays above the sheet with short and wrapped titles on phones and upright tablets`() {
        for (scale in listOf(1f, 1.15f, 1.3f, 1.6f, 2f)) {
            for ((width, height) in listOf(390.dp to 844.dp, 800.dp to 1280.dp)) {
                val pile = libraryFoldMetrics(width, height, 32.dp, scale, LibraryFoldContent.Pile)
                assertFalse(pile.compactWords)
                assertPositionFits(pile, scale, pile.titleLine)
                assertPositionFits(pile, scale, pile.titleLine * 1.5f)
            }
        }
        val phone = libraryFoldMetrics(390.dp, 844.dp, 32.dp, 1f, LibraryFoldContent.Pile)
        near(481.dp, phone.height + 32.dp)
        // The extra line used to take another 12 from the cover.
        near(227.5.dp, phone.cover.height)
    }

    private fun assertPositionFits(phone: LibraryFoldMetrics, scale: Float, title: Dp) {
        val byline = if (phone.compactWords) 0f else 3 + 20 * scale
        val progress = phone.progressGap.value + 5 + 7
        val facts = 17 * scale * if (phone.stacked) 3 else 1
        val position = AppLayout.headingGap + 20.dp * scale
        val room = (phone.height - phone.wordsTop - title - position).value
        assertTrue("at font scale $scale: $phone", room >= byline + progress + facts + AppLayout.headingGap.value)
    }

    @Test
    fun `the prototype's phone gets the prototype's header`() {
        val phone = libraryFoldMetrics(width = 390.dp, height = 844.dp, statusBar = 47.dp, fontScale = 1f)

        near(480.dp, 47.dp + phone.height)
        near(160.dp, phone.cover.width)
        near(240.dp, phone.cover.height)
        near(374.dp, phone.range)
        near(367.dp, 47.dp + phone.wordsTop)
        assertFalse(phone.stacked)
        assertFalse(phone.startsUp)
    }

    @Test
    fun `the front cover starts in the middle and ends as the bar's small one`() {
        val phone = libraryFoldMetrics(390.dp, 844.dp, 47.dp, 1f)

        val open = phone.coverAt(0f)
        near(195.dp, open.centerX)
        near(phone.coverCenterY, open.centerY)
        assertEquals(1f, open.scale, 0f)
        val bar = phone.coverAt(1f)
        near(37.dp, bar.centerX)
        near(27.5.dp, bar.centerY)
        near(34.dp, phone.cover.width * bar.scale)
        // It gets small first and moves after that.
        val early = phone.coverAt(0.1f)
        assertTrue(early.scale < 1f)
        near(195.dp - (phone.cover.width - phone.cover.width * early.scale) / 2, early.centerX)
    }

    @Test
    fun `the header never leaves the window without a list`() {
        val windows = (320..900 step 20).flatMap { width -> (360..1400 step 20).map { height -> width to height } }
        for (scale in listOf(0.85f, 1f, 1.15f, 1.3f, 1.6f, 2f)) {
            windows.forEach { (width, height) -> checkWindow(width, height, scale) }
        }
    }

    private fun checkWindow(width: Int, height: Int, scale: Float) {
        val header = libraryFoldMetrics(width.dp, height.dp, 24.dp, scale)
        val name = "$width x $height at $scale: $header"
        assertTrue(name, header.cover.height > 0.dp)
        if (!header.compactWords) assertTrue(name, header.cover.height >= 96.dp)
        assertTrue(name, header.height + 24.dp <= height.dp)
        assertTrue(name, header.range > 0.dp)
        if (height >= 640 && scale <= 1.3f) assertTrue(name, header.height + 24.dp <= height.dp * 0.7f)
        assertEquals(name, height < 480, header.startsUp)
        // The words' foot is the header's foot.
        assertTrue(name, header.wordsTop + 60.dp <= header.height)
    }

    @Test
    fun `large text takes room from the cover and stacks the numbers`() {
        val sizes = listOf(1f, 1.3f, 1.6f, 2f).map { libraryFoldMetrics(390.dp, 844.dp, 47.dp, it) }

        // At 1.3 the header may be higher, and the cover keeps its size. After that the cover makes room.
        assertEquals(sizes[0].cover, sizes[1].cover)
        assertTrue(sizes.drop(1).zipWithNext().all { (small, large) -> large.cover.height < small.cover.height })
        assertTrue(sizes.zipWithNext().all { (small, large) -> large.height >= small.height })
        assertEquals(listOf(false, false, true, true), sizes.map { it.stacked })
        // A narrow phone has no room for them side by side any earlier.
        assertTrue(libraryFoldMetrics(320.dp, 640.dp, 24.dp, 1.3f).stacked)
    }

    @Test
    fun `an upright tablet has the large cover, and a phone on its side starts with the list`() {
        near(200.dp, libraryFoldMetrics(800.dp, 1280.dp, 24.dp, 1f).cover.width)
        near(300.dp, libraryFoldMetrics(800.dp, 1280.dp, 24.dp, 1f).cover.height)
        assertTrue(libraryFoldMetrics(936.dp, 432.dp, 24.dp, 1f).startsUp)
    }

    @Test
    fun `with nothing in progress the header is short`() {
        val short = libraryFoldMetrics(390.dp, 844.dp, 47.dp, 1f, LibraryFoldContent.Line)

        near(240.dp, 47.dp + short.height)
        assertEquals(DpSize.Zero, short.cover)
    }

    @Test
    fun `a scroll that ends between goes on or back`() {
        val goal = { scrolled: Int, speed: Float -> libraryFoldGoal(scrolled, range = 1000, velocity = speed, flick = 300f) }

        assertEquals(listOf(0, 0, 1000, 1000), listOf(1, 420, 421, 999).map { goal(it, 0f) })
        // The finger's direction decides, however short the way was.
        assertEquals(1000, goal(20, 301f))
        assertEquals(0, goal(980, -301f))

        assertTrue(libraryFoldEndsBetween(scrolled = 500, target = 900f, range = 1000))
        assertFalse("into the list", libraryFoldEndsBetween(500, 1200f, 1000))
        assertFalse("back to the start", libraryFoldEndsBetween(500, -10f, 1000))
        assertFalse("already up", libraryFoldEndsBetween(1000, 900f, 1000))
        assertFalse("still open", libraryFoldEndsBetween(0, 900f, 1000))
    }

    @Test
    fun `a throw is at the top once the header is open, or at the first row while the list has to stay up`() {
        assertTrue(libraryFoldAtTop(row = 0, offset = 0, held = false))
        assertFalse("the header is half open", libraryFoldAtTop(0, 400, held = false))
        assertFalse(libraryFoldAtTop(1, 0, held = false))
        assertTrue(libraryFoldAtTop(1, 0, held = true))
        assertTrue("the header can't come out", libraryFoldAtTop(0, 400, held = true))
        assertFalse(libraryFoldAtTop(1, 30, held = true))
        assertFalse(libraryFoldAtTop(8, 0, held = true))
    }

    @Test
    fun `a touch finds the cover it lands on`() {
        val phone = libraryFoldMetrics(390.dp, 844.dp, 47.dp, 1f)
        val cover = phone.cover
        val at = { aside: Float, down: Dp -> phone.booksAside(cover.width * aside, down) }
        val middle = LibraryFoldMetrics.CoverTop + cover.height / 2

        assertEquals(listOf(-2, -1, 0, 0, 0, 1, 2), listOf(-1.1f, -0.8f, -0.49f, 0f, 0.49f, 0.8f, 1.1f).map { at(it, middle) })
        assertNull("beside the pile", at(1.2f, middle))
        assertNull("above it", at(0f, LibraryFoldMetrics.CoverTop - 1.dp))
        assertEquals("the words belong to the front one", 0, at(1f, LibraryFoldMetrics.CoverTop + cover.height + 20.dp))
    }

    @Test
    fun `a short window at double size fits a title the progress bar and all three facts`() {
        for (width in listOf(320.dp, 740.dp)) {
            val header = libraryFoldMetrics(width, 360.dp, 24.dp, 2f)
            assertTrue(header.compactWords)
            val facts = 34.dp * if (header.stacked) 3 else 1
            val wordsEnd = header.wordsTop + header.titleLine + header.progressGap + 5.dp + 7.dp + facts
            assertTrue(wordsEnd <= header.height)
            assertTrue(header.height <= 336.dp)

            val pile = libraryFoldMetrics(width, 360.dp, 24.dp, 2f, LibraryFoldContent.Pile)
            assertTrue(pile.compactWords)
            assertPositionFits(pile, 2f, pile.titleLine)
            assertTrue(pile.height <= 336.dp)
        }
    }

    private fun near(expected: Dp, actual: Dp) = assertEquals(expected.value, actual.value, 0.6f)
}
