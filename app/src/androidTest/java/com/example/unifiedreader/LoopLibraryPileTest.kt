package com.example.unifiedreader

import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.platform.WindowInfo
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.TouchInjectionScope
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.isSpecified
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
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
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.LocalAppGlassState
import com.example.unifiedreader.ui.components.rememberAppGlassState
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test

/** The library on a phone: the books you are reading on their colour, and the list that slides up over them. */
class LoopLibraryPileTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    private val books = loopLibraryBooks()
    private val many = List(90) { books[it % books.size].copy(id = "grid-$it") }

    private var pile by mutableStateOf<LibraryPile?>(pileOf(5))
    private var catalog by mutableStateOf(many)
    private var filters by mutableStateOf(LibraryFilterState())
    private var query by mutableStateOf("")
    private var selecting by mutableStateOf(false)
    private var connectivity by mutableStateOf(SourceConnectivityState.Online)
    private var sort by mutableStateOf(LibrarySortMode.DATE_ADDED)
    private var fontScale by mutableFloatStateOf(1f)
    private var windowHeight by mutableStateOf(Dp.Unspecified)
    private val search = LibrarySearchPanelController()
    private var opened: ReadableItem? = null
    private var details: ReadableItem? = null
    private var retried = 0
    private lateinit var input: InputModeManager

    private val header get() = rule.onNodeWithTag("library-pile")
    private val heading get() = rule.onNodeWithTag("library-list-top")
    private val reading get() = rule.onNode(hasContentDescription("In progress") and !isToggleable())
    private val number get() = rule.onNode(
        SemanticsMatcher("the number in progress") { node ->
            node.config.getOrNull(SemanticsProperties.ContentDescription)?.any { Regex("\\d+ in progress").matches(it) } == true
        },
    )

    @Before
    fun aPhone() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        assumeTrue("a phone, or a tablet standing up", config.screenHeightDp >= 480 && config.screenWidthDp < config.screenHeightDp)
        rule.runOnUiThread { rule.activity.enableEdgeToEdge() }
    }

    @Test
    fun theFrontBookIsReadTurnedAndLookedAt() {
        launch()
        rule.onRoot().captureLoop("pile-rest")
        reading.assertStateStarts("The Salt Orchard").performTouchInput { click(cover(0f)) }
        rule.runOnIdle { assertEquals(books[0], opened) }
        // A tap on the book beside it brings that one to the front and reads nothing.
        opened = null
        reading.performTouchInput { click(cover(0.75f)) }
        reading.assertStateStarts("A Summer Atlas")
        assertNull(opened)
        reading.performTouchInput { longClick(cover(0f)) }
        rule.runOnIdle { assertEquals(books[1], details) }
        details = null
        rule.onNodeWithContentDescription("Details").performClick()
        rule.runOnIdle { assertEquals(books[1], details) }
        // A swipe goes on, one book, and the list stays where it is.
        val list = heading.top()
        reading.performTouchInput { swipe(cover(0.3f), cover(-0.7f), 180) }
        reading.assertStateStarts("Ochre")
        assertEquals(list, heading.top(), 1f)
        rule.onRoot().captureLoop("pile-turned")
    }

    @Test
    fun theListComesUpAndTheFrontBookStaysInTheBar() {
        launch()
        val rest = heading.top()
        drag(-0.5f)
        val up = heading.top()
        assertTrue("the list came up from $rest to $up", up < rest / 2)
        rule.onRoot().captureLoop("pile-bar")
        rule.onNodeWithContentDescription("Continue: The Salt Orchard", substring = true).assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(books[0], opened) }
        // The number stays in the bar. Search belongs to the heading.
        number.assertIsDisplayed()
        rule.onNodeWithContentDescription("Search Grimmory").assertIsDisplayed()
        // Deep in the list, and back to the books with one tap.
        grid().performScrollToIndex(60)
        assertEquals("the heading stays at the top", up, heading.top(), 1f)
        rule.onNodeWithTag("library-back-to-top").performClick()
        settle()
        assertEquals(rest, heading.top(), 1f)
        number.assertIsDisplayed()
    }

    @Test
    fun searchReturnsToTheOpenHeaderAndToTheSameDeepRowAtLargeText() {
        fontScale = 1.3f
        launch()
        val rest = heading.top()
        rule.onNodeWithContentDescription("Search Grimmory").performClick()
        rule.onNodeWithText("Cancel").performClick()
        settle()
        assertEquals(rest, heading.top(), 1f)
        grid().performScrollToIndex(60)
        settle()
        val book = rule.onNodeWithTag("library-grid-card-grid-61")
        val top = book.assertIsDisplayed().top()
        rule.onNodeWithContentDescription("Search Grimmory").performClick()
        rule.onNodeWithText("Cancel").performClick()
        settle()
        assertEquals(top, book.assertIsDisplayed().top(), 1f)
        number.assertIsDisplayed()
    }

    @Test
    fun aDragOnTheBooksOrTheBarMovesTheList() {
        launch()
        val rest = heading.top()
        reading.performTouchInput { swipe(cover(0f), cover(0f) - Offset(0f, 300.dp.toPx()), 700) }
        settle()
        val up = heading.top()
        assertTrue("$rest, $up", up < rest / 2)
        assertNull("it isn't a tap", opened)
        rule.onNodeWithContentDescription("Continue: The Salt Orchard", substring = true)
            .performTouchInput { swipe(center, center + Offset(0f, 330.dp.toPx()), 700) }
        settle()
        assertEquals(rest, heading.top(), 1f)
        assertNull(opened)
    }

    @Test
    fun aPullOrASwipeOnTheFrontBookIsNeverATap() {
        launch()
        val rest = heading.top()
        reading.performTouchInput { swipe(cover(0f), cover(0f) + Offset(0f, 80.dp.toPx()), 160) }
        // So quick that nothing comes between down and up.
        reading.performTouchInput {
            down(cover(0f))
            updatePointerTo(0, cover(0f) + Offset(0f, 60.dp.toPx()))
            up()
        }
        settle()
        assertNull(opened)
        assertEquals(rest, heading.top(), 1f)
        reading.performTouchInput { click(cover(0f)) }
        settle()
        assertEquals(books.first(), opened)
    }

    @Test
    fun aThrowThatReachedTheTopLeavesTheNextTapToTheBook() {
        launch()
        rule.mainClock.autoAdvance = false
        reading.performTouchInput { swipe(cover(0f), cover(0f) + Offset(0f, 500.dp.toPx()), 80) }
        // Much shorter than the throw would take.
        rule.mainClock.advanceTimeBy(300)
        reading.performTouchInput { click(cover(0f)) }
        rule.mainClock.advanceTimeBy(100)
        rule.mainClock.autoAdvance = true
        rule.runOnIdle { assertEquals(books.first(), opened) }
    }

    @Test
    fun theDockMakesWayForTheListAndTheLastBookClearsIt() {
        launch()
        val dock = rule.onNodeWithContentDescription("Library")
        val place = dock.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        drag(-0.5f)
        dock.assertIsNotDisplayed()
        drag(-0.5f)
        drag(0.15f)
        assertEquals(place, dock.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        grid().performScrollToIndex(many.size + 1)
        settle()
        val last = rule.onNodeWithTag("library-grid-card-grid-89").assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue(last.bottom <= dock.fetchSemanticsNode().boundsInRoot.top)
        assertTrue(last.bottom <= rule.onNodeWithTag("library-back-to-top").fetchSemanticsNode().boundsInRoot.top)
    }

    @Test
    fun filtersOpenOverThePileAndAPickBringsTheListUp() {
        launch()
        val rest = heading.top()
        rule.onNodeWithContentDescription("Filters").performClick()
        rule.onNodeWithContentDescription("Close filters").assertIsDisplayed()
        rule.onNode(hasText("In progress") and isToggleable()).performClick()
        rule.onNodeWithContentDescription("Close filters").performClick()
        settle()
        rule.runOnIdle { assertEquals(setOf(LibraryReadingStatus.IN_PROGRESS), filters.readingStatuses) }
        assertTrue("what was picked comes up", heading.top() < rest / 2)
    }

    @Test
    fun aFewBooksCanStillComeAllTheWayUp() {
        catalog = books.take(2)
        launch()
        drag(-0.5f)
        val up = heading.top()
        rule.onRoot().captureLoop("pile-few-books-up")
        catalog = many
        settle()
        assertEquals("the same place as with many books", up, heading.top(), 1f)
        catalog = emptyList()
        settle()
        assertEquals("and with none", up, heading.top(), 1f)
    }

    @Test
    fun oneBookHasNoNumberAndNothingToTurn() {
        pile = pileOf(1)
        launch()
        rule.onRoot().captureLoop("pile-one-book")
        number.assertDoesNotExist()
        reading.performTouchInput { swipe(cover(0.3f), cover(-0.7f), 180) }
        reading.assert(hasStateDescription("The Salt Orchard, Mira Kalden, 33%, Page 66 of 200"))
    }

    @Test
    fun nothingInProgressIsAShortHeader() {
        launch()
        val full = heading.top()
        pile = LibraryPile()
        settle()
        rule.onRoot().captureLoop("pile-nothing")
        header.assertIsDisplayed()
        rule.onNodeWithContentDescription("Nothing in progress. Open anything below to start").assertIsDisplayed()
        assertTrue(heading.top() < full * 0.6f)
        drag(-0.3f)
        assertTrue("the list comes up over it", heading.top() < full * 0.3f)
    }

    @Test
    fun loadingKeepsTheHeadersHeight() {
        pile = LibraryPile(isLoading = true)
        launch()
        rule.onNodeWithContentDescription("Loading the books you are reading").assertIsDisplayed()
        rule.onRoot().captureLoop("pile-loading")
        val loading = heading.top()
        pile = pileOf(5)
        settle()
        assertEquals("the list didn't jump", loading, heading.top(), 0f)
        reading.assertStateStarts("The Salt Orchard")
    }

    @Test
    fun resultsAndPickingBringTheListUp() {
        launch()
        val rest = heading.top()
        query = "tide"
        catalog = books.filter { "Tide" in it.title }
        settle()
        val up = heading.top()
        assertTrue("$rest, $up", up < rest / 2)
        rule.onRoot().captureLoop("pile-search")
        drag(0.5f)
        assertEquals("the books are out of reach", up, heading.top(), 1f)
        query = ""
        catalog = many
        settle()
        assertEquals("the header opens again after it", rest, heading.top(), 1f)
        selecting = true
        settle()
        assertEquals(up, heading.top(), 1f)
        rule.onNodeWithText("Select all", substring = true).assertExists()
        rule.onRoot().captureLoop("pile-selecting")
        selecting = false
        settle()
        assertEquals(rest, heading.top(), 1f)
    }

    @Test
    fun theNumberShowsTheBooksInProgress() {
        launch()
        val rest = heading.top()
        number.performClick()
        rule.runOnIdle { assertEquals(setOf(LibraryReadingStatus.IN_PROGRESS), filters.readingStatuses) }
        settle()
        assertTrue("what was picked comes up", heading.top() < rest / 2)
        rule.onRoot().captureLoop("pile-in-progress")
        rule.onNodeWithText("In progress").assertIsDisplayed()
        // They are the list's now: the books behind it are gone, and a drag doesn't bring them.
        drag(0.5f)
        assertTrue(heading.top() < rest / 2)
        number.assertDoesNotExist()
    }

    @Test
    fun aLetterLandsBelowTheHeading() {
        catalog = ('A'..'Z').flatMap { letter -> List(8) { books[0].copy(id = "$letter$it", title = "$letter book $it") } }
        sort = LibrarySortMode.TITLE
        launch()
        drag(-0.5f)
        rule.onNodeWithTag("alphabet-navigation-section-M", useUnmergedTree = true).performClick()
        settle()
        val tile = rule.onNodeWithTag("library-grid-card-M0").assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val head = heading.fetchSemanticsNode().boundsInRoot
        assertTrue("$tile below $head", tile.top >= head.bottom)
        rule.onRoot().captureLoop("pile-letter")
    }

    @Test
    fun aKeyboardTurnsThePileAndReads() {
        launch()
        rule.runOnIdle { input.requestInputMode(InputMode.Keyboard) }
        reading.performSemanticsAction(SemanticsActions.RequestFocus)
        reading.performKeyInput { pressKey(Key.DirectionRight) }
        settle()
        reading.assertStateStarts("A Summer Atlas")
        rule.onRoot().captureLoop("pile-keyboard")
        reading.performKeyInput { pressKey(Key.DirectionLeft) }
        settle()
        reading.assertStateStarts("The Salt Orchard").performKeyInput { pressKey(Key.Enter) }
        rule.runOnIdle { assertEquals(books[0], opened) }
        rule.onNodeWithContentDescription("Library").assertIsDisplayed()
    }

    @Test
    fun talkBackFindsOneBookThatCanBeTurned() {
        launch()
        reading.assert(hasStateDescription("The Salt Orchard, Mira Kalden, 33%, Page 66 of 200, 1 of 5"))
        reading.performSemanticsAction(SemanticsActions.SetProgress) { it(1f) }
        settle()
        reading.assertStateStarts("A Summer Atlas")
        val actions = reading.fetchSemanticsNode().config
        assertEquals("Continue", actions[SemanticsActions.OnClick].label)
        assertEquals("Details", actions[SemanticsActions.OnLongClick].label)
        reading.performSemanticsAction(SemanticsActions.OnLongClick)
        rule.runOnIdle { assertEquals(books[1], details) }
    }

    @Test
    fun theOrderChangesOnlyBehindTheFrontBook() {
        launch()
        reading.performTouchInput { click(cover(0.75f)) }
        reading.assertStateStarts("A Summer Atlas")
        // Another book was read meanwhile, on another device: it goes to the front of the row, not of the pile.
        pile = pileOf(books[4], books[0], books[1])
        settle()
        reading.assert(hasStateDescription("A Summer Atlas, Mira Kalden, 39%, Page 78 of 200, 3 of 3"))
    }

    @Test
    fun anotherOrderLeavesTheHeaderAlone() {
        catalog = many.sortedBy { it.title }
        sort = LibrarySortMode.TITLE
        launch()
        val rest = heading.top()
        sort = LibrarySortMode.AUTHOR
        settle()
        assertEquals(rest, heading.top(), 1f)
        drag(-0.5f)
        val up = heading.top()
        sort = LibrarySortMode.TITLE
        settle()
        assertEquals(up, heading.top(), 1f)
    }

    @Test
    fun offlineSaysSoBesideTheNameAndTriesAgain() {
        launch()
        connectivity = SourceConnectivityState.Offline
        settle()
        rule.onRoot().captureLoop("pile-offline")
        rule.onNodeWithText("Offline", useUnmergedTree = true).assertIsDisplayed()
        rule.onNodeWithContentDescription("Grimmory connection is offline", substring = true).performClick()
        rule.runOnIdle { assertEquals(1, retried) }
    }

    @Test
    fun withoutRoomTheConnectionIsADot() {
        fontScale = 2f
        connectivity = SourceConnectivityState.Offline
        launch()
        rule.onRoot().captureLoop("pile-offline-dot")
        val word = rule.onNodeWithText("Offline", useUnmergedTree = true).fetchSemanticsNode().boundsInRoot
        assertEquals("the word makes room", 0f, word.width, 0f)
        rule.onNodeWithContentDescription("Grimmory connection is offline", substring = true).assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(1, retried) }
    }

    @Test
    fun aLowWindowStartsWithTheListAndThePileIsAPullAway() {
        windowHeight = 430.dp
        launch()
        val up = heading.top()
        rule.onRoot().captureLoop("pile-low")
        rule.onNodeWithContentDescription("Continue: The Salt Orchard", substring = true).assertIsDisplayed()
        grid().performTouchInput { swipe(center - Offset(0f, 90.dp.toPx()), center + Offset(0f, 150.dp.toPx()), 500) }
        settle()
        assertTrue("the books are there", heading.top() > up + 100)
        rule.onRoot().captureLoop("pile-low-pulled")
        reading.assertStateStarts("The Salt Orchard")
    }

    @Test
    fun withoutAnythingToLieOnThePageHasNoHeader() {
        pile = null
        catalog = emptyList()
        launch()
        header.assertDoesNotExist()
        heading.assertDoesNotExist()
        rule.onRoot().captureLoop("pile-no-library")
    }

    @Test
    fun largeTextKeepsEveryWord() {
        launch()
        for (scale in listOf(1.3f, 1.6f, 2f)) {
            fontScale = scale
            settle()
            rule.onNodeWithContentDescription("Details").assertIsDisplayed()
            heading.assertIsDisplayed()
            rule.onRoot().captureLoop("pile-text-$scale")
        }
        drag(-0.5f)
        rule.onRoot().captureLoop("pile-text-2.0-bar")
        rule.onNodeWithContentDescription("Continue: The Salt Orchard", substring = true).assertIsDisplayed()
    }

    private fun launch() {
        val mode = when (InstrumentationRegistry.getArguments().getString("theme")) {
            "paper" -> ThemeMode.Paper
            "contrast" -> ThemeMode.HighContrast
            else -> ThemeMode.Graphite
        }
        rule.setContent {
            input = LocalInputModeManager.current
            UnifiedReaderTheme(mode) {
                val density = LocalDensity.current
                val whole = LocalWindowInfo.current
                val window = if (windowHeight.isSpecified) LowWindow(whole, windowHeight) else whole
                CompositionLocalProvider(
                    LocalDensity provides Density(density.density, fontScale),
                    LocalAppGlassState provides rememberAppGlassState(),
                    LocalWindowInfo provides window,
                ) {
                    Box(Modifier.height(windowHeight).fillMaxSize().background(LocalLoopColors.current.background)) { Library() }
                }
            }
        }
        rule.waitForIdle()
    }

    /** The scaffold's own parts, with a library that stands still. */
    @Composable
    private fun Library() {
        val state = AppUiState(selectedSource = SourceType.GRIMMORY, sourceItems = catalog)
        TestLibrarySearch(search, state) {
            val dock = !selecting && !search.isOpen
            LibraryViewport(
                floating = dock,
                bottomBar = { if (dock) LibraryDock(TopLevelDestination.Library, {}, true, null) },
            ) { viewport, _ ->
                Box(Modifier.fillMaxSize().padding(viewport)) {
                    TopLevelScreens(TopLevelDestination.Library, viewport, onSelected = {}) {
                        LibraryPage { listSlidesUp ->
                            assertTrue(listSlidesUp)
                            Screen()
                        }
                    }
                    Bar()
                }
            }
        }
    }

    @Composable
    private fun Screen() {
        val facets = remember(pile) {
            val reading = pile?.books.orEmpty().mapTo(mutableSetOf()) { it.entry.item.id }
            buildContextualLibraryFilterFacets(books, LibraryFilterState(), readingStatusProvider = { item ->
                if (item.id in reading) LibraryReadingStatus.IN_PROGRESS else LibraryReadingStatus.NOT_STARTED
            })
        }
        LibraryScreen(
            selectedSource = SourceType.GRIMMORY, browseContextKey = "$filters $query $sort", gridIdentityKey = "grimmory",
            items = catalog, viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books, totalItemCount = catalog.size,
            sortMode = sort, searchQuery = query, filterState = filters, onFilterStateChanged = { filters = it },
            filterPanels = listOf(LibraryFilterPanel.ReadingStatus), filterFacets = facets, filterPool = catalog,
            pile = pile, isDownloadSelectionMode = selecting, downloadableItemIds = catalog.mapTo(mutableSetOf(), ReadableItem::id),
            onItemSelected = { opened = it }, onOpenItemPage = { details = it },
        )
    }

    @Composable
    private fun Bar() {
        LibraryTopBar(
            selectedSource = SourceType.GRIMMORY, sourceConnectivity = connectivity, searchQuery = query, contextTitle = null,
            downloadSelectionState = LibraryDownloadSelectionTopBarState(selecting, 0, catalog.size),
            onSearchFieldClick = { search.open(query) }, onSearchFieldBounds = { search.anchor = it },
            onSourceConnectivityClick = { retried++ }, onDrawerClick = {}, onSearchQueryChanged = { query = it },
            downloadsButtonState = DownloadsButtonState(), onDownloadsClick = {}, onImportLocalFileClick = {}, onLeaveSeries = {},
        )
    }

    private fun pileOf(count: Int): LibraryPile = pileOf(*books.take(count).toTypedArray())

    private fun pileOf(vararg shown: ReadableItem) = LibraryPile(
        shown.map { book ->
            val page = 66 + books.indexOf(book) * 12
            LibraryPileBook(LibraryPileEntry(book, ItemProgressSummary("Resume", page / 200f, page, 200), lastReadAtEpochMillis = 1L))
        },
    )

    private fun grid() = rule.onNode(hasScrollToIndexAction())

    /** Drags the list by a [share] of the window, slowly, and lets it settle. */
    private fun drag(share: Float) {
        rule.onRoot().performTouchInput {
            val from = Offset(width * 0.2f, height * (if (share < 0) 0.85f else 0.3f))
            swipe(from, from + Offset(0f, height * share), 700)
        }
        settle()
    }

    /** Past the moment that the fold waits for a throw. */
    private fun settle() {
        rule.waitForIdle()
        rule.mainClock.advanceTimeBy(200)
        rule.waitForIdle()
    }

    private fun SemanticsNodeInteraction.top(): Float = fetchSemanticsNode().boundsInRoot.let(Rect::top)

    /** [away] covers from the middle of the pile. The window starts below the bar, 59 dp high; the cover 65 dp from the top. */
    private fun TouchInjectionScope.cover(away: Float) =
        Offset(center.x + away * 160.dp.toPx(), 110.dp.toPx())

    private fun SemanticsNodeInteraction.assertStateStarts(title: String) = assert(
        SemanticsMatcher("shows $title") { it.config.getOrNull(SemanticsProperties.StateDescription).orEmpty().startsWith(title) },
    )
}

/** One half of a split screen. */
private class LowWindow(whole: WindowInfo, height: Dp) : WindowInfo {
    override val isWindowFocused = true
    override val containerSize = whole.containerSize
    override val containerDpSize = DpSize(390.dp, height)
}
