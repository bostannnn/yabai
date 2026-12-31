package com.example.unifiedreader.core.model

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test

class BookCountLabelsTest {
    private val counts = listOf(0, 1, 2, 1_200)

    // The same number format as appCount. The model has no UI dependency.
    private val grouped: (Int) -> String = { String.format(Locale.US, "%,d", it) }

    @Test
    fun `plain numbers stay ungrouped`() {
        assertEquals(
            listOf("0 books", "1 book", "2 books", "1200 books"),
            counts.map { bookCountLabel(it) },
        )
    }

    @Test
    fun `grouped numbers keep the caller's separator`() {
        assertEquals(
            listOf("0 books", "1 book", "2 books", "1,200 books"),
            counts.map { bookCountLabel(it, grouped) },
        )
        assertEquals(
            listOf("0 books", "1 book", "2 books", "1.200 books"),
            counts.map { count -> bookCountLabel(count) { String.format(Locale.GERMANY, "%,d", it) } },
        )
    }

    @Test
    fun `the filter button includes the grouped count`() {
        assertEquals(
            listOf("Show 0 books", "Show 1 book", "Show 2 books", "Show 1,200 books"),
            counts.map { "Show ${bookCountLabel(it, grouped)}" },
        )
    }

    @Test
    fun `a smart list sentence includes the grouped count`() {
        assertEquals(
            listOf(
                "Without “Year: 2020”, 0 books would match.",
                "Without “Year: 2020”, 1 book would match.",
                "Without “Year: 2020”, 2 books would match.",
                "Without “Year: 2020”, 1,200 books would match.",
            ),
            counts.map { "Without “Year: 2020”, ${bookCountLabel(it, grouped)} would match." },
        )
    }

    @Test
    fun `a separate figure needs only its noun`() {
        assertEquals(
            listOf("books", "book", "books", "books"),
            counts.map { bookCountLabel(it, formatNumber = null) },
        )
    }
}
