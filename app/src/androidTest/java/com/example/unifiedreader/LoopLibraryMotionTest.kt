package com.example.unifiedreader

import android.graphics.Bitmap
import android.os.SystemClock
import android.view.MotionEvent
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.performSemanticsAction
import java.io.File
import android.util.Log
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.test.espresso.Espresso
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCatalogKind
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryScreen
import com.example.unifiedreader.feature.library.LibraryViewMode
import com.example.unifiedreader.feature.library.ReadingHeaderHost
import com.example.unifiedreader.feature.library.shelves.ContinueReadingShelfItem
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesState
import com.example.unifiedreader.feature.library.shelves.LibraryShelvesTopSlot
import com.example.unifiedreader.feature.library.shelves.rememberLibraryShelfBrowserViewState
import com.example.unifiedreader.feature.navigation.SourceNavigationDestination
import com.example.unifiedreader.feature.navigation.SourceNavigationRail
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.LocalAppGlassState
import com.example.unifiedreader.ui.components.appGlassSource
import com.example.unifiedreader.ui.components.rememberAppGlassState
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/** Only source responses are synthetic. Exercise the real viewport, grid, details host and retry actions. */
class LoopLibraryMotionTest {
    @get:Rule val rule = createComposeRule()

    private val books = loopLibraryBooks()
    private val shelves = LibraryShelvesState(continueReading = books.take(7).mapIndexed { index, item ->
        val pages = 66 + index * 12
        ContinueReadingShelfItem(item, ItemProgressSummary("Resume", pages / 200f, pages, 200))
    })
    private val progress = shelves.continueReading.associate { it.item.id to it.progress }
    private var details by mutableStateOf<ReadableItem?>(null)
    private var connection by mutableStateOf(SourceConnectivityState.Online)
    private var cached by mutableStateOf(true)
    private var source by mutableStateOf(SourceType.GRIMMORY)
    private var imported = false
    private lateinit var inputMode: InputModeManager
    private val recording = InstrumentationRegistry.getArguments().getString("record") == "true"
    private val actions = LibraryItemActionContext(progressByItemId = progress, onOpenItemPage = { details = it })

    @Test
    fun scrollOpenAndReturn() {
        launchTablet()
        val card = rule.onNodeWithTag("library-reading-card")
        val pane = card.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val tile = hasTestTag("library-grid-card-book-4")
        val grid = rule.onNode(hasScrollToIndexAction() and hasAnyDescendant(tile))
        val top = rule.onNode(tile).fetchSemanticsNode().boundsInRoot.top
        mark("home")
        if (recording) dragGrid(-1) else grid.performTouchInput {
            swipe(center + Offset(0f, height * .25f), center - Offset(0f, height * .20f), 680)
        }
        val origin = rule.onNode(tile).assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue(origin.top < top)
        assertEquals(pane, card.fetchSemanticsNode().boundsInRoot)
        val menu = rule.onNode(hasAnyAncestor(tile) and hasContentDescription("More actions"))
        mark("scrolled")
        menu.assertIsDisplayed()
        if (!recording) {
            rule.runOnIdle { check(inputMode.requestInputMode(InputMode.Keyboard)) }
            menu.performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused()
        }
        menu.performClick()
        if (recording) animateSheet()
        rule.onNodeWithContentDescription("Close book page").assertIsDisplayed()
        rule.runOnIdle { assertEquals(books[4], details) }
        mark("details")
        Espresso.pressBack()
        if (recording) animateSheet()
        rule.onNodeWithContentDescription("Close book page").assertDoesNotExist()
        assertEquals(origin, rule.onNode(tile).fetchSemanticsNode().boundsInRoot)
        if (!recording) menu.assertIsFocused()
        mark("returned")
        if (recording) dragGrid(1) else grid.performTouchInput {
            swipe(center - Offset(0f, height * .28f), center + Offset(0f, height * .33f), 680)
        }
        assertEquals(top, rule.onNode(tile).fetchSemanticsNode().boundsInRoot.top, 1f)
        mark("top")
    }

    @Test
    fun retryAndRestore() {
        connection = SourceConnectivityState.Offline
        cached = false
        launchTablet()
        rule.onNodeWithText("Try again").assertIsDisplayed()
        rule.onNodeWithText("Offline", substring = true).assertDoesNotExist()
        mark("unreachable")
        rule.onNodeWithText("Try again").performClick()
        rule.onNodeWithTag("library-grid-loading").assertIsDisplayed()
        rule.onNodeWithContentDescription("Loading library").assertIsDisplayed()
        mark("loading")
        rule.runOnIdle {
            assertEquals(SourceConnectivityState.Checking, connection)
            cached = true
            connection = SourceConnectivityState.Online
        }
        val first = rule.onNodeWithTag("library-grid-card-book-0")
        val bounds = first.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.onNodeWithTag("library-reading-card").assertIsDisplayed()
        mark("recovered")
        rule.runOnIdle { connection = SourceConnectivityState.Offline }
        rule.onNodeWithTag("library-reading-card").assertIsDisplayed()
        assertEquals(bounds, first.fetchSemanticsNode().boundsInRoot)
        mark("offline")
        rule.onNodeWithText("Offline · Retry").assertIsDisplayed().performClick()
        rule.runOnIdle { assertEquals(SourceConnectivityState.Checking, connection) }
        rule.onNodeWithText("Checking").assertIsDisplayed()
        assertEquals(bounds, first.fetchSemanticsNode().boundsInRoot)
        mark("offline-checking")
        rule.runOnIdle { connection = SourceConnectivityState.Online }
        assertEquals(bounds, first.fetchSemanticsNode().boundsInRoot)
        mark("offline-recovered")
        rule.onNodeWithText("Local").performClick()
        rule.onNodeWithText("Import a file").assertIsDisplayed()
        mark("empty")
        rule.onNodeWithText("Import a file").performClick()
        rule.runOnIdle { assertTrue(imported) }
    }

