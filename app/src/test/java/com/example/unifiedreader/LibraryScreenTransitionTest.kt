package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppScreenTransition
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryScreenTransitionTest {

    private val kavitaRoot = AppUiState(selectedSource = SourceType.KAVITA)

    @Test
    fun `every change inside the library is a move of its one sheet`() {
        val series = kavitaSeries("series-1")
        val local = libraryScreenKey(AppUiState(selectedSource = SourceType.LOCAL))
        for ((from, to) in listOf(root to series, series to root, series to kavitaSeries("series-2"), series to local, local to series)) {
            assertEquals(AppScreenTransition.Within, libraryScreenTransition(from, to))
        }
    }

    @Test
    fun `with animations off a series is there at once and another source fades`() {
        val series = kavitaSeries("series-1")
        val local = libraryScreenKey(AppUiState(selectedSource = SourceType.LOCAL))
        assertEquals(AppScreenTransition.None, libraryScreenTransition(root, series, motion = false))
        assertEquals(AppScreenTransition.None, libraryScreenTransition(series, root, motion = false))
        assertEquals(AppScreenTransition.FadeThrough, libraryScreenTransition(series, local, motion = false))
    }

    @Test
    fun `a series key from another source does not count`() {
        val local = AppUiState(selectedSource = SourceType.LOCAL, selectedSeriesKeys = mapOf(SourceType.KAVITA to "series-1"))

        assertEquals(null, libraryScreenKey(local).seriesKey)
    }

    private val root = libraryScreenKey(kavitaRoot)

    private fun kavitaSeries(key: String) = libraryScreenKey(kavitaRoot.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to key)))
}
