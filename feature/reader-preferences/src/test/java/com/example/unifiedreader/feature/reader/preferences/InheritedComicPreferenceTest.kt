package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import org.junit.Assert.assertEquals
import org.junit.Test

class InheritedComicPreferenceTest {
    private data class Choice(val mode: ComicReaderMode, val direction: ComicReadingDirection)

    private data class Case(
        val library: Choice?,
        val series: Choice?,
        val itemOverride: Choice?,
        val inherited: Choice,
        val resolved: Choice,
    )

    @Test
    fun `both settings inherit from the closest available level`() {
        val base = Choice(ComicReaderMode.Paged, ComicReadingDirection.LTR)
        val other = Choice(ComicReaderMode.VerticalScroll, ComicReadingDirection.RTL)
        val item = readerModeComicItem()
        val key = requireNotNull(item.comicSeriesPreferenceKey())
        val cases = listOf(
            Case(null, null, null, base, base),
            Case(other, null, null, other, other),
            Case(null, other, null, other, other),
            Case(other, base, null, base, base),
            Case(base, other, base, other, base),
            Case(other, null, base, other, base),
            Case(null, null, other, base, other),
            Case(null, other, base, other, base),
            Case(other, other, base, other, base),
            Case(other, other, other, other, other),
        )

        for (case in cases) {
            val modes = ComicReaderModePreferences(
                libraryModesById = case.library?.let { mapOf(item.libraryId to it.mode) }.orEmpty(),
                seriesModesByKey = case.series?.let { mapOf(key to it.mode) }.orEmpty(),
            )
            val directions = ComicReadingDirectionPreferences(
                libraryDirectionsById = case.library?.let { mapOf(item.libraryId to it.direction) }.orEmpty(),
                seriesDirectionsByKey = case.series?.let { mapOf(key to it.direction) }.orEmpty(),
            )
            val message = case.toString()
            assertEquals(message, case.inherited.mode, resolveInheritedComicReaderMode(item, modes))
            assertEquals(message, case.inherited.direction, resolveInheritedComicReadingDirection(item, directions))
            assertEquals(message, case.resolved.mode, resolveComicReaderMode(item, case.itemOverride?.mode, modes))
            assertEquals(message, case.resolved.direction, resolveComicReadingDirection(item, case.itemOverride?.direction, directions))
        }
    }
}