    private fun mark(name: String) {
        if (!recording) return
        rule.waitForIdle()
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        SystemClock.sleep(250)
        Log.i("Loop17", "$name ${System.currentTimeMillis()}")
        val image = checkNotNull(instrumentation.uiAutomation.takeScreenshot())
        File(instrumentation.targetContext.cacheDir, "library-$name.png").outputStream().use {
            image.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
        image.recycle()
        SystemClock.sleep(620)
        Log.i("Loop17", "after-$name ${System.currentTimeMillis()}")
    }

    // Record the production animation at successive test-clock frames without skipping to the settled state.
    private fun animateSheet() {
        rule.mainClock.autoAdvance = false
        repeat(23) {
            rule.mainClock.advanceTimeByFrame()
            SystemClock.sleep(16)
        }
        rule.mainClock.autoAdvance = true
    }

    private fun dragGrid(direction: Int) {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val display = instrumentation.targetContext.resources.displayMetrics
        val down = SystemClock.uptimeMillis()
        fun pointer(action: Int, progress: Float) {
            val x = display.widthPixels * 0.65f
            val y = display.heightPixels * (0.50f + direction * (progress - 0.5f) * 0.44f)
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            instrumentation.sendPointerSync(event)
            event.recycle()
            rule.mainClock.advanceTimeByFrame()
        }
        pointer(MotionEvent.ACTION_DOWN, 0f)
        repeat(28) {
            SystemClock.sleep(16)
            pointer(MotionEvent.ACTION_MOVE, (it + 1) / 28f)
        }
        SystemClock.sleep(120)
        pointer(MotionEvent.ACTION_UP, 1f)
    }

    private fun launchTablet() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        assumeTrue(config.screenWidthDp >= 1200 && config.screenWidthDp > config.screenHeightDp && config.fontScale == 1f)
        if (InstrumentationRegistry.getArguments().getString("reducedMotion") == "true") {
            check(!android.animation.ValueAnimator.areAnimatorsEnabled())
        }
        rule.setContent {
            inputMode = LocalInputModeManager.current
            UnifiedReaderTheme(ThemeMode.Graphite) {
                CompositionLocalProvider(LocalAppGlassState provides rememberAppGlassState()) {
                    Row(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                        SourceNavigationRail(
                            listOf(SourceType.GRIMMORY, SourceType.LOCAL), SourceNavigationDestination.Source(source),
                            { if (it == SourceNavigationDestination.Source(SourceType.LOCAL)) source = SourceType.LOCAL },
                            showAddSource = true,
                        )
                        ReadingHeaderHost(Modifier.weight(1f)) { Home() }
                    }
                }
            }
        }
    }

    @Composable
    private fun Home() {
        val local = source == SourceType.LOCAL
        val status = if (local) SourceConnectivityState.Online else connection
        val items = if (!local && cached) books else emptyList()
        val retry = { connection = SourceConnectivityState.Checking }
        val selection = rememberLibraryShelfBrowserViewState("motion")
        var scrolled by remember { mutableStateOf(false) }
        LibraryViewport(floating = false, bottomBar = {}) { viewport, _ ->
            Box(Modifier.fillMaxSize().padding(viewport).appGlassSource()) {
                LibraryScreen(
                    selectedSource = source, browseContextKey = source.name,
                    contentTopInset = AppTopBarDefaults.contentInset, onScrolledChanged = { scrolled = it },
                    items = items, viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                    totalItemCount = items.size, gridCellSizeDp = 176,
                    progressByItemId = progress, onOpenItemPage = actions.onOpenItemPage, onItemSelected = {},
                    isLoadingSource = status == SourceConnectivityState.Checking && items.isEmpty(),
                    sourceUnreachable = status == SourceConnectivityState.Offline,
                    onRetrySource = retry, onImportLocalFile = { imported = true }, onConnectServer = {},
                    topContent = if (items.isEmpty()) null else { metrics ->
                        LibraryShelvesTopSlot(
                            "motion", true, shelves, metrics, itemActionContext = actions,
                            coverImageUrlProvider = { item, _ -> item.coverUrl }, onCoverVisible = { _, _ -> },
                            onItemSelected = {}, onBrowseShelf = {}, selection = selection,
                            readingTimeLeftMillis = { _, _ -> 3_600_000L },
                        )
                    },
                )
            }
        }
        LibraryTopBar(
            selectedSource = source, sourceConnectivity = status, scrolled = scrolled,
            searchQuery = "", contextTitle = null, onSourceConnectivityClick = retry,
            onSearchQueryChanged = {}, onDrawerClick = null,
            downloadsButtonState = DownloadsButtonState(), onDownloadsClick = {},
            onImportLocalFileClick = {}, onLeaveSeries = {},
        )
        details?.let { book ->
            LibraryBookPageHost(
                uiState = AppUiState(selectedSource = source, items = items, sourceItems = items),
                itemId = book.id, actionContext = actions, coverImageUrlProvider = { item, _ -> item.coverUrl },
                onItemSelected = {}, onShowItem = { details = it }, onBack = null,
                onDeleteImportedItem = {}, onFilterStateChanged = {}, onFilterByTag = {}, onDismiss = { details = null },
            )
        }
    }
}
