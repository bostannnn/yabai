package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.buildContextualLibraryFilterFacets
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileBook
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.ReadingHeaderHost
import com.example.unifiedreader.feature.library.libraryListSlidesUp
import com.example.unifiedreader.feature.library.shelves.ContinueReadingShelfItem
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.navigation.LibrarySourcePicker
import com.example.unifiedreader.feature.navigation.SourceNavigationDestination
import com.example.unifiedreader.feature.navigation.SourceNavigationRail
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesDock
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesRail
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppNavigationRailDefaults
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.LocalAppGlassState
import com.example.unifiedreader.ui.components.appGlassSource
import com.example.unifiedreader.ui.components.rememberAppGlassState
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

internal fun loopLibraryBooks() = listOf(
    "The Salt Orchard", "A Summer Atlas", "Ochre", "Night Crossing", "Juniper", "Low Tide",
    "In the City", "Winter Birds", "Blue Mountain", "Evening", "The Silent Shore", "Homecoming",
).mapIndexed { index, name ->
    ReadableItem(
        id = "book-$index", sourceType = SourceType.GRIMMORY, libraryId = "test", remoteId = "$index",
        title = name, format = FormatType.PDF, bookMetadata = BookMetadata(author = "Mira Kalden"),
    )
}

internal fun loopLibraryPile(entries: List<ContinueReadingShelfItem>) = LibraryPile(
    books = entries.map { (item, progress) ->
        LibraryPileBook(
            LibraryPileEntry(item, progress, progress.lastReadAtEpochMillis),
            timeLeftMillis = java.util.concurrent.TimeUnit.HOURS.toMillis(1),
        )
    },
)

class LoopShelvesTest {
    @get:Rule val rule = createComposeRule()

    private val books = loopLibraryBooks()
    private val reading get() = rule.onNode(hasContentDescription("In progress") and !isToggleable())
    private val number get() = rule.onNode(
        SemanticsMatcher("the number in progress") { node ->
            node.config.getOrNull(SemanticsProperties.ContentDescription)?.any { Regex("\\d+ in progress").matches(it) } == true
        },
    )

