package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.ReadingHeaderHost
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
import java.io.File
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
        // The Compose test clock cancels infinite transitions in auto-advance mode.
        rule.mainClock.autoAdvance = false
        showHome(mode, shelves)
        rule.mainClock.advanceTimeBy(500)
        checkHome(count)
    }

    @Test
    fun blackCoverReflectsNeutralLightAcrossTheHeader() {
        val cache = InstrumentationRegistry.getInstrumentation().targetContext.cacheDir
        val file = File.createTempFile("black-cover", ".png", cache)
        try {
            val jacket = Bitmap.createBitmap(120, 180, Bitmap.Config.ARGB_8888)
            jacket.eraseColor(Color.BLACK)
            file.outputStream().use { check(jacket.compress(Bitmap.CompressFormat.PNG, 100, it)) }
            val book = books.first().copy(coverUrl = Uri.fromFile(file).toString())
            val reading = ContinueReadingShelfItem(book, ItemProgressSummary("Resume", 0.33f, 66, 200))
            rule.mainClock.autoAdvance = false
            showHome(
                ThemeMode.Graphite,
                LibraryShelvesState(continueReading = listOf(reading)),
                catalog = listOf(book) + books.drop(1),
            )
            rule.mainClock.advanceTimeBy(500)
            // Coil decodes asynchronously. Inspect the gutter at several heights to exclude
            // both the dark page and the more saturated theme used while the image loads.
            rule.waitUntil(timeoutMillis = 15_000) {
                rule.mainClock.advanceTimeBy(100)
                val card = rule.onNodeWithTag("library-reading-card").fetchSemanticsNode().boundsInRoot
                val image = rule.onRoot().captureToImage().asAndroidBitmap()
                val x = (card.left.toInt() - 3).coerceAtLeast(1)
                (1..4).all { step ->
                    val pixel = image.getPixel(x, (card.bottom * step / 5).toInt())
                    val channels = listOf(Color.red(pixel), Color.green(pixel), Color.blue(pixel))
                    channels.min() > 100 && channels.max() - channels.min() < 45
                }
            }
            rule.onRoot().captureLoop("black-cover")
            rule.mainClock.advanceTimeBy(1700)
            rule.onRoot().captureLoop("black-cover-later")
        } finally {
            file.delete()
        }
    }

    @Test
    fun checkingStillAllowsReading() {
        connectivity.value = SourceConnectivityState.Checking
        showHome(ThemeMode.Graphite, LibraryShelvesState(
            continueReading = books.take(4).map {
                ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200))
            },
        ))
        rule.onNodeWithText("Checking").assertIsDisplayed()
        rule.onRoot().captureLoop("checking")
        rule.onNodeWithTag("library-reading-card").performClick()
        rule.runOnIdle {
            assertEquals(books.first(), opened)
            connectivity.value = SourceConnectivityState.Online
        }
        rule.onNodeWithText("Checking").assertDoesNotExist()
    }

    @Test
    fun oneActiveBook() {
        showHome(
            ThemeMode.Graphite,
            LibraryShelvesState(
                continueReading = listOf(ContinueReadingShelfItem(books.first(), ItemProgressSummary("Resume", 0.33f, 66, 200))),
                recentlyFinished = emptyList(),
            ),
        )
        rule.onNodeWithContentDescription("Details").assertIsDisplayed()
        rule.onNodeWithText("Only one book in progress.").assertIsDisplayed()
        rule.onRoot().captureLoop("single")
    }

    @Test
    fun finishedWithoutActiveBooks() {
        showHome(
            ThemeMode.Graphite,
            LibraryShelvesState(
                continueReading = emptyList(),
                recentlyFinished = listOf(
                    RecentlyFinishedShelfItem(books.last(), ItemProgressSummary("Finished", 1f, 200, 200, isFinished = true)),
                ),
            ),
        )
        rule.onNodeWithContentDescription("Details").assertDoesNotExist()
        rule.onRoot().captureLoop("inactive")
        rule.onNodeWithText("See all").performClick()
        rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.RecentlyFinished, browse) }
    }

    private var opened: ReadableItem? = null
    private var details: ReadableItem? = null
    private var browse: LibraryShelfBrowserKind? = null
    private val size = mutableIntStateOf(176)
    private val connectivity = mutableStateOf(SourceConnectivityState.Unknown)
    private val active = mutableStateOf(true)
    private val rail = mutableStateOf<SourceNavigationDestination>(SourceNavigationDestination.Source(SourceType.GRIMMORY))

    private fun showHome(mode: ThemeMode, shelves: LibraryShelvesState, catalog: List<ReadableItem> = books) {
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
                        ReadingHeaderHost(Modifier.weight(1f)) {
                            Column {
                                Box(Modifier.weight(1f)) {
                                    LibraryScreen(
                                        contentTopInset = AppTopBarDefaults.contentInset,
                                        selectedSource = SourceType.GRIMMORY, browseContextKey = "sample", items = catalog,
                                        viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                                        totalItemCount = catalog.size, onItemSelected = { opened = it },
                                        filterPanels = listOf(LibraryFilterPanel.Format),
                                        filterFacets = LibraryFilterFacets(formats = listOf(FormatType.PDF, FormatType.EPUB)),
                                        progressByItemId = progress, gridCellSizeDp = size.intValue,
                                        topContent = if (!shelves.hasContent) null else { metrics ->
                                            LibraryShelvesTopSlot(
                                                "sample", true, shelves, metrics,
                                                itemActionContext = LibraryItemActionContext(onOpenItemPage = { details = it }),
                                                coverImageUrlProvider = { item, _ -> item.coverUrl }, onCoverVisible = { _, _ -> },
                                                onItemSelected = { opened = it }, onBrowseShelf = { browse = it },
                                                selection = selection, readingTimeLeftMillis = { _, _ -> 3_600_000L },
                                            )
                                        },
                                    )
                                }
                                LibraryDock(TopLevelDestination.Library, {}, {}, true, null)
                            }
                            LibraryTopBar(
                                selectedSource = SourceType.GRIMMORY, sourceConnectivity = connectivity.value,
                                searchQuery = "", contextTitle = null, onSourceConnectivityClick = {},
                                onDrawerClick = if (sourceNavigationUsesRail()) null else ({}), onSearchQueryChanged = {},
                                downloadsButtonState = DownloadsButtonState(), onDownloadsClick = {},
                                onImportLocalFileClick = {}, onLeaveSeries = {},
                            )
                        }
                    }
                }
            }
        }
    }

    private fun checkHome(count: Int) {
        rule.onRoot().captureLoop("home")
        if (InstrumentationRegistry.getArguments().getString("capture") == "true") {
            rule.mainClock.advanceTimeBy(1700)
            rule.onRoot().captureLoop("home-later")
        }
        rule.mainClock.autoAdvance = true
        if (count == 0) {
            rule.onNodeWithText("Hide shelves").assertDoesNotExist()
            return
        }
        if (InstrumentationRegistry.getArguments().getString("wide") == "true") {
            rule.onNodeWithContentDescription("Filters").performClick()
            rule.onNodeWithContentDescription("Hide filters").assertIsDisplayed()
            rule.onNodeWithTag("library-reading-card").assertIsDisplayed()
            rule.onRoot().captureLoop("wide-filters")
            rule.onNodeWithContentDescription("Hide filters").performClick()
        }
        rule.onNodeWithContentDescription("Details").assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(books.first(), details) }
        rule.onNodeWithText("Continue reading").assertIsDisplayed()
        rule.onNode(hasText("Continue reading") and SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading))
            .assertIsDisplayed()
        rule.onNodeWithTag("library-reading-card").performClick()
        rule.runOnIdle { assertEquals(books.first(), opened) }
        if (count == 1) {
            rule.onNodeWithText("In progress").assertIsSelected()
            rule.onNodeWithText("Only one book in progress.").assertIsDisplayed()
            return
        }
        rule.runOnIdle { size.intValue = 96 }
        rule.onRoot().captureLoop("small")
        rule.onNodeWithText("Finished").performScrollTo().performClick()
        rule.onNodeWithText("Finished").assertIsSelected()
        val hide = rule.onNodeWithContentDescription("Hide shelves")
        if (rule.onAllNodesWithContentDescription("Hide shelves").fetchSemanticsNodes().isEmpty()) {
            rule.onNodeWithText("Hide shelves").performScrollTo().performClick()
        } else {
            hide.performClick()
        }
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
