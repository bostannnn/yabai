package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppScreenTransition
import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryScreenTransitionTest {

    private val kavitaRoot = AppUiState(selectedSource = SourceType.KAVITA)

    @Test
    fun `opening a series slides forward and leaving it slides back`() {
        val root = libraryScreenKey(kavitaRoot)
        val series = libraryScreenKey(kavitaRoot.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to "series-1")))

        assertEquals(AppScreenTransition.Forward, libraryScreenTransition(root, series))
        assertEquals(AppScreenTransition.Backward, libraryScreenTransition(series, root))
    }

    @Test
    fun `switching between peers fades through`() {
        val oneSeries = libraryScreenKey(kavitaRoot.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to "lib::1")))
        val anotherSeries = libraryScreenKey(
            kavitaRoot.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to "lib::2")),
        )

        assertEquals(AppScreenTransition.FadeThrough, libraryScreenTransition(oneSeries, anotherSeries))
    }

    @Test
    fun `another source pushes at either depth unless motion is reduced`() {
        val kavitaSeries = libraryScreenKey(
            kavitaRoot.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to "series-1")),
        )
        val local = libraryScreenKey(AppUiState(selectedSource = SourceType.LOCAL))

        assertEquals(AppScreenTransition.Within, libraryScreenTransition(kavitaSeries, local))
        assertEquals(AppScreenTransition.Within, libraryScreenTransition(local, kavitaSeries))
        assertEquals(AppScreenTransition.FadeThrough, libraryScreenTransition(kavitaSeries, local, motion = false))
    }

    @Test
    fun `a series key from another source does not count`() {
        val local = AppUiState(selectedSource = SourceType.LOCAL, selectedSeriesKeys = mapOf(SourceType.KAVITA to "series-1"))

        assertEquals(0, libraryScreenKey(local).depth)
    }
}
