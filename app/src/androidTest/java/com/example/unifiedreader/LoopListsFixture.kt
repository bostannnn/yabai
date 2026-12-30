package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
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
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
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

/** Shared book covers, edge-to-edge drawer and page for the Lists checks and the manual walkthrough. */
internal class LoopListsFixture {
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
    val state = ListsRouteState()
    var own by mutableStateOf(ownLists())
    var theme by mutableStateOf(ThemeMode.Graphite)
    var servers by mutableStateOf(serverLists(5))

    var preferences by mutableStateOf(mapOf("order" to ListPreference(pinnedAtEpochMillis = 1L)))
    var sourceOrder = SourceType.entries.toList()
    private var choices by mutableStateOf(ListsChoices())

    @Composable
    fun Content() {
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
        val catalog = remember(own, servers, preferences, sourceOrder) {
            ListsCatalog(own, servers, preferences, ListsShowing(), progress, sourceOrder)
        }
        val top = edges.calculateTopPadding() + AppTopBarDefaults.contentInset
        val open = (own + servers).firstOrNull { it.id == state.openListId }
        SideEffect { state.openListSnapshot = open }
        Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
            ListFlightStage(
                flight = state.flight, open = open, itemsById = itemsById, art = art, backEnabled = true, onBack = { state.back() },
                drawer = {
                    ListsScreen(
                        catalog, null, itemsById, state, choices, art.cover, actions(),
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
        onFilterChange = { state.filter = it },
        onPlaceChoiceChange = { place, choice -> choices = choices.copy(places = choices.places + (place.key to choice)) },
        onOpenList = { state.openList(it.id) },
        onContinue = {},
        onOpenBook = {},
        onPin = { lists, pin -> update(lists) { it.copy(pinnedAtEpochMillis = if (pin) System.currentTimeMillis() else null) } },
        onHide = { lists, hide -> update(lists) { it.copy(hidden = hide, pinnedAtEpochMillis = null) } },
        onEdit = {},
        onSelectionChange = {},
        onShowWhatListsShows = {},
    )

    private fun update(lists: List<UserList>, change: (ListPreference) -> ListPreference) {
        preferences = preferences + lists.associate { it.id to change(preferences[it.id] ?: ListPreference()) }
    }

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

    fun list(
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

    fun serverLists(count: Int) =
        listOf(list("order", "Saga in order", 15 until 37, UserListKind.ServerReadingList, SourceType.KAVITA)) +
            List(count) {
                list("kavita-$it", "Kavita list ${it + 1}", 17 + it until 21 + it, UserListKind.ServerReadingList, SourceType.KAVITA)
            } +
            list("shelf", "Book club", 7 until 13, UserListKind.ServerShelf, SourceType.GRIMMORY)
}
