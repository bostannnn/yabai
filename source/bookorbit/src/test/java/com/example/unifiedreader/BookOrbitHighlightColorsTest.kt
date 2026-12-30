package com.example.unifiedreader

import org.junit.Assert.assertEquals
import org.junit.Test

class BookOrbitHighlightColorsTest {
    @Test
    fun fourDeviceColorsUseBookOrbitFallbacksThenRgbDistance() {
        val expected = mapOf(
            "yellow" to listOf("FACC15", "FB923C", "9CA3AF"),
            "green" to listOf("4ADE80", "84CC16"),
            "blue" to listOf("38BDF8", "22D3EE", "38BDF9"),
            "pink" to listOf("F472B6", "C084FC", "F87171"),
        )
        expected.forEach { (name, colors) ->
            assertEquals("#" + colors.first(), highlightHex(name))
            colors.forEach { assertEquals(name, highlightColor(it.lowercase())) }
        }
    }
}