    @Test
    fun sourcePickerRowsRemainSeparateAndSelectTheRequestedSource() {
        var chosen: SourceType? = null
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                LibrarySourcePicker(
                    sources = listOf(SourceType.GRIMMORY, SourceType.LOCAL),
                    selected = SourceType.GRIMMORY, items = books, cover = { _, _ -> },
                    onSelect = { chosen = it }, onAdd = { error("Opened Add instead of the source") },
                    onOrder = { error("Opened Order instead of the source") }, onDismiss = {},
                )
            }
        }
        val rows = listOf("Grimmory", "Local", "Add a server", "Source order").map {
            rule.onNodeWithText(it).assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        }
        assertTrue(rows.zipWithNext().all { (above, below) -> above.bottom <= below.top })
        rule.onNodeWithText("Local").performClick()
        rule.waitUntil(5_000) { chosen == SourceType.LOCAL }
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
        )
        rule.mainClock.autoAdvance = false
        showHome(mode, shelves)
        rule.mainClock.advanceTimeBy(500)
        checkHome(count)
    }

    @Test
    fun pileOpensDetailsAndTheNumberFiltersTheList() {
        val entries = books.take(4).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        showHome(ThemeMode.Graphite, LibraryShelvesState(continueReading = entries))
        reading.performSemanticsAction(SemanticsActions.SetProgress) { it(1f) }
        reading.performSemanticsAction(SemanticsActions.OnLongClick)
        rule.runOnIdle { assertEquals(books[1], details) }
        number.performClick()
        rule.runOnIdle { assertEquals(setOf(LibraryReadingStatus.IN_PROGRESS), filters.readingStatuses) }
        rule.onRoot().captureLoop("single-shelf")
        rule.waitForIdle()
        // The books in progress are the list's now, so the pile and its pane are gone.
        rule.onNodeWithContentDescription("Hide reading pane").assertDoesNotExist()
        number.assertDoesNotExist()
    }

    @Test
    fun tabletShelfControlSurvivesScroll() {
        val shelf = books.take(4).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        val catalog = List(80) { books[it % books.size].copy(id = "grid-$it") }
        showHome(ThemeMode.HighContrast, LibraryShelvesState(continueReading = shelf), catalog)
        val hide = rule.onNodeWithContentDescription("Hide reading pane")
        val initial = hide.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.onRoot().captureLoop("tablet-top")
        val grid = rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasTestTag("library-grid-card-grid-0")))
        grid.performScrollToIndex(45)
        assertEquals(initial, hide.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        rule.onRoot().captureLoop("tablet-scrolled")
        hide.performClick()
        val show = rule.onNodeWithContentDescription("Show reading pane").assertIsDisplayed()
        assertEquals(initial, show.fetchSemanticsNode().boundsInRoot)
        show.performClick()
        hide.assertIsDisplayed()
    }

    @Test
    fun catalogSizesKeepLongTranslatedTitlesAndMoreAvailable() {
        val sample = books.first().copy(title = "Остров на краю большого тихого океана и другие рассказы")
        showHome(ThemeMode.Graphite, null, listOf(sample) + books.drop(1))
        val first = hasTestTag("library-grid-card-book-0")
        for (dp in listOf(70, 96, 140, 176, 240)) {
            rule.runOnIdle { size.intValue = dp }
            rule.onNode(first).assertIsDisplayed()
            rule.onNode(hasAnyAncestor(first) and hasContentDescription("More actions")).assertIsDisplayed()
            rule.onRoot().captureLoop("grid-$dp")
        }
    }

    @Test
    fun blackCoverKeepsThePaneNeutral() {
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
            // The edge stays slate when the black jacket loads.
            rule.waitUntil(timeoutMillis = 15_000) {
                rule.mainClock.advanceTimeBy(100)
                val pane = rule.onNodeWithTag("library-pane").fetchSemanticsNode().boundsInRoot
                val image = rule.onRoot().captureToImage().asAndroidBitmap()
                (1..4).all { step ->
                    val pixel = image.getPixel(pane.left.toInt() + 3, (pane.top + pane.height * step / 5).toInt())
                    val channels = listOf(Color.red(pixel), Color.green(pixel), Color.blue(pixel))
                    channels.min() > 0 && channels.max() < SlateBrightnessLimit && channels.max() - channels.min() < SlateSpreadLimit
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
        reading.performClick()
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
            ),
        )
        rule.onNodeWithContentDescription("Details").assertIsDisplayed()
        reading.assertIsDisplayed()
        number.assertDoesNotExist()
        rule.onRoot().captureLoop("single")
    }

    @Test
    fun finishedWithoutActiveBooks() {
        val finished = ItemProgressSummary("Finished", 1f, 200, 200, isFinished = true)
        showHome(ThemeMode.Graphite, LibraryShelvesState(), finished = mapOf(books.last().id to finished))
        assertNoPane()
        rule.onNodeWithContentDescription("Details").assertDoesNotExist()
        rule.onRoot().captureLoop("inactive")
    }

    private var opened: ReadableItem? = null
    private var searchOpened = false
    private var details by mutableStateOf<ReadableItem?>(null)
    private val size = mutableIntStateOf(176)
    private val connectivity = mutableStateOf(SourceConnectivityState.Unknown)
    private val rail = mutableStateOf<SourceNavigationDestination>(SourceNavigationDestination.Source(SourceType.GRIMMORY))

    private val filterPanels = listOf(
        LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre, LibraryFilterPanel.Library, LibraryFilterPanel.Format,
    )
    private val refreshState = LibraryRefreshTopBarState(isVisible = true, isEnabled = true)
    private var filters by mutableStateOf(LibraryFilterState())
    private var savedFilters: LibraryFilterState? = null
    private val titles = mapOf("collected" to "Collected works", "fiction" to "Fiction")
    private val filterPool = listOf(
        listOf("Fantasy", "Historical"), listOf("Science Fiction", "Mystery"), listOf("Literary Fiction", "Essays"),
        listOf("Fantasy", "Science Fiction"), listOf("Science Fiction"), listOf("Fantasy"), listOf("Western"),
        listOf("Fantasy", "Adventure"), listOf("Mystery", "Travel"), listOf("Mystery", "Thriller"),
        listOf("Historical", "Drama"), listOf("Literary Fiction", "Memoir"),
    ).mapIndexed { index, genres ->
        val book = books[index]
        book.copy(
            libraryId = if (index in listOf(0, 3, 7, 9, 10)) "collected" else "fiction",
            bookMetadata = book.bookMetadata?.copy(genres = genres),
        )
    }
    private fun showHome(
        mode: ThemeMode,
        shelves: LibraryShelvesState?,
        catalog: List<ReadableItem> = books,
        finished: Map<String, ItemProgressSummary> = emptyMap(),
    ) {
        if (shelves != null) {
            val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
            val width = config.screenWidthDp.dp - AppNavigationRailDefaults.width
            assumeTrue("a tablet on its side", !libraryListSlidesUp(width, config.screenHeightDp.dp, config.fontScale))
        }
        val pile = shelves?.let { loopLibraryPile(it.continueReading) }
        val progress = shelves?.continueReading.orEmpty().associate { it.item.id to it.progress } + finished
        val inProgress = progress.filterValues { !it.isFinished }.keys
        rule.setContent {
            UnifiedReaderTheme(mode) {
                val facets = buildContextualLibraryFilterFacets(filterPool, filters, readingStatusProvider = { item ->
                    when (item.id) {
                        in inProgress -> LibraryReadingStatus.IN_PROGRESS
                        in finished -> LibraryReadingStatus.FINISHED
                        else -> LibraryReadingStatus.NOT_STARTED
                    }
                })
                val scrolled = androidx.compose.runtime.remember { mutableStateOf(false) }
                CompositionLocalProvider(LocalAppGlassState provides rememberAppGlassState()) {
                    Row(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                        if (sourceNavigationUsesRail()) {
                            SourceNavigationRail(
                                listOf(SourceType.GRIMMORY, SourceType.LOCAL), rail.value, { rail.value = it }, showAddSource = true,
                            )
                        }
                        ReadingHeaderHost(Modifier.weight(1f)) {
                            LibraryViewport(
                                floating = sourceNavigationUsesDock(),
                                bottomBar = { LibraryDock(TopLevelDestination.Library, {}, true, null) },
                            ) { viewport, _ ->
                                Box(Modifier.fillMaxSize().padding(viewport).appGlassSource()) {
                                    LibraryScreen(
                                        contentTopInset = AppTopBarDefaults.contentInset, onScrolledChanged = { scrolled.value = it },
                                        selectedSource = SourceType.GRIMMORY, browseContextKey = "sample",
                                        items = if (filters.readingStatuses.isEmpty()) catalog else {
                                            catalog.filter { it.id in inProgress }
                                        },
                                        viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                                        totalItemCount = catalog.size, onItemSelected = { opened = it },
                                        filterPanels = filterPanels, filterFacets = facets, libraryTitlesById = titles,
                                        filterPool = filterPool, onSaveFiltersAsList = { savedFilters = it },
                                        filterState = filters, onFilterStateChanged = { filters = it },
                                        onClearFilters = { filters = LibraryFilterState() },
                                        progressByItemId = progress, gridCellSizeDp = size.intValue,
                                        onOpenItemPage = { details = it },
                                        pile = pile, pileBeside = true,
                                    )
                                }
                            }
                            TestBar(scrolled.value, catalog.size)
                        }
                    }
                }
            }
        }
        if (!shelves?.continueReading.isNullOrEmpty()) rule.onNodeWithTag("library-pane").assertIsDisplayed()
    }

    /** With nothing in progress the list has the whole width beside the rail: no pane, no strip and no button for them. */
    private fun assertNoPane() {
        rule.onNodeWithTag("library-pane").assertDoesNotExist()
        rule.onNodeWithContentDescription("Hide reading pane").assertDoesNotExist()
        rule.onNodeWithContentDescription("Show reading pane").assertDoesNotExist()
        rule.onNodeWithTag("library-grid-card-book-0").assertIsDisplayed()
    }

    @Composable
    private fun TestBar(scrolled: Boolean, count: Int) {
        LibraryTopBar(
            selectedSource = SourceType.GRIMMORY, sourceConnectivity = connectivity.value, scrolled = scrolled,
            searchQuery = "", contextTitle = null, onSourceConnectivityClick = {},
            onSearchFieldClick = { searchOpened = true }, onSearchQueryChanged = {},
            onDrawerClick = if (sourceNavigationUsesRail()) null else ({}),
            refreshState = refreshState,
            downloadSelectionState = LibraryDownloadSelectionTopBarState(selectableCount = count),
            showSelectionTip = true, downloadsButtonState = DownloadsButtonState(), onDownloadsClick = {},
            onImportLocalFileClick = {}, onLeaveSeries = {},
        )
    }

    private fun checkHomeFilters() {
        if (InstrumentationRegistry.getArguments().getString("wide") == "true") {
            val first = rule.onNodeWithTag("library-grid-card-book-0").fetchSemanticsNode().boundsInRoot
            rule.onNodeWithContentDescription("Filters").performClick()
            rule.onNodeWithContentDescription("Close filters").assertIsDisplayed()
            // The books beside the list stay where they are, behind the sheet.
            reading.assertExists()
            rule.onNodeWithText("Save as list").assertDoesNotExist()
            rule.onNode(isDialog()).captureLoop("wide-filters")
            checkActiveFilters()
            rule.onNodeWithContentDescription("Close filters").performClick()
            reading.assertIsDisplayed()
            assertEquals(first, rule.onNodeWithTag("library-grid-card-book-0").fetchSemanticsNode().boundsInRoot)
        }
    }

    private fun joinedTablet(): Boolean {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        return config.screenWidthDp == 1280 && config.screenWidthDp > config.screenHeightDp && config.fontScale == 1f
    }

    private fun checkActiveFilters() {
        rule.onNode(hasText("In progress") and SemanticsMatcher.keyIsDefined(SemanticsProperties.ToggleableState)).performClick()
        rule.runOnIdle { assertTrue(LibraryReadingStatus.IN_PROGRESS in filters.readingStatuses) }
        rule.onNodeWithText("Clear all").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("wide-filters-active")
        // Keeping them as a list closes the sheet.
        rule.onNodeWithText("Save as list").assertIsEnabled().performClick()
        rule.runOnIdle { assertEquals(filters, savedFilters) }
        rule.onNodeWithContentDescription("Filters").performClick()
        rule.onNodeWithText("Clear all").performClick()
        rule.runOnIdle { assertTrue(filters.isEmpty) }
    }

    private fun captureWindow(name: String) {
        if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        rule.mainClock.advanceTimeBy(600)
        rule.waitForIdle()
        instrumentation.waitForIdleSync()
        var frame: Bitmap? = null
        rule.waitUntil(timeoutMillis = 20_000) {
            frame = instrumentation.uiAutomation.takeScreenshot()
            frame != null
        }
        val image = requireNotNull(frame)
        instrumentation.targetContext.cacheDir.resolve("$name.png").outputStream().use {
            image.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }

    private fun checkHome(count: Int) {
        rule.onRoot().captureLoop("home")
        if (InstrumentationRegistry.getArguments().getString("capture") == "true") {
            rule.mainClock.advanceTimeBy(1700)
            rule.onRoot().captureLoop("home-later")
            captureWindow("home-device")
        }
        rule.mainClock.autoAdvance = true
        if (count == 0) {
            assertNoPane()
            return
        }
        checkHomeFilters()
        rule.onNodeWithContentDescription("Details").assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(books.first(), details) }
        assertEquals("Continue", reading.fetchSemanticsNode().config[SemanticsActions.OnClick].label)
        reading.assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(books.first(), opened) }
        if (count == 1) {
            number.assertDoesNotExist()
            return
        }
        checkPaneControls()
        rule.runOnIdle { size.intValue = 96 }
        rule.onRoot().captureLoop("small")
        captureWindow("small-device")
        rule.onNodeWithContentDescription("Hide reading pane").performClick()
        rule.onNodeWithContentDescription("Show reading pane").performClick()
        reading.assertIsDisplayed()
        rule.onNodeWithText("Local").performClick().assertIsSelected()
        rule.runOnIdle { assertEquals(SourceNavigationDestination.Source(SourceType.LOCAL), rail.value) }
    }

    private fun checkPaneControls() {
        val hide = rule.onNodeWithContentDescription("Hide reading pane")
        val position = hide.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        if (InstrumentationRegistry.getArguments().getString("wide") == "true") {
            val search = rule.onNodeWithTag("library-search-field").fetchSemanticsNode().boundsInRoot
            val filters = rule.onNodeWithContentDescription("Filters").fetchSemanticsNode().boundsInRoot
            assertTrue(search.right <= filters.left)
            assertEquals(filters.center.y, search.center.y, 1f)
            rule.onNodeWithTag("library-search-field").performClick()
            rule.runOnIdle { assertTrue(searchOpened) }
            if (joinedTablet()) {
                assertTrue(position.right < search.left)
                assertEquals(position.center.y, search.center.y, 1f)
                val pane = rule.onNodeWithTag("library-pane").fetchSemanticsNode().boundsInRoot
                val first = rule.onNodeWithTag("library-grid-card-book-0").fetchSemanticsNode().boundsInRoot
                assertTrue(pane.right <= first.left)
            }
        }
        rule.onNodeWithContentDescription("More options").performClick()
        rule.onNodeWithText("Import a file").assertIsDisplayed()
        rule.onNodeWithText("Sort and display").assertIsDisplayed()
        if (InstrumentationRegistry.getArguments().getString("capture") == "true") {
            captureWindow("options")
        }
        rule.onNodeWithText("Hide reading pane").performClick()
        rule.onNodeWithContentDescription("Show reading pane").performClick()
        hide.performClick()
        rule.onNodeWithContentDescription("Details").assertDoesNotExist()
        rule.onRoot().captureLoop("focus")
        val restore = rule.onNodeWithContentDescription("Show reading pane").assertIsDisplayed()
        assertEquals(position, restore.fetchSemanticsNode().boundsInRoot)
        restore.performClick()
    }
}

private const val SlateBrightnessLimit = 140
private const val SlateSpreadLimit = 45
