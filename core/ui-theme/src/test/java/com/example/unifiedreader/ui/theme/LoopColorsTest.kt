package com.example.unifiedreader.ui.theme

import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LoopColorsTest {
    @Test
    fun fixedThemesAreStableAndReadable() {
        assertEquals(11, loopPalettes.size)
        for ((key, palette) in loopPalettes) {
            assertEquals(palette, loopColors(key, lightColorScheme()))
            assertEquals(palette, loopColors(key, darkColorScheme()))
            val inks = listOf(
                palette.onBackground, palette.muted, palette.action, palette.positive,
                palette.alert, palette.highlight, palette.danger,
            )
            for (surface in listOf(palette.background, palette.raised)) {
                for (foreground in inks) {
                    assertTrue(key, contrast(surface, foreground) >= 4.5f)
                }
            }
            assertTrue(key, contrast(palette.action, palette.onAction) >= 4.5f)
            assertTrue(key, contrast(palette.primary, palette.onPrimary) >= 4.5f)
        }
    }

    @Test
    fun controlsRetainContrastOnSoftSurfacesAndSelectedTracks() {
        for ((key, palette) in loopPalettes) {
            assertTrue("$key secondary action", contrast(palette.key, palette.soft) >= 4.5f)
            assertTrue("$key placeholder", contrast(palette.muted, palette.soft) >= 4.5f)
            for (surface in listOf(palette.background, palette.soft, palette.raised)) {
                val selected = palette.wash.compositeOver(surface)
                assertTrue("$key selected label", contrast(palette.onWash, selected) >= 4.5f)
                assertTrue("$key selected supporting text", contrast(palette.mutedOnWash, selected) >= 4.5f)
            }
        }
    }

    @Test
    fun emptyChecksAreSeenOnEveryGround() {
        for ((key, palette) in loopPalettes) {
            for (surface in listOf(palette.background, palette.soft, palette.raised)) {
                assertTrue("$key empty ring", contrast(palette.emptyRing.compositeOver(surface), surface) >= 3f)
            }
        }
    }

    @Test
    fun readerPapersKeepBodyContrast() {
        assertEquals(5, ReaderPageColor.entries.size)
        for (paper in ReaderPageColor.entries) {
            assertTrue(paper.label, contrast(paper.colors.page, paper.colors.text) >= 10f)
        }
    }

    @Test
    fun legacyAndDeviceChoices() {
        val scheme = darkColorScheme(primary = Color.Magenta)
        assertEquals(loopColors("paper", scheme), loopColors("light", scheme))
        assertEquals(loopColors("graphite", scheme), loopColors("dark", scheme))
        assertEquals(Color(0xFFC9B6FF), loopColors("graphite", scheme).action)
        assertEquals(scheme.primary, loopColors("system", scheme).action)
        assertEquals(scheme.onPrimary, loopColors("unrecognized", scheme).onAction)
    }

    private fun contrast(first: Color, second: Color): Float {
        val a = first.luminance() + 0.05f
        val b = second.luminance() + 0.05f
        return maxOf(a, b) / minOf(a, b)
    }
}
