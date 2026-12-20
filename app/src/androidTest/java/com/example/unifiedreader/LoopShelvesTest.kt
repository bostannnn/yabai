package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import androidx.compose.foundation.layout.padding
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesDock
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.isDialog
import com.example.unifiedreader.feature.library.shelves.NextInSeriesShelfItem
import androidx.compose.ui.geometry.Offset
import com.example.unifiedreader.ui.components.LocalAppGlassState
import com.example.unifiedreader.ui.components.appGlassSource
import com.example.unifiedreader.ui.components.rememberAppGlassState
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.buildContextualLibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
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
import com.example.unifiedreader.feature.navigation.LibrarySourcePicker
import com.example.unifiedreader.feature.navigation.SourceNavigationDestination
import com.example.unifiedreader.feature.navigation.SourceNavigationRail
import com.example.unifiedreader.feature.navigation.sourceNavigationUsesRail
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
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
class LoopShelvesTest {
    @get:Rule val rule = createComposeRule()

    private val books = loopLibraryBooks()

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
    fun shelfOverlayOpensDetailsAndSingleHeadingOpensTheWholeShelf() {
        val entries = books.take(4).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        showHome(ThemeMode.Graphite, LibraryShelvesState(continueReading = entries))
        val strip = hasTestTag("shelf-strip-InProgress")
        val menu = rule.onAllNodes(hasAnyAncestor(strip) and hasContentDescription("More actions"))[0]
        menu.performScrollTo().assertIsDisplayed()
        val bounds = menu.fetchSemanticsNode().boundsInRoot
        val top = rule.onNode(strip).fetchSemanticsNode().boundsInRoot.top
        assertEquals(top, bounds.top, 2f)
        menu.performClick()
        rule.runOnIdle { assertEquals(books[1], details) }
        rule.onNodeWithText("In progress").performClick()
        rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.ContinueReading, browse) }
        rule.onRoot().captureLoop("single-shelf")
    }

    @Test
    fun tabletShelfControlSurvivesScroll() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        org.junit.Assume.assumeTrue(config.screenWidthDp >= 840 && config.screenWidthDp > config.screenHeightDp)
        val shelf = books.take(4).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        val catalog = List(80) { books[it % books.size].copy(id = "grid-$it") }
        showHome(ThemeMode.HighContrast, LibraryShelvesState(continueReading = shelf), catalog)
        val hide = rule.onNodeWithContentDescription("Hide shelves")
        val initial = hide.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.onRoot().captureLoop("tablet-top")
        // The large-type layout puts the grid below the reading card in one scroll view.
        val gridContent = hasTestTag("library-grid-card-grid-0") or hasTestTag("library-reading-card")
        val grids = rule.onAllNodes(hasScrollToIndexAction() and hasAnyDescendant(gridContent))
        val grid = if (grids.fetchSemanticsNodes().size == 1) grids[0]
            else rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasTestTag("library-grid-card-grid-0")))
        grid.performScrollToIndex(45)
        assertEquals(initial, hide.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        rule.onRoot().captureLoop("tablet-scrolled")
        hide.performClick()
        val show = rule.onNodeWithContentDescription("Show shelves").assertIsDisplayed()
        assertEquals(initial, show.fetchSemanticsNode().boundsInRoot)
        show.performClick()
        hide.assertIsDisplayed()
    }

    @Test
    fun floatingDockFollowsVerticalDrag() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        org.junit.Assume.assumeTrue(config.screenWidthDp < 600 && config.screenHeightDp >= 480)
        val shelf = books.take(7).mapIndexed { index, book ->
            val pages = 66 + index * 12
            ContinueReadingShelfItem(book, ItemProgressSummary("Resume", pages / 200f, pages, 200))
        }
        showHome(
            ThemeMode.Graphite,
            LibraryShelvesState(
                continueReading = shelf,
                recentlyFinished = listOf(
                    RecentlyFinishedShelfItem(books.last(), ItemProgressSummary("Finished", 1f, 200, 200, isFinished = true)),
                ),
            ),
        )
        val dock = rule.onNodeWithContentDescription("Library")
        val grid = rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasTestTag("library-reading-card")))
        val initial = dock.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.onRoot().captureLoop("phone-expanded")
        checkCatalogClearance()
        grid.performTouchInput { swipe(center, center - Offset(0f, height * 0.40f), 800) }
        dock.assertIsNotDisplayed()
        rule.onRoot().captureLoop("phone-hidden")
        grid.performTouchInput { swipe(center, center + Offset(0f, height * 0.14f), 500) }
        assertEquals(initial, dock.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        rule.onRoot().captureLoop("phone-returned")
    }

    @Test
    fun dockClearsLastBookAfterScroll() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        org.junit.Assume.assumeTrue(config.screenWidthDp < 600 && config.screenHeightDp >= 480)
        val shelf = books.take(4).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        showHome(ThemeMode.Graphite, LibraryShelvesState(continueReading = shelf))
        val card = rule.onNodeWithTag("library-reading-card")
        val grid = rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasTestTag("library-reading-card")))
        rule.onRoot().captureLoop("depth-start")
        card.performTouchInput { down(center) }
        rule.mainClock.advanceTimeBy(250)
        rule.onRoot().captureLoop("depth-press")
        card.performTouchInput { cancel() }
        card.performTouchInput { swipe(center, center - Offset(0f, height * 0.39f), 800) }
        rule.onRoot().captureLoop("depth-partial")
        // Return to the top before probing the last row with the dock expanded.
        grid.performScrollToIndex(0)
        rule.onNodeWithContentDescription("Library").assertIsDisplayed()
        grid.performScrollToIndex(1)
        rule.onRoot().captureLoop("depth-grid")
        rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasTestTag("library-grid-card-book-0")))
            .performScrollToIndex(books.size)
        rule.onRoot().captureLoop("depth-end")
        val last = rule.onNodeWithTag("library-grid-card-book-11").assertIsDisplayed()
        val dock = rule.onNodeWithContentDescription("Library").assertIsDisplayed().fetchSemanticsNode()
        check(last.fetchSemanticsNode().boundsInRoot.bottom <= dock.boundsInRoot.top)
        val back = rule.onNodeWithTag("library-back-to-top").assertIsDisplayed().fetchSemanticsNode()
        check(last.fetchSemanticsNode().boundsInRoot.bottom <= back.boundsInRoot.top)
        rule.onNodeWithText("Homecoming").assertIsDisplayed()
        last.performClick()
        rule.runOnIdle { assertEquals(books.last(), opened) }
    }

    @Test
    fun bookDetailsReturnToBannerAndScrolledGridOnBack() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        org.junit.Assume.assumeTrue(config.screenWidthDp < 600 && config.screenHeightDp >= 480)
        val shelf = books.take(4).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        showHome(ThemeMode.Graphite, LibraryShelvesState(continueReading = shelf), showDetails = true)
        val banner = rule.onNodeWithTag("library-reading-card")
        val original = banner.fetchSemanticsNode().boundsInRoot
        rule.onNodeWithContentDescription("Details").performClick()
        backFromBook(books.first())
        assertEquals(original, banner.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(hasTestTag("library-reading-card")))
            .performScrollToIndex(1)
        val tag = "library-grid-card-book-0"
        val tile = rule.onNodeWithTag(tag)
        val position = tile.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val more = rule.onNode(hasAnyAncestor(hasTestTag(tag)) and hasContentDescription("More actions"))
        more.performTouchInput { longClick() }
        rule.onNodeWithText("Book details").assertIsDisplayed()
        rule.onNodeWithText("Read").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("grid-actions")
        androidx.test.espresso.Espresso.pressBack()
        rule.onNodeWithText("Book details").assertDoesNotExist()
        more.performClick()
        backFromBook(books.first())
        assertEquals(position, tile.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        tile.performClick()
        rule.runOnIdle { assertEquals(books.first(), opened) }
    }

    @Test
    fun shelfStripsRememberIndependentPositionsAndSeeAllUsesTheSelectedShelf() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        org.junit.Assume.assumeTrue(config.screenWidthDp < 600 && config.fontScale == 1f)
        val active = books.take(7).map { ContinueReadingShelfItem(it, ItemProgressSummary("Resume", 0.33f, 66, 200)) }
        val shelves = LibraryShelvesState(
            continueReading = active,
            nextInSeries = books.drop(7).take(4).mapIndexed { index, item ->
                NextInSeriesShelfItem(item, books[index], 1L)
            },
            recentlyFinished = listOf(
                RecentlyFinishedShelfItem(books.last(), ItemProgressSummary("Finished", 1f, 200, 200, isFinished = true)),
            ),
        )
        showHome(ThemeMode.Graphite, shelves)
        fun offset(tab: String) = rule.onNodeWithTag("shelf-strip-$tab").fetchSemanticsNode()
            .config[SemanticsProperties.HorizontalScrollAxisRange].value()
        rule.onNodeWithText("In progress").assertIsSelected()
        rule.onNodeWithText("Up next").assertIsDisplayed()
        finishedTab().assertIsDisplayed()
        rule.onRoot().captureLoop("shelf-tabs")
        rule.onNodeWithTag("shelf-strip-InProgress").performTouchInput { swipeLeft() }
        val activeOffset = offset("InProgress")
        assertTrue(activeOffset > 0f)
        rule.onNodeWithText("Up next").performClick().assertIsSelected()
        assertEquals(0f, offset("UpNext"), 1f)
        rule.onRoot().captureLoop("shelf-up-next")
        rule.onNodeWithText("See all").performClick()
        rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.NextInSeries, browse) }
        finishedTab().performClick().assertIsSelected()
        rule.onRoot().captureLoop("shelf-finished")
        rule.onNodeWithText("In progress").performClick()
        assertEquals(activeOffset, offset("InProgress"), 1f)
        rule.onNodeWithContentDescription("Hide shelves").performClick()
        rule.onNodeWithContentDescription("Show shelves").performClick()
        assertEquals(activeOffset, offset("InProgress"), 1f)
    }

    @Test
    fun catalogSizesKeepLongTranslatedTitlesAndMoreAvailable() {
        val sample = books.first().copy(title = "Остров на краю большого тихого океана и другие рассказы")
        showHome(ThemeMode.Graphite, LibraryShelvesState(), listOf(sample) + books.drop(1))
        val first = hasTestTag("library-grid-card-book-0")
        for (dp in listOf(70, 96, 140, 176, 240)) {
            rule.runOnIdle { size.intValue = dp }
            rule.onNode(first).assertIsDisplayed()
            rule.onNode(hasAnyAncestor(first) and hasContentDescription("More actions")).assertIsDisplayed()
            rule.onRoot().captureLoop("grid-$dp")
        }
    }

    private fun backFromBook(book: ReadableItem) {
        rule.onNodeWithContentDescription("Close book page").assertIsDisplayed()
        rule.runOnIdle { assertEquals(book, details) }
        androidx.test.espresso.Espresso.pressBack()
        rule.waitUntil(5_000) { details == null }
        rule.onNodeWithContentDescription("Close book page").assertDoesNotExist()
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
                // On landscape tablets only the rounded reading card carries the ambient
                // color. The phone header extends through the outer gutter and toolbar.
                val pane = card.width < image.width / 2f
                val x = (card.left.toInt() + if (pane) 3 else -3).coerceAtLeast(1)
                val top = if (pane) card.top else 0f
                (1..4).all { step ->
                    val pixel = image.getPixel(x, (top + (card.bottom - top) * step / 5).toInt())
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
    private var searchOpened = false
    private var details by mutableStateOf<ReadableItem?>(null)
    private var browse: LibraryShelfBrowserKind? = null
    private val size = mutableIntStateOf(176)
    private val connectivity = mutableStateOf(SourceConnectivityState.Unknown)
    private val active = mutableStateOf(true)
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
    private val facets
        get() = buildContextualLibraryFilterFacets(filterPool, filters, readingStatusProvider = { item ->
            when (filterPool.indexOf(item)) {
                in 0..6 -> LibraryReadingStatus.IN_PROGRESS
                11 -> LibraryReadingStatus.FINISHED
                else -> LibraryReadingStatus.NOT_STARTED
            }
        })

    private fun showHome(
        mode: ThemeMode,
        shelves: LibraryShelvesState,
        catalog: List<ReadableItem> = books,
        showDetails: Boolean = false,
    ) {
        val progress = shelves.continueReading.associate { it.item.id to it.progress }
        val actions = LibraryItemActionContext(progressByItemId = progress, onOpenItemPage = { details = it })
        rule.setContent {
            UnifiedReaderTheme(mode) {
                val selection = rememberLibraryShelfBrowserViewState("home")
                val scrolled = androidx.compose.runtime.remember { mutableStateOf(false) }
                CompositionLocalProvider(
                    LocalLibraryAmbientActive provides active.value,
                    LocalAppGlassState provides rememberAppGlassState(),
                ) {
                    Row(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                        if (sourceNavigationUsesRail()) {
                            SourceNavigationRail(
                                listOf(SourceType.GRIMMORY, SourceType.LOCAL), rail.value, { rail.value = it }, showAddSource = true,
                            )
                        }
                        ReadingHeaderHost(Modifier.weight(1f)) {
                            LibraryViewport(
                                floating = sourceNavigationUsesDock(),
                                bottomBar = { LibraryDock(TopLevelDestination.Library, {}, {}, true, null) },
                            ) { viewport, _ ->
                                Box(Modifier.fillMaxSize().padding(viewport).appGlassSource()) {
                                    LibraryScreen(
                                        contentTopInset = AppTopBarDefaults.contentInset, onScrolledChanged = { scrolled.value = it },
                                        selectedSource = SourceType.GRIMMORY, browseContextKey = "sample",
                                        items = if (filters.readingStatuses.isEmpty()) catalog else catalog.take(7),
                                        viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                                        totalItemCount = catalog.size, onItemSelected = { opened = it },
                                        filterPanels = filterPanels, filterFacets = facets, libraryTitlesById = titles,
                                        filterPool = filterPool, onSaveFiltersAsList = { savedFilters = it },
                                        filterState = filters, onFilterStateChanged = { filters = it },
                                        onClearFilters = { filters = LibraryFilterState() },
                                        progressByItemId = progress, gridCellSizeDp = size.intValue,
                                        onOpenItemPage = actions.onOpenItemPage,
                                        topContent = if (!shelves.hasContent) null else { metrics ->
                                            LibraryShelvesTopSlot(
                                                "sample", true, shelves, metrics,
                                                itemActionContext = actions,
                                                coverImageUrlProvider = { item, _ -> item.coverUrl }, onCoverVisible = { _, _ -> },
                                                onItemSelected = { opened = it }, onBrowseShelf = { browse = it },
                                                selection = selection, readingTimeLeftMillis = { _, _ -> 3_600_000L },
                                            )
                                        },
                                    )
                                }
                            }
                            TestBar(scrolled.value, catalog.size)
                            if (showDetails) BookPage(catalog, actions)
                        }
                    }
                }
            }
        }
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

    @Composable
    private fun BookPage(catalog: List<ReadableItem>, actions: LibraryItemActionContext) {
        val book = details ?: return
        LibraryBookPageHost(
            uiState = AppUiState(selectedSource = book.sourceType, items = catalog, sourceItems = catalog),
            itemId = book.id, actionContext = actions, coverImageUrlProvider = { item, _ -> item.coverUrl },
            onItemSelected = { opened = it }, onShowItem = { details = it }, onBack = null,
            onDeleteImportedItem = {}, onFilterStateChanged = {}, onFilterByTag = {}, onDismiss = { details = null },
        )
    }

    private fun checkHomeFilters() {
        if (InstrumentationRegistry.getArguments().getString("wide") == "true") {
            val first = rule.onNodeWithTag("library-grid-card-book-0").fetchSemanticsNode().boundsInRoot
            rule.onNodeWithContentDescription("Filters").performClick()
            val panel = rule.onNodeWithContentDescription("Hide filters").assertIsDisplayed()
            rule.onNodeWithTag("library-reading-card").assertDoesNotExist()
            val catalog = rule.onNodeWithTag("library-grid-card-book-0").assertIsDisplayed()
            assertTrue(panel.fetchSemanticsNode().boundsInRoot.right < catalog.fetchSemanticsNode().boundsInRoot.left)
            if (joinedTablet()) {
                assertEquals(first, catalog.fetchSemanticsNode().boundsInRoot)
                rule.onNodeWithText("Save as list").assertIsNotEnabled()
            }
            rule.onRoot().captureLoop("wide-filters")
            checkActiveFilters(wide = true)
            rule.onNodeWithContentDescription("Hide filters").performClick()
            rule.onNodeWithTag("library-reading-card").assertIsDisplayed()
            assertEquals(first, catalog.fetchSemanticsNode().boundsInRoot)
        } else if (InstrumentationRegistry.getArguments().getString("reviewFilters") == "true") {
            rule.onNodeWithContentDescription("Filters").performClick()
            rule.onNodeWithContentDescription("Close filters").assertIsDisplayed()
            captureWindow("phone-filters")
            checkActiveFilters(wide = false)
            rule.onNodeWithContentDescription("Close filters").performClick()
        }
    }

    private fun joinedTablet(): Boolean {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        return config.screenWidthDp == 1280 && config.screenWidthDp > config.screenHeightDp && config.fontScale == 1f
    }

    private fun checkActiveFilters(wide: Boolean) {
        rule.onNode(hasText("In progress") and SemanticsMatcher.keyIsDefined(SemanticsProperties.ToggleableState)).performClick()
        rule.runOnIdle { assertTrue(LibraryReadingStatus.IN_PROGRESS in filters.readingStatuses) }
        rule.onNodeWithText("Clear all").assertIsDisplayed()
        if (wide) rule.onRoot().captureLoop("wide-filters-active") else captureWindow("phone-filters-active")
        if (wide && joinedTablet()) {
            val save = rule.onNodeWithText("Save as list").assertIsEnabled().assertIsDisplayed()
            val close = rule.onNodeWithContentDescription("Hide filters").fetchSemanticsNode().boundsInRoot
            assertEquals(close.center.y, save.fetchSemanticsNode().boundsInRoot.center.y, 1f)
            assertTrue(rule.onNodeWithText("Clear all").fetchSemanticsNode().boundsInRoot.top > close.bottom)
            save.performClick()
            rule.runOnIdle { assertEquals(filters, savedFilters) }
        }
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
            rule.onNodeWithContentDescription("Hide shelves").assertDoesNotExist()
            return
        }
        checkHomeFilters()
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
            rule.onNodeWithTag("shelf-strip-InProgress").assertIsDisplayed()
            checkCatalogClearance()
            rule.onNodeWithText("See all").performClick()
            rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.ContinueReading, browse) }
            return
        }
        checkShelfControls()
        rule.runOnIdle { size.intValue = 96 }
        rule.onRoot().captureLoop("small")
        captureWindow("small-device")
        finishedTab().performScrollTo().performClick()
        rule.onNodeWithContentDescription("Hide shelves").performClick()
        rule.onNodeWithContentDescription("Show shelves").performClick()
        finishedTab().assertIsSelected()
        rule.onNodeWithText("See all").performClick()
        rule.runOnIdle { assertEquals(LibraryShelfBrowserKind.RecentlyFinished, browse) }
        if (InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration.screenWidthDp >= 840) {
            rule.onNodeWithText("Local").performClick().assertIsSelected()
            rule.runOnIdle { assertEquals(SourceNavigationDestination.Source(SourceType.LOCAL), rail.value) }
        }
    }

    // A book marked finished without a completion date can also say "Finished".
    private fun finishedTab() = rule.onNode(hasText("Finished") and SemanticsMatcher.keyIsDefined(SemanticsProperties.Selected))

    private fun checkCatalogClearance() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        if (config.screenWidthDp == 390 && config.screenHeightDp == 796 && config.fontScale == 1f) {
            val dockTop = rule.onNodeWithContentDescription("Search").assertIsDisplayed().fetchSemanticsNode().boundsInRoot.top
            val filters = rule.onNodeWithContentDescription("Filters").assertIsDisplayed().fetchSemanticsNode().boundsInRoot
            val sort = rule.onNodeWithContentDescription("Sort by Last read").assertIsDisplayed().fetchSemanticsNode().boundsInRoot
            check(maxOf(filters.bottom, sort.bottom) <= dockTop) {
                "Filters $filters or sort $sort obscured by dock starting at $dockTop"
            }
        }
    }

    private fun checkShelfControls() {
        val hide = rule.onNodeWithContentDescription("Hide shelves")
        val position = hide.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        if (InstrumentationRegistry.getArguments().getString("wide") == "true") {
            val search = rule.onNodeWithTag("library-search-field").fetchSemanticsNode().boundsInRoot
            assertTrue(position.right < search.left)
            assertEquals(position.center.y, search.center.y, 1f)
            rule.onNodeWithTag("library-search-field").performClick()
            rule.runOnIdle { assertTrue(searchOpened) }
            if (joinedTablet()) {
                val filters = rule.onNodeWithContentDescription("Filters").fetchSemanticsNode().boundsInRoot
                val details = rule.onNodeWithContentDescription("Details").fetchSemanticsNode().boundsInRoot
                assertEquals(details.center.y, filters.center.y, 1f)
                assertEquals(filters.center.y, search.center.y, 1f)
                val hero = rule.onNodeWithTag("library-reading-card").fetchSemanticsNode().boundsInRoot
                val first = rule.onNodeWithTag("library-grid-card-book-0").fetchSemanticsNode().boundsInRoot
                assertEquals(hero.top, first.top, 1f)
            }
        }
        rule.onNodeWithContentDescription("More options").performClick()
        rule.onNodeWithText("Import a file").assertIsDisplayed()
        rule.onNodeWithText("Sort and display").assertIsDisplayed()
        if (InstrumentationRegistry.getArguments().getString("capture") == "true") {
            captureWindow("options")
        }
        rule.onNodeWithText("Hide Continue reading").performClick()
        rule.onNodeWithContentDescription("Show shelves").performClick()
        hide.performClick()
        rule.onNodeWithContentDescription("Details").assertDoesNotExist()
        rule.onRoot().captureLoop("focus")
        val restore = rule.onNodeWithContentDescription("Show shelves").assertIsDisplayed()
        assertEquals(position, restore.fetchSemanticsNode().boundsInRoot)
        restore.performClick()
    }
}
