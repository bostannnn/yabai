package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ListsSearchTest {
    private val item = ReadableItem(
        id = "book", sourceType = SourceType.LOCAL, libraryId = "test", title = "The Blue Moón", format = FormatType.EPUB,
        bookMetadata = BookMetadata(author = "José García", seriesName = "Northern Skies"),
    )
    private val entry = item.toUserListEntry(0, 1)
    private val mine = UserList(
        id = "own", name = "Café du Jour", description = null, kind = UserListKind.User, order = UserListOrder.Custom,
        hideFinished = false, createdAtEpochMillis = 1, updatedAtEpochMillis = 1, lastOpenedAtEpochMillis = 1,
        entries = listOf(entry),
    )
    private val shared = mine.copy(
        id = "shared", name = "Night Run", kind = UserListKind.ServerShelf, order = UserListOrder.Title,
        server = ServerListRef(SourceType.GRIMMORY, "shelf", isOwned = false),
    )

    @Test
    fun `words in any order ignore case and accents in names titles authors and series`() {
        val catalog = ListsCatalog(listOf(mine), listOf(shared), emptyMap(), ListsShowing(), emptyMap())
        assertEquals(listOf(mine), catalog.search("  JOUR  cafe\u0301 ").lists)
        val book = catalog.search("moon BLU").books.single()
        assertEquals("In Café du Jour, 1 of 1 · Night Run", book.whereLine())
        assertEquals("José García", book.byline(item, item.title))
        assertEquals(book, catalog.search("garcia JOSE").books.single())
        assertEquals(book, catalog.search("skies north", mapOf(item.id to item)).books.single())
        assertTrue(catalog.search("moon red").books.isEmpty())
        assertTrue(catalog.search("  ").lists.isEmpty())
    }

    @Test
    fun `hidden names books and memberships are left out whether hidden individually or by a switch`() {
        val secret = shared.copy(entries = listOf(entry, entry.copy(itemId = "secret", title = "Top Secret")))
        val hidden = mapOf(secret.id to ListPreference(hidden = true))
        val switch = ListsShowing(hideOthers = setOf(SourceType.GRIMMORY))
        for (catalog in listOf(
            ListsCatalog(listOf(mine), listOf(secret), hidden, ListsShowing(), emptyMap()),
            ListsCatalog(listOf(mine), listOf(secret), emptyMap(), switch, emptyMap()),
        )) {
            assertTrue(catalog.search("night").lists.isEmpty())
            assertTrue(catalog.search("secret").books.isEmpty())
            assertEquals(listOf(mine), catalog.search("moon").books.single().lists)
        }
    }

    @Test
    fun `folded lists can be found unless read through lists are hidden`() {
        val progress = mapOf(item.id to ItemProgressSummary("", 1f, isFinished = true))
        for (setting in ListsFinished.entries) {
            val catalog = ListsCatalog(listOf(mine), emptyList(), emptyMap(), ListsShowing(finished = setting), progress)
            assertEquals(setting == ListsFinished.Hide, catalog.search("cafe").lists.isEmpty())
            assertEquals(setting == ListsFinished.Hide, catalog.search("blue").books.isEmpty())
        }
    }

    @Test
    fun `a newer copy can match without losing the other membership`() {
        val old = mine.copy(entries = listOf(entry.copy(title = "Earlier", primaryText = "Earlier")))
        val catalog = ListsCatalog(listOf(old), listOf(shared), emptyMap(), ListsShowing(), emptyMap())
        assertEquals(listOf(old, shared), catalog.search("moon").books.single().lists)
    }

    @Test
    fun `the last row keeps the selected source and the actual words`() {
        assertEquals("Search Kavita for “moon”", searchLibraryLabel("Kavita", "moon"))
        assertEquals("Search Grimmory for “Café Noir”", searchLibraryLabel("Grimmory", "  Café Noir "))
    }

    @Test
    fun `Back ends even an empty search before it leaves the place`() {
        val state = ListsRouteState(filter = ListsFilter.Yours, searchQuery = "moon")
        assertTrue(state.back())
        assertEquals("", state.searchQuery)
        assertFalse(state.isSearching)
        assertEquals(ListsFilter.Yours, state.filter)
        state.isSearching = true
        assertTrue(state.back())
        assertEquals(ListsFilter.Yours, state.filter)
        assertTrue(state.back())
        assertEquals(ListsFilter.All, state.filter)
        assertFalse(state.canGoBack)
    }

    @Test
    fun `All keeps pins first and sorts each place without changing the saved server sort`() {
        val next = mine.copy(id = "next", name = "Before")
        val pinned = mine.copy(id = "pinned", name = "Last")
        val preferences = mapOf(pinned.id to ListPreference(pinnedAtEpochMillis = 1))
        val catalog = ListsCatalog(listOf(mine, next, pinned), listOf(shared), preferences, ListsShowing(), emptyMap())
        val choices = ListsChoices()
        assertEquals(ListsSort.Recent, choices.placeChoice(ListsFilter.All).sort)
        assertEquals(listOf(pinned, mine, next, shared), catalog.drawer(1).single().lists)
        assertEquals(listOf(pinned, next, mine, shared), catalog.drawer(1, ListsSort.Name).single().lists)
        assertEquals(ListsSort.Name, choices.placeChoice(ListsFilter.Server(SourceType.GRIMMORY)).sort)
    }
}
