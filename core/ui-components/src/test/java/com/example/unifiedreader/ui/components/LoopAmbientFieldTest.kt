package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.Hsl
import com.example.unifiedreader.ui.theme.contrastRatio
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LoopAmbientFieldTest {
    @Test
    fun singleInkCoversUseTheJacketHueAndKeepAllFourStopsLegible() {
        for (hue in 0 until 360 step 10) {
            val ink = Hsl(hue.toFloat(), 0.6f, 0.4f).toArgb()
            val tones = readingLightTones(AppCoverSwatches(ink, ink, null), Color.Green)
            assertEquals(4, tones.size)
            assertEquals(hue.toFloat(), hsl(tones.first()).h, 1.1f)
            tones.forEach { assertTrue(contrastRatio(it.toArgb(), LoopReadingInk.toArgb()) >= 5.5) }
        }
    }

    @Test
    fun monochromeReflectsLightWithoutBorrowingTheTheme() {
        val black = AppCoverSwatches(Color.Black.toArgb(), Color.White.toArgb(), null)
        val paper = black.copy(ambient = black.ambientSecond, ambientSecond = black.ambient)
        val silver = readingLightTones(black, Color.Blue)
        assertEquals(silver, readingLightTones(black, Color.Red))
        assertTrue(hsl(silver.first()).s < 0.15f)
        assertTrue(hsl(silver.first()).l > hsl(readingLightTones(paper, Color.Blue).first()).l)
        val foil = readingLightTones(black.copy(accent = Color.Green.toArgb()), Color.Blue)
        assertEquals(120f, hsl(foil.last()).h, 1f)
        assertEquals(silver.take(3), foil.take(3))
        assertNotEquals(readingLightTones(null, Color.Red), readingLightTones(null, Color.Blue))
    }

    @Test
    fun dominantJacketInksComeBeforeTheAccentAndAllTonesKeepContrast() {
        val cover = AppCoverSwatches(Color.Blue.toArgb(), Color.Green.toArgb(), Color.Red.toArgb())
        val tones = readingLightTones(cover, Color.Magenta)
        assertEquals(240f, hsl(tones.first()).h, 1f)
        assertEquals(120f, hsl(tones[1]).h, 1f)
        for (hue in 0 until 360 step 10) {
            val jacket = cover.copy(ambient = Hsl(hue.toFloat(), 1f, 0.5f).toArgb())
            readingLightTones(jacket, Color.Red).forEach {
                assertTrue(contrastRatio(it.toArgb(), LoopReadingInk.toArgb()) >= 5.5)
            }
        }
    }

    private fun hsl(color: Color) = Hsl.of(color.toArgb())
}
