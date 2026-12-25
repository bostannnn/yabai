package com.example.unifiedreader.ui.theme

import androidx.compose.ui.text.font.FontListFontFamily
import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/**
 * Compose draws the nearest weight a family declares, without a word, when a style asks for one it
 * lacks. So every weight written as a number in the sources must be declared.
 */
class UnifiedReaderTypographyTest {
    private val declared = (UnifiedReaderFontFamily as FontListFontFamily).fonts.map { it.weight.weight }

    @Test
    fun `every weight the app asks for by number is one the typeface declares`() {
        val number = Regex("""FontWeight\((\d+)\)""")
        val roots = listOf("app", "core", "feature").map { File("..", it) }
        val asked = roots.flatMap { root ->
            root.walkTopDown().onEnter { it.name != "build" && it.name != "test" }
                .filter { it.extension == "kt" && it.name != "LoopType.kt" }
                .flatMap { file -> number.findAll(file.readText()).map { file.name to it.groupValues[1].toInt() } }
        }

        assertEquals(emptyList<Pair<String, Int>>(), asked.filterNot { it.second in declared })
    }

    @Test
    fun `every Material role draws at a declared weight`() {
        val roles = with(UnifiedReaderTypography) {
            listOf(
                displayLarge, displayMedium, displaySmall, headlineLarge, headlineMedium, headlineSmall,
                titleLarge, titleMedium, titleSmall, bodyLarge, bodyMedium, bodySmall, labelLarge, labelMedium, labelSmall,
            )
        }

        assertEquals(emptyList<Int>(), roles.mapNotNull { it.fontWeight?.weight }.filterNot { it in declared })
    }
}
