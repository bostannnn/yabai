package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacetCounts
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.applyLibraryFilters
import com.example.unifiedreader.core.model.buildContextualLibraryFilterFacets
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryFilterCovers
import com.example.unifiedreader.feature.library.LibraryFilterSheet
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibrarySearchPanel
import com.example.unifiedreader.feature.library.LibrarySearchPanelOutcome
import com.example.unifiedreader.feature.library.LibrarySelectionBottomBar
import com.example.unifiedreader.feature.library.LibrarySelectionTopBar
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.ResolvedLibraryCover
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopCatalogTest {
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
    private val selected = mutableStateOf(emptyList<String>())
    private val selecting = mutableStateOf(false)
    private var marked = emptyList<String>()
    private var opened = 0
    private lateinit var inputMode: InputModeManager

    private fun catalog() {
        val size = mutableIntStateOf(130)
        rule.setContent {
            inputMode = LocalInputModeManager.current
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Column(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    if (selecting.value) LibrarySelectionTopBar(
                        selected.value.size, books.size, onClose = { selecting.value = false; selected.value = emptyList() },
                        onSelectAll = { selected.value = books.map { it.id } },
                    )
                    Box(Modifier.weight(1f)) {
                        LibraryScreen(
                            selectedSource = SourceType.GRIMMORY, browseContextKey = "sample", items = books,
                            viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                            totalItemCount = books.size, onItemSelected = { opened++ }, onOpenItemPage = { opened++ },
                            onAddToList = { opened++ },
                            gridCellSizeDp = size.intValue, onGridCellSizeDpChanged = { size.intValue = it },
                            onCoverAsPrintedChanged = {}, selectAnyItem = true,
                            isDownloadSelectionMode = selecting.value, selectedDownloadItemIds = selected.value,
                            onDownloadSelectionModeChanged = { selecting.value = it },
                            onSelectedDownloadItemIdsChanged = { selected.value = it },
                        )
                    }
                    if (selecting.value) LibrarySelectionBottomBar(
                        selected.value.size, onDownload = {}, onMarkRead = { read ->
                            if (read) marked = selected.value
                            selecting.value = false
                        }, onAddToList = {},
                    )
                }
            }
        }
    }

    @Test
    fun resizeWithoutClosing() {
        catalog()
        // A phone shows only the word Sort; the description is the same at every size.
        rule.onNodeWithContentDescription("Sort by Last read").performClick()
        // A tablet has the orders in a menu, and the covers' look in a sheet behind its last row.
        val look = rule.onAllNodesWithText("Cover size and look")
        if (look.fetchSemanticsNodes().isNotEmpty()) look[0].performClick()
        rule.onNodeWithText("Huge").performClick()
        rule.onNodeWithText("Small").performClick()
        rule.onNodeWithText("Large").performClick()
        rule.waitForIdle()
        rule.onNode(isDialog()).captureLoop("order")
        rule.onNodeWithText("Done").performClick()
        rule.onNodeWithText("Huge").assertDoesNotExist()
    }

    @Test
    fun holdMenuForQuickActions() {
        catalog()
        val more = hasAnyAncestor(hasTestTag("library-grid-card-book-0")) and
            androidx.compose.ui.test.hasContentDescription("More actions")
        rule.onNode(more, useUnmergedTree = true).performTouchInput { longClick() }
        rule.onNodeWithText("Book details").assertIsDisplayed()
        rule.onNodeWithText("Add to list").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("quick")
        rule.onNodeWithText("Select").performClick()
        rule.onNodeWithText("1 selected").assertIsDisplayed()
        rule.runOnIdle { assertEquals(0, opened) }
    }

    @Test
    fun selectCancelAndCommit() {
        catalog()
        val tag = "library-grid-card-book-0"
        rule.onNodeWithTag(tag, useUnmergedTree = true).performTouchInput { longClick() }
        rule.onNodeWithText("1 selected").assertIsDisplayed()
        rule.onNodeWithContentDescription("Cancel selection").performClick()
        // Touch mode does not focus a cover. Enter keyboard mode before requesting focus.
        rule.runOnIdle { check(inputMode.requestInputMode(InputMode.Keyboard)) }
        rule.onAllNodes(hasAnyAncestor(hasTestTag(tag)) and hasClickAction(), useUnmergedTree = true)[0]
            .performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused()
        rule.onRoot().performKeyInput { pressKey(Key.Spacebar) }
        rule.onNodeWithText("1 selected").assertIsDisplayed()
        rule.onNodeWithTag("library-grid-card-book-1", useUnmergedTree = true).performTouchInput { click() }
        rule.onNodeWithText("2 selected").assertIsDisplayed()
        rule.onRoot().captureLoop("picking")
        rule.onNodeWithText("Select all").performClick()
        rule.onNodeWithContentDescription("More for the selected books").performClick()
        rule.onNode(isDialog()).captureLoop("bulk")
        rule.onNodeWithText("Mark finished").performClick()
        rule.runOnIdle {
            assertEquals(books.map { it.id }, marked)
            assertEquals(0, opened)
        }
    }

    @Test
    fun multiSelectCountsAndReset() {
        val filters = mutableStateOf(LibraryFilterState())
        val genres = listOf("Fantasy", "Science fiction", "Adventure", "Historical", "Literary fiction", "Nonfiction")
        val jackets = genres.zip(books) { genre, book -> book.copy(bookMetadata = BookMetadata(genres = listOf(genre))) }
        val covers = LibraryFilterCovers(jackets) { item, modifier ->
            ResolvedLibraryCover(item, coverImageUrlProvider = { _, _ -> null }, modifier = modifier, showReadBadge = false)
        }
        val counts = mapOf(
            LibraryReadingStatus.NOT_STARTED to 6, LibraryReadingStatus.IN_PROGRESS to 4, LibraryReadingStatus.FINISHED to 2,
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val picked = filters.value.readingStatuses
                LibraryFilterSheet(
                    filterPanels = listOf(LibraryFilterPanel.ReadingStatus, LibraryFilterPanel.Genre, LibraryFilterPanel.Format),
                    filterState = filters.value, covers = covers,
                    filterFacets = LibraryFilterFacets(
                        genres = genres,
                        formats = listOf(FormatType.PDF, FormatType.EPUB),
                        counts = LibraryFilterFacetCounts(
                            readingStatuses = counts,
                            genres = mapOf(
                                "fantasy" to 3, "science fiction" to 2, "adventure" to 1,
                                "historical" to 1, "literary fiction" to 1, "nonfiction" to 1,
                            ),
                            formats = mapOf(FormatType.PDF to 4, FormatType.EPUB to 2),
                        ),
                    ),
                    libraryTitlesById = emptyMap(), shownCount = if (picked.isEmpty()) 12 else picked.sumOf { counts.getValue(it) },
                    totalCount = 12, initialPanel = null, onFilterStateChanged = { filters.value = it },
                    onClearFilters = { filters.value = LibraryFilterState() }, onDismiss = {},
                )
            }
        }
        // What is picked also stands on top as a chip, so the status is asked for as the one that toggles.
        fun status(name: String) = rule.onNode(hasText(name) and isToggleable())
        status("In progress").performClick()
        status("Finished").performClick()
        rule.runOnIdle { assertEquals(2, filters.value.readingStatuses.size) }
        rule.onNode(isDialog()).captureLoop("filters")
        rule.onNodeWithText("Fantasy").performClick()
        rule.onNodeWithText("PDF").performClick()
        rule.runOnIdle {
            assertEquals(setOf("Fantasy"), filters.value.genres)
            assertEquals(setOf(FormatType.PDF), filters.value.formats)
            assertEquals(2, filters.value.readingStatuses.size)
        }
        rule.onNode(isDialog()).captureLoop("filters-selected")
        status("In progress").performClick()
        rule.runOnIdle { assertEquals(setOf(LibraryReadingStatus.FINISHED), filters.value.readingStatuses.toSet()) }
        rule.onNodeWithText("Clear all").performClick()
        rule.runOnIdle { assertEquals(LibraryFilterState(), filters.value) }
    }

    @Test
    fun headingMenuChoosesTheView() {
        val filters = mutableStateOf(LibraryFilterState())
        fun statusOf(book: ReadableItem) =
            if (books.indexOf(book) < 3) LibraryReadingStatus.IN_PROGRESS else LibraryReadingStatus.NOT_STARTED
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    LibraryScreen(
                        selectedSource = SourceType.GRIMMORY, browseContextKey = "sample",
                        items = applyLibraryFilters(books, filters.value, readingStatusProvider = ::statusOf),
                        viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                        totalItemCount = books.size, onItemSelected = {}, gridCellSizeDp = 130,
                        filterState = filters.value, filterPanels = listOf(LibraryFilterPanel.ReadingStatus),
                        filterFacets = buildContextualLibraryFilterFacets(books, filters.value, readingStatusProvider = ::statusOf),
                        onFilterStateChanged = { filters.value = it },
                    )
                }
            }
        }
        val heading = rule.onNodeWithTag("library-view-heading")
        heading.assertTextContains("All books").performClick()
        rule.onNode(hasText("On this device") and isSelectable()).assertIsNotEnabled()
        rule.onNode(hasText("All books") and isSelectable()).assertIsSelected()
        rule.onNode(hasText("In progress") and hasText("3") and isSelectable()).performClick()
        rule.runOnIdle { assertEquals(setOf(LibraryReadingStatus.IN_PROGRESS), filters.value.readingStatuses.toSet()) }
        heading.assertTextContains("In progress").assertTextContains("3")
        // The heading says it, so there is no chip to take away and nothing counted on Filter.
        rule.onNodeWithText("Clear all").assertDoesNotExist()
        rule.onAllNodes(hasText("In progress")).assertCountEquals(1)
        rule.onNodeWithText(books[3].title).assertDoesNotExist()
        rule.onRoot().captureLoop("view")
        heading.performClick()
        rule.onNode(hasText("All books") and isSelectable()).performClick()
        rule.runOnIdle { assertEquals(LibraryFilterState(), filters.value) }
    }

    private var outcome: LibrarySearchPanelOutcome? = null

    /** The panel looks for the words off the main thread. Beside an open keyboard Show all lies at the end of its list. */
    private fun reachShowAll() {
        rule.waitUntil(5_000) { rule.onAllNodesWithText(books.first { "or" in it.title }.title).fetchSemanticsNodes().isNotEmpty() }
        val action = hasText("Show all 2 in All books")
        // The keyboard may still be coming up and move the list once more, so look until it stands.
        rule.waitUntil(5_000) {
            if (rule.onAllNodes(action).fetchSemanticsNodes().isEmpty()) {
                runCatching { rule.onAllNodes(hasScrollToNodeAction()).onLast().performScrollToNode(action) }
            }
            rule.waitForIdle()
            rule.onAllNodes(action).fetchSemanticsNodes().isNotEmpty()
        }
    }

    /** A keyboard that comes up late moves the list after Show all was found: then it is reached again. */
    private fun pressShowAll() {
        var pressed = false
        rule.waitUntil(10_000) {
            reachShowAll()
            pressed = runCatching { rule.onNodeWithText("Show all 2 in All books").performClick() }.isSuccess
            pressed
        }
    }

    private fun search(query: androidx.compose.runtime.MutableState<String>) {
        val progress = books.take(6).mapIndexed { index, book ->
            book.id to ItemProgressSummary("33%", 0.33f, lastReadAtEpochMillis = 6L - index)
        }.toMap()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                LibrarySearchPanel(
                    query.value, { query.value = it }, "Search Grimmory",
                    books.filter { it.title.contains(query.value, ignoreCase = true) }, SourceType.GRIMMORY, books,
                    progress,
                    emptySet(), { _, _ -> null }, { outcome = it },
                )
            }
        }
    }

    private fun waitForRecentTitles() {
        rule.waitUntil(5_000) { rule.onAllNodesWithText("Recently read").fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Recently read").assertIsDisplayed()
    }

    @Test
    fun showAllFromRecentUsesFullCountAndCloses() {
        val query = mutableStateOf("")
        search(query)
        // The books read last need no way to all of them: that is the page behind the panel.
        waitForRecentTitles()
        rule.onAllNodesWithText("Show all", substring = true).assertCountEquals(0)
        rule.runOnIdle { query.value = "or" }
        pressShowAll()
        rule.waitUntil(5_000) { outcome != null }
        rule.runOnIdle { assertEquals(LibrarySearchPanelOutcome.ShowAll, outcome) }
    }

    @Test
    fun showAllKeepsTheQueryOnTheResultsGrid() {
        val query = mutableStateOf("or")
        val controller = LibrarySearchPanelController().apply { open(query.value) }
        val source = SourceType.GRIMMORY
        val shown = books.filter { it.title.contains(query.value, ignoreCase = true) }
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    LibraryScreen(
                        selectedSource = source, browseContextKey = "sample", items = shown,
                        viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                        searchQuery = query.value, totalItemCount = books.size, onItemSelected = {},
                        gridCellSizeDp = 140,
                    )
                    LibrarySearchPanelHost(
                        controller, AppUiState(
                            selectedSource = source, sourceItems = books, visibleItems = shown,
                            librarySearchQueriesBySource = mapOf(source to query.value),
                        ),
                        coverImageUrlProvider = { _, _ -> null }, onSearchQueryChanged = { query.value = it },
                        onFiltersChanged = {}, onOpenItem = {},
                    )
                }
            }
        }
        pressShowAll()
        rule.runOnIdle {
            assertEquals(false, controller.isOpen)
            assertEquals("or", query.value)
        }
        rule.onNodeWithText("Results").assertIsDisplayed()
        shown.forEach { rule.onNodeWithText(it.title).assertIsDisplayed() }
        rule.onRoot().captureLoop("results")
    }

    @Test
    fun searchClearsBackToRecent() {
        val query = mutableStateOf("absent")
        search(query)
        rule.onNodeWithText("No matches").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("miss")
        rule.onNodeWithText("Clear search").performClick()
        waitForRecentTitles()
        rule.onNode(isDialog()).captureLoop("search")
        rule.runOnIdle { query.value = "a" }
        rule.onNode(isDialog()).captureLoop("hits")
        rule.runOnIdle { query.value = "" }
        waitForRecentTitles()
        rule.onNodeWithText(books[2].title).performClick()
        // The panel publishes its outcome after AnimatedVisibility completes its exit.
        rule.runOnIdle { assertEquals(LibrarySearchPanelOutcome.Open(books[2]), outcome) }
    }
}
