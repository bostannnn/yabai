package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.Color
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppSearchWordsTest {
    @Test
    fun `the matching letters keep their original accents and offsets`() {
        val text = "Cafe\u0301 de la Lúne"
        val words = AppSearchWords("lune CAFE")
        assertTrue(words.matches(text))
        val marked = words.mark(text, Color.Blue)
        assertEquals(text, marked.text)
        assertEquals(setOf("Cafe\u0301", "Lúne"), marked.spanStyles.map { text.substring(it.start, it.end) }.toSet())
    }

    @Test
    fun `every word must occur and a blank query never matches`() {
        assertTrue(AppSearchWords("NIGHT run").matches("Run at night"))
        assertFalse(AppSearchWords("night sun").matches("Run at night"))
        assertFalse(AppSearchWords("  ").matches("Run at night"))
    }
}
