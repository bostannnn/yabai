package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.LocalLibraryAmbientActive
import com.example.unifiedreader.feature.library.shelves.ContinueReadingShelfItem
import com.example.unifiedreader.feature.library.shelves.LibraryShelfBrowserKind
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesTopSlot
import com.example.unifiedreader.feature.library.shelves.RecentlyFinishedShelfItem
import com.example.unifiedreader.feature.library.shelves.rememberLibraryShelfBrowserViewState
import com.example.unifiedreader.feature.navigation.SourceNavigationDestination
import com.example.unifiedreader.feature.navigation.SourceNavigationRail
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesRail
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopShelvesTest {
    @get:Rule val rule = createComposeRule()

    private val books = listOf(
        "The Salt Orchard", "A Summer Atlas", "Ochre", "Night Crossing", "Juniper", "Low Tide",
        "In the City", "Winter Birds", "Blue Mountain", "Evening", "The Silent Shore", "Homecoming",
    ).mapIndexed { index, name ->
        ReadableItem(
            id = "book-$index", sourceType = SourceType.GRIMMORY, libraryId = "test", remoteId = "$index",
            title = name, format = FormatType.PDF, bookMetadata = BookMetadata(author = "Mira Kalden"),
        )
    }

    @Test
    fun fullHome() {
        val args = InstrumentationRegistry.getArguments()
        val mode = when (args.getString("theme")) {
            "paper" -> ThemeMode.Paper
            "contrast" -> ThemeMode.HighContrast
            else -> ThemeMode.Graphite
        }
        val count = args.getString("active")?.toInt() ?: 7
        val shelves = LibraryShelvesState(
            continueReading = books.take(count).mapIndexed { index, book ->
                val pages = 66 + index * 12
                ContinueReadingShelfItem(book, ItemProgressSummary("Resume", pages / 200f, pages, 200))
            },
            recentlyFinished = if (count < 2) emptyList() else listOf(
                RecentlyFinishedShelfItem(books.last(), ItemProgressSummary("Finished", 1f, 200, 200, isFinished = true)),
            ),
        )
        showHome(mode, shelves)
        checkHome(count)
    }

    private var opened: ReadableItem? = null
    private var details: ReadableItem? = null
    private var browse: LibraryShelfBrowserKind? = null
    private val size = mutableIntStateOf(176)
    private val active = mutableStateOf(true)
    private val rail = mutableStateOf<SourceNavigationDestination>(SourceNavigationDestination.Source(SourceType.GRIMMORY))

    private fun showHome(mode: ThemeMode, shelves: LibraryShelvesState) {
        val progress = shelves.continueReading.associate { it.item.id to it.progress }
        rule.setContent {
            UnifiedReaderTheme(mode) {
                val selection = rememberLibraryShelfBrowserViewState("home")
                CompositionLocalProvider(LocalLibraryAmbientActive provides active.value) {
                    Row(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                        if (sourceNavigationUsesRail()) {
                            SourceNavigationRail(
                                listOf(SourceType.GRIMMORY, SourceType.LOCAL), rail.value, { rail.value = it }, showAddSource = true,
                            )
                        }
                        Column(Modifier.weight(1f)) {
                            LibraryTopBar(
                                selectedSource = SourceType.GRIMMORY, sourceConnectivity = SourceConnectivityState.Unknown,
                                searchQuery = "", contextTitle = null, onSourceConnectivityClick = {},
                                onDrawerClick = if (sourceNavigationUsesRail()) null else ({}), onSearchQueryChanged = {},
                                downloadsButtonState = DownloadsButtonState(), onDownloadsClick = {},
                                onImportLocalFileClick = {}, onLeaveSeries = {},
                            )
                            Box(Modifier.weight(1f)) {
                                LibraryScreen(
                                    selectedSource = SourceType.GRIMMORY, browseContextKey = "sample", items = books,
                                    viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                                    totalItemCount = books.size, onItemSelected = { opened = it },
                                    progressByItemId = progress, gridCellSizeDp = size.intValue,
                                    topContent = if (!shelves.hasContent) null else { metrics ->
                                        LibraryShelvesTopSlot(
                                            "sample", true, shelves, metrics,
                                            itemActionContext = LibraryItemActionContext(onOpenItemPage = { details = it }),
                                            coverImageUrlProvider = { _, _ -> null }, onCoverVisible = { _, _ -> },
                                            onItemSelected = { opened = it }, onBrowseShelf = { browse = it },
                                            selection = selection, readingTimeLeftMillis = { _, _ -> 3_600_000L },
                                        )
                                    },
                                )
                            }
                            LibraryDock(TopLevelDestination.Library, {}, {}, true, null)
                        }
                    }
                }
            }
        }
    }

    private fun checkHome(count: Int) {
        rule.onRoot().captureLoop("home")
        if (count == 0) {
            rule.onNodeWithText("Hide shelves").assertDoesNotExist()
            return
        }
        rule.onNodeWithContentDescription("Details").assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(books.first(), details) }
        rule.onNodeWithText("Continue reading").performClick()
        rule.runOnIdle { assertEquals(books.first(), opened) }
        if (count == 1) {
            rule.onNodeWithText("In progress").assertDoesNotExist()
            return
        }
        rule.runOnIdle { size.intValue = 96 }
        rule.onRoot().captureLoop("small")
        rule.onNodeWithText("Finished").performScrollTo().performClick()
        rule.onNodeWithText("Finished").assertIsSelected()
        rule.onNodeWithText("Hide shelves").performScrollTo().performClick()
        rule.onNodeWithContentDescription("Details").assertDoesNotExist()
        rule.onRoot().captureLoop("focus")
        rule.onNodeWithText("Show shelves").performClick()
        rule.onNodeWithText("Finished").assertIsSelected()
        rule.onNodeWithText("See all").performClick()
        rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.RecentlyFinished, browse) }
        if (InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration.screenWidthDp >= 840) {
            rule.onNodeWithText("Local").performClick().assertIsSelected()
            rule.runOnIdle { assertEquals(SourceNavigationDestination.Source(SourceType.LOCAL), rail.value) }
        }
    }
}
