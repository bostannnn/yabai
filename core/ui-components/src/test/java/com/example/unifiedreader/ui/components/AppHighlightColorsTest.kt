package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import com.example.unifiedreader.ui.theme.ReaderPageColor
import org.junit.Assert.assertTrue
import org.junit.Test

class AppHighlightColorsTest {
    @Test
    fun pageTextRemainsReadableWithEveryHighlight() {
        ReaderPageColor.entries.forEach { page ->
            AppHighlightColors.entries.forEach { color ->
                val wash = color.tint(page).copy(alpha = AppHighlightColors.FillOpacity)
                val background = wash.compositeOver(page.colors.page)
                val ink = page.colors.text
                // Check both a fill behind text and a decoration layer over the whole passage.
                for (foreground in listOf(ink, wash.compositeOver(ink))) {
                    val ratio = contrast(background, foreground)
                    assertTrue("$page $color contrast $ratio", ratio >= 4.5)
                }
            }
        }
    }

    private fun contrast(a: Color, b: Color): Double =
        (maxOf(a.luminance(), b.luminance()) + 0.05) / (minOf(a.luminance(), b.luminance()) + 0.05)
}
