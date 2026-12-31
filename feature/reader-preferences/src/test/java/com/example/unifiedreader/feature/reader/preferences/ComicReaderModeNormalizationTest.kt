package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import org.junit.Assert.assertEquals
import org.junit.Test

class ComicReaderModeNormalizationTest {
    @Test
    fun `global reconciliation clears stale series and item overrides after parent changes`() {
        val item = readerModeComicItem()
        val key = requireNotNull(item.comicSeriesPreferenceKey())
        val preferences = ComicReaderModePreferences(
            libraryModesById = mapOf(item.libraryId to ComicReaderMode.VerticalScroll),
            seriesModesByKey = mapOf(key to ComicReaderMode.VerticalScroll),
        )

        val plan = buildComicReaderModeReconciliationPlan(
            preferences = preferences,
            items = listOf(item),
            itemOverridesByItemId = mapOf(item.id to ComicReaderMode.VerticalScroll),
        )

        assertEquals(mapOf(key to null), plan.seriesOverrideUpdatesByKey)
        assertEquals(mapOf(item.id to null), plan.itemOverrideUpdatesByItemId)
    }

    @Test
    fun `only redundant overrides with a known parent are cleared`() {
        val item = readerModeComicItem()
        val book = item.copy(id = "book", kind = ReadableItemKind.BOOK)
        val sibling = item.copy(id = "sibling")
        val preferences = ComicReaderModePreferences(
            seriesModesByKey = mapOf(
                requireNotNull(item.comicSeriesPreferenceKey()) to ComicReaderMode.VerticalScroll,
                "other::unloaded" to ComicReaderMode.Paged,
                "no delimiter" to ComicReaderMode.Paged,
                "  ::blank" to ComicReaderMode.Paged,
            ),
        )

        val plan = buildComicReaderModeReconciliationPlan(
            preferences = preferences,
            items = listOf(item, book, sibling),
            itemOverridesByItemId = mapOf(
                item.id to ComicReaderMode.Paged,
                book.id to ComicReaderMode.Paged,
                sibling.id to ComicReaderMode.VerticalScroll,
                "unloaded" to ComicReaderMode.Paged,
            ),
        )

        assertEquals(mapOf("other::unloaded" to null), plan.seriesOverrideUpdatesByKey)
        assertEquals(mapOf(sibling.id to null), plan.itemOverrideUpdatesByItemId)
    }
}
