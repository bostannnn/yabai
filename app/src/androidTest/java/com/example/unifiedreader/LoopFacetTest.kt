package com.example.unifiedreader

import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryPageHistogram
import com.example.unifiedreader.core.model.LibraryPageRange
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.library.LibraryFilterSeriesCovers
import com.example.unifiedreader.feature.library.LibraryFilterSheet
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopFacetTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun detailReturnsToFiltersWithoutDiscardingSelections() {
        val scenes = mapOf(
            LibraryFilterPanel.SetIn to "place", LibraryFilterPanel.When to "era",
            LibraryFilterPanel.Genre to "facet", LibraryFilterPanel.Pages to "pages",
        )
        val panel = mutableStateOf(LibraryFilterPanel.SetIn)
        val filters = mutableStateOf(LibraryFilterState(pages = LibraryPageRange(min = 150, max = 500)))
        val values = listOf("Japan", "England", "Portugal", "1920s", "1960s", "Present day", "Art", "Fantasy", "Fiction")
        val jackets = values.associateWith {
            ReadableItem(id = it, sourceType = SourceType.LOCAL, libraryId = "test", title = it, format = FormatType.PDF)
        }
        val covers = LibraryFilterSeriesCovers(
            booksOf = { emptyList() }, readCountOf = { 0 }, genreCover = jackets::get, tagCover = jackets::get,
            cover = { item, modifier -> LibraryCover(item, modifier = modifier) },
        )
        val counts = values.associate { it.lowercase() to 4 }
        val facets = LibraryFilterFacets(
            places = values.take(3), times = values.drop(3).take(3), genres = values.takeLast(3),
            counts = LibraryFilterFacetCounts(genres = counts, places = counts, times = counts),
            pages = LibraryPageHistogram(bars = listOf(0, 0, 0, 0, 0, 2, 4, 3, 5, 6, 3, 2, 2, 1, 0, 0)),
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                key(panel.value) {
                    LibraryFilterSheet(
                        filterPanels = scenes.keys.toList(), filterState = filters.value, seriesCovers = covers,
                        filterFacets = facets, libraryTitlesById = emptyMap(), shownCount = 12, totalCount = 26,
                        initialPanel = panel.value, onFilterStateChanged = { filters.value = it },
                        onClearFilters = { filters.value = LibraryFilterState() }, onDismiss = {},
                    )
                }
            }
        }
        scenes.forEach { (kind, name) ->
            rule.runOnIdle { panel.value = kind }
            val action = if (kind == LibraryFilterPanel.Pages) "Apply range" else "Done"
            rule.onNodeWithText(action).assertIsDisplayed()
            rule.onNode(isDialog()).captureLoop("filter-$name")
            if (kind == LibraryFilterPanel.SetIn) rule.onNodeWithText("Japan").performClick()
            rule.onNodeWithText(action).performClick()
            rule.onNodeWithText("Filters").assertIsDisplayed()
        }
        rule.runOnIdle {
            assertEquals(setOf("Japan"), filters.value.places)
            assertEquals(150, filters.value.pages?.min)
        }
    }
}
