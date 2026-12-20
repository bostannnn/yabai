package com.example.unifiedreader

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.Surface
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.performScrollToIndex
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesRail
import com.example.unifiedreader.feature.library.shelves.RecentlyFinishedShelfItem
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryRefreshAction
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryTopBarMoreMenu
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.shelves.ContinueReadingShelfItem
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserKind
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserOptionsButton
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserTopBar
import com.example.unifiedreader.feature.library.shelves.LibraryShelfItemsBrowser
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.library.shelves.NextInSeriesShelfItem
import com.example.unifiedreader.feature.library.shelves.rememberLibraryShelfBrowserViewState
import com.example.unifiedreader.feature.navigation.SourceNavigationDestination
import com.example.unifiedreader.feature.navigation.SourceNavigationDrawer
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopLibraryReviewTest {
    @get:Rule val rule = createComposeRule()
    private val books = listOf("1", "Apple", "Blue", "Copper", "Golden", "Ink", "Jade", "Mint", "Night", "Sky", "Winter", "Янтарь")
        .flatMap { title ->
            (1..4).map { index ->
                ReadableItem(
                    id = title + index, sourceType = SourceType.GRIMMORY, libraryId = "library",
                    title = "$title $index", format = FormatType.EPUB, bookMetadata = BookMetadata(author = "Mira Kalden"),
                )
            }
        }

    @Test fun optionsMenuDismissesOnSelection() {
        var selected = 0
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                LibraryTopBarMoreMenu({}, refresh = LibraryRefreshAction(true, false) {}, onSelect = { selected++ })
            }
        }
        rule.onNodeWithContentDescription("More options").performClick()
        rule.onNodeWithText("Library options").assertIsDisplayed()
        rule.onNodeWithText("Refresh library").assertIsDisplayed()
        rule.onNodeWithText("Import a file").assertIsDisplayed()
        rule.onNodeWithText("Select books").performClick()
        rule.onNodeWithText("Library options").assertDoesNotExist()
        rule.runOnIdle { assertEquals(1, selected) }
    }

    @Test fun refreshingDisablesOnlyRefresh() {
        var imports = 0
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                LibraryTopBarMoreMenu(
                    onImportFile = { imports++ },
                    refresh = LibraryRefreshAction(true, true) { error("Already refreshing") },
                    showSelectionTip = true,
                )
            }
        }
        rule.onNodeWithContentDescription("More options, refreshing the library").performClick()
        rule.onNodeWithText("Refreshing library").assertIsNotEnabled()
        rule.onNodeWithText("Select books").assertDoesNotExist()
        rule.onNodeWithText("Long-press a cover", substring = true).assertIsDisplayed()
        rule.onNodeWithText("Import a file").performClick()
        rule.onNodeWithText("Library options").assertDoesNotExist()
        rule.runOnIdle { assertEquals(1, imports) }
    }

    @Test fun sourceDrawer() {
        val selected = mutableStateOf<SourceNavigationDestination>(SourceNavigationDestination.Source(SourceType.GRIMMORY))
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                SourceNavigationDrawer(rememberDrawerState(DrawerValue.Open), listOf(SourceType.GRIMMORY, SourceType.LOCAL),
                    selected.value, { selected.value = it }, showAddSource = true) {}
            }
        }
        rule.onRoot().captureLoop("switcher")
        rule.onNodeWithText("Local").performClick()
        rule.runOnIdle { assertEquals(SourceNavigationDestination.Source(SourceType.LOCAL), selected.value) }
    }

    @Test fun alphabetAndAppliedFilters() {
        val filter = mutableStateOf(LibraryFilterState())
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Surface(
                    Modifier.fillMaxSize(), color = LocalLoopColors.current.background, contentColor = LocalLoopColors.current.onBackground,
                ) {
                    LibraryScreen(
                        selectedSource = SourceType.GRIMMORY, browseContextKey = "sample", items = books,
                        viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books, sortMode = LibrarySortMode.TITLE,
                        totalItemCount = books.size, onItemSelected = {}, gridCellSizeDp = 140,
                        filterState = filter.value, filterPanels = listOf(LibraryFilterPanel.Genre, LibraryFilterPanel.Format),
                        filterFacets = LibraryFilterFacets(
                            genres = listOf("Fantasy", "Nature"), formats = listOf(FormatType.PDF, FormatType.EPUB),
                        ),
                        onFilterStateChanged = { filter.value = it },
                    )
                }
            }
        }
        rule.onRoot().captureLoop("alpha")
        rule.runOnIdle { filter.value = LibraryFilterState(genres = setOf("Fantasy"), formats = setOf(FormatType.EPUB)) }
        rule.onRoot().captureLoop("applied")
    }

    @Test fun shelfLayoutIsIndependentPerTab() {
        val kind = mutableStateOf(LibraryShelfBrowserKind.ContinueReading)
        val titles = loopLibraryBooks()
        val shelves = LibraryShelvesState(
            continueReading = titles.take(7).mapIndexed { index, item ->
                val pages = 66 + index * 12
                ContinueReadingShelfItem(item, ItemProgressSummary("Resume", pages / 200f, pages, 200))
            },
            nextInSeries = listOf(7, 8, 9).map { NextInSeriesShelfItem(titles[it], titles[it - 7], 100L) },
            recentlyFinished = listOf(
                RecentlyFinishedShelfItem(titles.last(), ItemProgressSummary("Finished", 1f, 200, 200, isFinished = true)),
            ),
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val view = rememberLibraryShelfBrowserViewState("review")
                Surface(
                    Modifier.fillMaxSize(), color = LocalLoopColors.current.background, contentColor = LocalLoopColors.current.onBackground,
                ) {
                    Column {
                        LibraryShelfBrowserTopBar("", {}, {}, actions = if (sourceNavigationUsesRail()) null else {
                            { LibraryShelfBrowserOptionsButton(shelves, kind.value, view, 176, {}, iconOnly = true) }
                        })
                        LibraryShelfItemsBrowser(
                            shelves, kind.value, { kind.value = it }, view, "", {}, LibraryItemActionContext(),
                            { _, _ -> null }, { _, _ -> }, {}, {}, gridCellSizeDp = 176,
                        )
                    }
                }
            }
        }
        rule.onRoot().captureLoop("shelf")
        val grid = rule.onNode(hasScrollToIndexAction())
        fun offset() = grid.fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange].value()
        grid.performScrollToIndex(7)
        val saved = offset()
        assertTrue(saved > 0f)
        rule.onNodeWithText("Up next", substring = true).performClick()
        rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.NextInSeries, kind.value) }
        assertEquals(0f, offset(), 0.01f)
        rule.onRoot().captureLoop("next")
        rule.onNodeWithContentDescription("Sort and view: Shelf order").performClick()
        rule.onNode(isDialog()).captureLoop("shelfSort")
        rule.onNodeWithText("List").performClick()
        rule.onRoot().captureLoop("rows")
        rule.onNodeWithText("Finished").performClick()
        rule.onRoot().captureLoop("shelf-done")
        rule.onNodeWithText("In progress", substring = true).performClick()
        rule.onNodeWithContentDescription("Sort and view: Last read").assertIsDisplayed()
        assertEquals(saved, offset(), 0.01f)
    }
}
