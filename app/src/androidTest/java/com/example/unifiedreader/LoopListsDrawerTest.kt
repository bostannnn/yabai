package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.activity.BackEventCompat
import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.library.LocalLibraryEdges
import com.example.unifiedreader.feature.lists.ListFlightStage
import com.example.unifiedreader.feature.lists.ListFolderArt
import com.example.unifiedreader.feature.lists.ListPreference
import com.example.unifiedreader.feature.lists.ListsCatalog
import com.example.unifiedreader.feature.lists.ListsChoices
import com.example.unifiedreader.feature.lists.ListsFilter
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.ListsScreen
import com.example.unifiedreader.feature.lists.ListsScreenActions
import com.example.unifiedreader.feature.lists.ListsShowing
import com.example.unifiedreader.feature.lists.ServerListRef
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.UserListPage
import com.example.unifiedreader.feature.lists.books
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import kotlin.math.abs
import org.junit.Test

/** Lists as folders in a drawer: they lie over each other, the one you touch becomes its page, and Back returns it. */
class LoopListsDrawerTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    private val pictures = "13 17 18 20 22 23 24 28 29 3 30 32 4 5 7 8 9 c1 c2 c3".split(" ")
    private val titles = listOf("The Salt Orchard", "A Summer Atlas", "Ochre", "Night Crossing", "Juniper", "Low Tide", "In the City")
    private val books = List(60) { index ->
        ReadableItem(
            id = "book-$index", sourceType = SourceType.LOCAL, libraryId = "test",
            title = titles[index % titles.size], format = FormatType.EPUB,
            bookMetadata = BookMetadata(author = "Mira Kalden"),
        )
    }
    private val itemsById = books.associateBy(ReadableItem::id)
    private val progress = mapOf(
        "book-3" to ItemProgressSummary("", 1f, isFinished = true, currentPage = 200, pageCount = 200),
        "book-4" to ItemProgressSummary("", 0.4f, currentPage = 80, pageCount = 200),
    )
    private val state = ListsRouteState()
    private var own by mutableStateOf(ownLists())
    private var theme by mutableStateOf(ThemeMode.Graphite)
    private var servers by mutableStateOf(serverLists(5))

    @Before
    fun edgeToEdge() = rule.runOnUiThread { rule.activity.enableEdgeToEdge() }

    @Test
    fun theFoldersLieOverEachOther() {
        launch()
        for (mode in listOf(ThemeMode.Graphite, ThemeMode.Paper)) {
            theme = mode
            rule.settle()
            rule.onRoot().captureLoop("lists-drawer-$mode")
        }
        theme = ThemeMode.Graphite
        rule.onNode(hasScrollToIndexAction()).performTouchInput { swipe(center, center - Offset(0f, 260.dp.toPx()), 900) }
        rule.settle()
        rule.onRoot().captureLoop("lists-drawer-scrolled")
        rule.onNode(hasScrollToIndexAction()).performScrollToIndex(lastCell())
        rule.settle()
        rule.onRoot().captureLoop("lists-drawer-end")
    }

    @Test
    fun searchStartsAtTheTopAndCancelReturnsToTheSameFolder() {
        servers = serverLists(400)
        state.filter = ListsFilter.Server(SourceType.KAVITA)
        launch()
        val field = rule.onNodeWithContentDescription("Search lists and books")
        val tools = rule.onNodeWithContentDescription("Sort: Name")
        val before = tools.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.onNode(hasScrollToIndexAction()).performScrollToIndex(200)
        rule.settle()
        assertEquals(before, tools.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        fun position() = state.gridState.firstVisibleItemIndex to state.gridState.firstVisibleItemScrollOffset
        val saved = rule.runOnIdle { position() }
        field.assertIsDisplayed().performClick().performTextReplacement("Kavita list")
        rule.waitUntil(5_000) { rule.onAllNodes(hasText("Kavita list 1")).fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Kavita list 1").assertIsDisplayed()
        rule.onNode(hasScrollToIndexAction()).performScrollToIndex(100)
        field.performTextReplacement("Winter")
        rule.waitUntil(5_000) { rule.onAllNodes(hasText("Winter evenings")).fetchSemanticsNodes().isNotEmpty() }
        rule.onNodeWithText("Winter evenings").assertIsDisplayed()
        rule.onNodeWithText("Cancel").performClick()
        rule.settle()
        rule.runOnIdle { assertEquals(saved, position()) }
        assertEquals(before, tools.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
    }

    /** Jumping to and fro never leaves a gap where a folder should lie. */
    @Test
    fun noFolderIsMissingAfterAJump() {
        launch()
        val missing = mutableListOf<String>()
        repeat(Jumps) { jump ->
            // From rest, and from the middle of a pile, where the next folder is ready but not yet on the screen.
            if (jump % 4 == 0) {
                theme = ThemeMode.Paper
                rule.settle()
                theme = ThemeMode.Graphite
            }
            val list = rule.onNode(hasScrollToIndexAction())
            list.performScrollToIndex(0)
            list.performTouchInput { swipe(center, center - Offset(0f, (150 + jump * 9).dp.toPx()), 900) }
            if (jump % 2 == 0) rule.settle()
            list.performScrollToIndex(lastCell())
            rule.settle()
            val picture = rule.onRoot().captureToImage().asAndroidBitmap()
            val ground = picture.getPixel(2, picture.height / 2)
            val gaps = rule.onAllNodes(hasText("Kavita list", substring = true)).fetchSemanticsNodes().filter { node ->
                val spot = node.boundsInRoot
                // Higher up a gap would show the folder before it.
                val y = (spot.top + GapShows * rule.density.density).toInt()
                y in 0 until picture.height && near(picture.getPixel(spot.center.x.toInt(), y), ground)
            }
            if (gaps.isNotEmpty()) {
                rule.onRoot().captureLoop("lists-gap-$jump")
                missing += "$jump: " + gaps.map { it.config[SemanticsProperties.Text] }
            }
        }
        assertEquals(emptyList<String>(), missing)
    }

    @Test
    fun aFolderOpensAndGoesBack() {
        launch()
        val folder = rule.onNode(hasText("Winter evenings", substring = true) and hasClickAction())
        val place = folder.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        rule.mainClock.autoAdvance = false
        folder.performClick()
        film("lists-open", FlightFrames)
        rule.mainClock.autoAdvance = true
        rule.settle()
        rule.onNodeWithText("Winter evenings").assertIsDisplayed()
        rule.onRoot().captureLoop("lists-page")
        rule.mainClock.autoAdvance = false
        rule.runOnUiThread { rule.activity.onBackPressedDispatcher.onBackPressed() }
        film("lists-back", BackFrames)
        rule.mainClock.autoAdvance = true
        rule.settle()
        rule.runOnIdle { assertNull(state.openListId) }
        assertEquals(place, folder.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
        theme = ThemeMode.Paper
        rule.settle()
        folder.performClick()
        rule.settle()
        rule.onRoot().captureLoop("lists-page-Paper")
        rule.onNode(hasScrollToIndexAction()).performTouchInput { swipe(center, center - Offset(0f, 330.dp.toPx()), 900) }
        rule.settle()
        rule.onRoot().captureLoop("lists-page-scrolled")
    }

    /** A swipe back moves the page with the finger; let go early, it opens again. */
    @Test
    fun aSwipeBackCanChangeItsMind() {
        launch()
        rule.onNode(hasText("Winter evenings", substring = true) and hasClickAction()).performClick()
        rule.settle()
        val back = rule.activity.onBackPressedDispatcher
        fun event(progress: Float) = BackEventCompat(0f, 0f, progress, BackEventCompat.EDGE_LEFT)
        rule.runOnUiThread { back.dispatchOnBackStarted(event(0f)) }
        repeat(6) { step ->
            rule.runOnUiThread { back.dispatchOnBackProgressed(event((step + 1) / 6f)) }
            rule.waitForIdle()
        }
        rule.runOnIdle { assertTrue(state.flight.progress < 0.5f) }
        rule.onRoot().captureLoop("lists-swipe-back")
        rule.runOnUiThread { back.dispatchOnBackCancelled() }
        rule.settle()
        rule.runOnIdle {
            assertEquals("winter", state.openListId)
            assertEquals(1f, state.flight.progress)
        }
        rule.runOnUiThread {
            back.dispatchOnBackStarted(event(0f))
            back.dispatchOnBackProgressed(event(0.5f))
        }
        rule.waitForIdle()
        rule.runOnUiThread { back.onBackPressed() }
        rule.settle()
        rule.runOnIdle { assertNull(state.openListId) }
    }

    @Test
    fun anEmptyListAndAPlaceWithHundreds() {
        servers = serverLists(400)
        launch()
        if (rule.runOnIdle { state.gridState.layoutInfo.visibleItemsInfo.any { it.column > 0 } }) {
            val grid = rule.onNode(hasScrollToIndexAction())
            val short = rule.onNode(hasText("Finished") and hasClickAction())
            grid.performScrollToIndex(200)
            rule.settle()
            val held = short.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
            // Rebuilding the cells must leave the retained folder following the same grid.
            servers = serverLists(401)
            rule.settle()
            grid.performScrollToIndex(300)
            rule.settle()
            assertEquals(held, short.assertIsDisplayed().fetchSemanticsNode().boundsInRoot)
            val laidOut = rule.onAllNodes(hasText("Kavita list", substring = true)).fetchSemanticsNodes()
            assertTrue(laidOut.size in 1 until 100)
            grid.performScrollToIndex(0)
            rule.settle()
            assertTrue(short.fetchSemanticsNode().boundsInRoot != held)
        }
        state.filter = ListsFilter.Server(SourceType.KAVITA)
        rule.settle()
        rule.onRoot().captureLoop("lists-hundreds")
        rule.onNode(hasScrollToIndexAction()).performScrollToIndex(200)
        rule.settle()
        rule.onRoot().captureLoop("lists-hundreds-middle")
        state.filter = ListsFilter.Yours
        rule.settle()
        state.openList("empty")
        rule.settle()
        rule.onNodeWithText("Add books").assertIsDisplayed()
        rule.onRoot().captureLoop("lists-page-empty")
    }

    private fun near(one: Int, other: Int): Boolean =
        listOf(16, 8, 0).sumOf { shift -> abs((one shr shift and 0xff) - (other shr shift and 0xff)) } < 24

    // Headings and blanks count as grid items too, even where the last row has only one folder.
    private fun lastCell() = rule.runOnIdle { state.gridState.layoutInfo.totalItemsCount - 1 }

    private fun film(name: String, frames: Int) {
        repeat(frames) { frame ->
            rule.mainClock.advanceTimeBy(if (frame == 0) 64 else 96)
            rule.onRoot().captureLoop("$name-$frame")
        }
    }

    private fun ComposeTestRule.settle() {
        waitForIdle()
        mainClock.advanceTimeBy(1_200)
        waitForIdle()
    }

    private fun launch() = rule.setContent {
        UnifiedReaderTheme(theme) {
            val edges = WindowInsets.safeDrawing.asPaddingValues()
            CompositionLocalProvider(LocalLibraryEdges provides edges) { Lists(edges) }
        }
    }

    @Composable
    private fun Lists(edges: PaddingValues) {
        val art = remember {
            ListFolderArt(cover = { item, modifier -> Cover(item, modifier) }, tones = { item ->
                val picture = rememberPicture(item)
                remember(picture) { loopCoverTones(picture?.let(::swatches)) }
            })
        }
        val catalog = remember(own, servers) {
            ListsCatalog(own, servers, mapOf("order" to ListPreference(pinnedAtEpochMillis = 1L)), ListsShowing(), progress)
        }
        val top = edges.calculateTopPadding() + AppTopBarDefaults.contentInset
        val open = (own + servers).firstOrNull { it.id == state.openListId }
        SideEffect { state.openListSnapshot = open }
        Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
            ListFlightStage(
                flight = state.flight, open = open, itemsById = itemsById, art = art, backEnabled = true, onBack = { state.back() },
                drawer = {
                    ListsScreen(
                        catalog, null, itemsById, state, ListsChoices(), art.cover, actions(),
                        libraryName = "Kavita", onSearchLibrary = {}, contentTopInset = AppTopBarDefaults.contentInset,
                        modifier = Modifier.padding(top = edges.calculateTopPadding()), art = art,
                        contentBottomInset = edges.calculateBottomPadding(),
                    )
                },
                page = { list ->
                    UserListPage(
                        list, list.books(itemsById, progress), art.cover, {}, {}, {}, {}, top, { state.isPageScrolled = it },
                        Modifier.fillMaxSize(), onAddBooks = if (list.takesBooksByHand) ({}) else null, canSelect = true,
                        keepDownloadedLine = if (list.kind == UserListKind.User && list.entries.isNotEmpty()) "In reading order" else null,
                        tones = art.tones, contentBottomInset = edges.calculateBottomPadding(),
                    )
                },
            )
        }
    }

    private fun actions() = ListsScreenActions(
        onFilterChange = { state.filter = it }, onPlaceChoiceChange = { _, _ -> }, onOpenList = { state.openList(it.id) }, onContinue = {},
        onOpenBook = {}, onPin = { _, _ -> }, onHide = { _, _ -> }, onEdit = {}, onSelectionChange = {}, onShowWhatListsShows = {},
    )

    @Composable
    private fun Cover(item: ReadableItem, modifier: Modifier = Modifier) {
        val picture = rememberPicture(item)
        if (picture == null) LibraryCover(item, modifier = modifier)
        else Image(picture.asImageBitmap(), null, modifier.clip(RoundedCornerShape(5.dp)), contentScale = ContentScale.Crop)
    }

    @Composable
    private fun rememberPicture(item: ReadableItem): Bitmap? {
        val cache = LocalContext.current.cacheDir
        return remember(item.id) {
            val picture = pictures[item.id.substringAfter('-').toInt() % pictures.size]
            cache.resolve("loop-$picture.jpg").takeIf { it.isFile }?.let { BitmapFactory.decodeFile(it.path) }
        }
    }

    private fun list(
        id: String,
        name: String,
        holds: IntRange,
        kind: UserListKind = UserListKind.User,
        source: SourceType? = null,
    ) = UserList(
        id = id, name = name, description = null, kind = kind, order = UserListOrder.Custom, hideFinished = false,
        createdAtEpochMillis = 1L, updatedAtEpochMillis = 1L, lastOpenedAtEpochMillis = 1L,
        entries = holds.mapIndexed { place, book -> books[book % books.size].toUserListEntry(place, 1L) },
        server = source?.let { ServerListRef(it, id, isOwned = true) },
    )

    private fun ownLists() = listOf(
        list("want", "Want to read", 0 until 5, UserListKind.WantToRead),
        list("winter", "Winter evenings", 3 until 12),
        list("sea", "Books by the sea with a rather long name for a folder", 8 until 22),
        list("empty", "Later", IntRange.EMPTY),
        list("done", "Finished", 12 until 34, UserListKind.Finished),
    )

    private fun serverLists(count: Int) =
        listOf(list("order", "Saga in order", 15 until 37, UserListKind.ServerReadingList, SourceType.KAVITA)) +
            List(count) {
                list("kavita-$it", "Kavita list ${it + 1}", 17 + it until 21 + it, UserListKind.ServerReadingList, SourceType.KAVITA)
            } +
            list("shelf", "Book club", 7 until 13, UserListKind.ServerShelf, SourceType.GRIMMORY)

    private companion object {
        const val FlightFrames = 9
        const val BackFrames = 7
        const val Jumps = 24
        const val GapShows = 92
    }
}
