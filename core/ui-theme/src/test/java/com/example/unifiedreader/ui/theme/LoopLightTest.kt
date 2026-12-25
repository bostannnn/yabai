package com.example.unifiedreader.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import org.junit.Assert.assertTrue
import org.junit.Test

class LoopLightTest {
    @Test
    fun textStaysReadableOnTheBrightestSpotOfEveryPanel() {
        for (light in LoopLight.all) {
            for (base in listOf(light.ground, light.fade)) {
                val lit = light.shine.copy(alpha = LoopLight.ShineAlpha).compositeOver(base)
                for (surface in listOf(base, lit)) {
                    assertTrue("$light ink", contrast(surface, LoopLight.ink) >= 4.5f)
                    assertTrue("$light quiet ink", contrast(surface, LoopLight.quietInk.compositeOver(surface)) >= 4.5f)
                    // Figures and headings: large text.
                    assertTrue("$light accent", contrast(surface, light.accent) >= 3f)
                }
            }
        }
    }

    @Test
    fun everyDayOfTheCalendarIsReadable() {
        for (step in 0..100) {
            val (square, text) = LoopLight.day(step / 100f)
            assertTrue("$step %: ${contrast(square, text)}", contrast(square, text) >= 4.5f)
        }
        // Lighter than the panel at its brightest, and lighter with more reading.
        val lit = LoopLight.days.shine.copy(alpha = LoopLight.ShineAlpha).compositeOver(LoopLight.days.fade)
        assertTrue(LoopLight.day(0f).first.luminance() > lit.luminance())
        assertTrue(LoopLight.dot(0f).luminance() > lit.luminance())
        val lights = (0..100).map { LoopLight.day(it / 100f).first.luminance() }
        assertTrue(lights.zipWithNext().all { (less, more) -> more >= less })
        assertTrue(contrast(LoopLight.finishedDay, LoopLight.onFinishedDay) >= 4.5f)
    }

    @Test
    fun bookLinesAndTheirTimesReadOnTheBooksPanel() {
        val lit = LoopLight.books.shine.copy(alpha = LoopLight.ShineAlpha).compositeOver(LoopLight.books.fade)
        for (line in LoopLight.bookLines) assertTrue("$line", contrast(lit, line) >= 4.5f)
    }

    private fun contrast(first: Color, second: Color): Float {
        val a = first.luminance() + 0.05f
        val b = second.luminance() + 0.05f
        return maxOf(a, b) / minOf(a, b)
    }
}
