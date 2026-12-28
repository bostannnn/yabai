package com.example.unifiedreader.feature.lists

import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ListsDrawerTest {
    private fun list(id: String, kind: UserListKind = UserListKind.User, source: SourceType? = null, books: Int = 1) = UserList(
        id = id, name = id, description = null, kind = kind, order = UserListOrder.Custom, hideFinished = false,
        createdAtEpochMillis = 1L, updatedAtEpochMillis = 1L, lastOpenedAtEpochMillis = 1L,
        entries = List(books) { index -> entry("$id-$index", index) },
        server = source?.let { ServerListRef(it, id, isOwned = true) },
    )

    private val yours = listOf(list("a"), list("b"), list("done", UserListKind.Finished))
    private val servers = List(5) { list("k$it", UserListKind.ServerReadingList, SourceType.KAVITA) } +
        list("g0", UserListKind.ServerShelf, SourceType.GRIMMORY)

    private fun catalog(preferences: Map<String, ListPreference> = emptyMap(), recency: ListsRecency = ListsRecency()) =
        ListsCatalog(yours, servers, preferences, ListsShowing(), emptyMap()).holding(recency)

    @Test
    fun `one column lays every place in one pile, pinned first and Finished last of yours`() {
        val pile = catalog(mapOf("k3" to ListPreference(pinnedAtEpochMillis = 1))).drawer(columns = 1).single()

        assertEquals("k3", pile.lists.first().id)
        assertEquals(listOf("a", "b", "done"), pile.lists.map(UserList::id).filter { it in setOf("a", "b", "done") })
        assertEquals(9, pile.lists.size)
        assertEquals("done", pile.lists[3].id)
    }

    @Test
    fun `more columns give each place its own pile, and a spare column goes to the highest`() {
        val sections = catalog().drawer(columns = 3)
        assertEquals(3, sections.size)

        val two = drawerBands(sections.take(2), columns = 3).single()
        val widest = two.maxBy { it.first.lists.size }
        assertEquals(2, widest.second)
        assertEquals(3, two.sumOf { it.second })
        assertEquals(2, drawerBands(sections, columns = 2).size)
    }

    @Test
    fun `cells fill every line, with blanks beside a shorter pile and one key each`() {
        val cells = buildListsCells(catalog(), ListsFilter.All, null, null, "", null, columns = 3, rowColumns = 2).map { it.cell }
        val drawer = cells.filter { it is ListsCell.Folder || it is ListsCell.Blank }

        assertEquals(0, drawer.size % 3)
        assertEquals(9, drawer.count { it is ListsCell.Folder })
        assertTrue(drawer.takeLast(3).filterIsInstance<ListsCell.Folder>().all(ListsCell.Folder::last))
        assertEquals(cells.size, cells.map(ListsCell::key).toSet().size)
    }

    @Test
    fun `a short place stays beside a spanning place and the final blank still leaves room`() {
        val catalog = ListsCatalog(yours.take(1), servers.take(5), emptyMap(), ListsShowing(), emptyMap())
        val cells = buildListsCells(catalog, ListsFilter.All, null, null, "", null, columns = 3, rowColumns = 2)
        val headings = cells.map { it.cell }.filterIsInstance<ListsCell.Heading>()
        val folders = cells.map { it.cell }.filterIsInstance<ListsCell.Folder>()
        val band = ListsBand(first = 3, columns = 3, rows = 3)

        assertEquals(listOf(1, 2), headings.map { it.columns })
        assertEquals(ListsPileSlot(band, 0, 0, 1), folders.first().slot)
        assertEquals(ListsPileSlot(band, 2, 1, 2), folders[4].slot)
        assertEquals(ListsPileSlot(band, 1, 2, 3), folders.last().slot)
        assertTrue(cells.last().cell is ListsCell.Blank)
        assertEquals(2, cells.lastFolderIndex())
        assertEquals(ListsPileEnd(348.dp), cells.pileEnd(600.dp, 236.dp, 24.dp, columns = 3))
        val caption = PlacedListsCell(ListsCell.Hidden(1), 8.dp, 0.dp)
        assertEquals(ListsPileEnd(24.dp, 324.dp), (cells + caption).pileEnd(600.dp, 236.dp, 24.dp, columns = 3))
    }

    @Test
    fun `the next band starts its rows over after the headings`() {
        val cells = buildListsCells(catalog(), ListsFilter.All, null, null, "", null, columns = 2, rowColumns = 2)
        val folders = cells.map { it.cell }.filterIsInstance<ListsCell.Folder>()
        val first = folders.first().slot.band
        val second = folders.last().slot.band

        assertEquals(ListsBand(3, 2, 5), first)
        assertEquals(first.items.last + 2, second.first)
        assertEquals(0, cells.lastFolderIndex())
    }

    @Test
    fun `Recent and the main section fill rows independently on a place page`() {
        val catalog = catalog()
        val filter = ListsFilter.Server(SourceType.KAVITA)
        val page = catalog.placePage(filter, ListsChoices().placeChoice(filter))
        val cells = buildListsCells(catalog, filter, page, null, "", null, columns = 3, rowColumns = 2)
        val folders = cells.map { it.cell }.filterIsInstance<ListsCell.Folder>()
        val recent = folders.filter { it.section == "recent" }
        val main = folders.filter { it.section == "main" }

        assertEquals(5, recent.size)
        assertEquals(recent.last().slot.band.items.last + 2, main.first().slot.band.first)
        assertEquals(listOf(0, 1, 2, 0, 1), main.map { it.slot.column })
        assertEquals(listOf(2, 2, 1, 2, 2), main.map { it.slot.count })
        assertEquals(1, cells.lastFolderIndex())
        val folded = PlacedListsCell(ListsCell.Folds(emptyList(), yours), 8.dp, 0.dp)
        assertEquals(ListsPileEnd(24.dp, 332.dp), (cells + folded).pileEnd(600.dp, 236.dp, 24.dp, columns = 3))
    }

    @Test
    fun `building the drawer reads no subtitle progress and showing a folder twice reads it once`() {
        val reads = mutableListOf<String>()
        val progress = object : Map<String, ItemProgressSummary> by emptyMap() {
            override fun get(key: String): ItemProgressSummary? {
                reads += key
                return if (key == "a-0") ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true) else null
            }
        }
        val showing = ListsShowing(finished = ListsFinished.WithTheRest)
        val catalog = ListsCatalog(listOf(list("a", books = 2), list("b")), emptyList(), emptyMap(), showing, progress)
        val cells = buildListsCells(catalog, ListsFilter.All, null, null, "", null, columns = 1, rowColumns = 1)
        val folders = cells.map { it.cell }.filterIsInstance<ListsCell.Folder>()

        assertEquals(2, folders.size)
        assertTrue(reads.isEmpty())
        repeat(2) { assertEquals("1 of 2 read · Your lists", folders.first().line) }
        assertEquals(listOf("a-0", "a-1"), reads)
    }

    @Test
    fun `a list you opened keeps its place until the next visit`() {
        val opened = mapOf("k4" to ListPreference(openedAtEpochMillis = 90))
        val before = catalog().sortLists(servers, ListsSort.Recent, ListsFilter.Server(SourceType.KAVITA)).map(UserList::id)
        val held = ListsRecency().holding(servers[4], preference = null)

        assertEquals("k4", catalog(opened).sortLists(servers, ListsSort.Recent, ListsFilter.Server(SourceType.KAVITA)).first().id)
        val during = catalog(opened, held).sortLists(servers, ListsSort.Recent, ListsFilter.Server(SourceType.KAVITA)).map(UserList::id)
        assertEquals(before, during)
    }

    private fun entry(id: String, index: Int) = ReadableItem(
        id = id, sourceType = SourceType.LOCAL, libraryId = "test", title = "Book $index", format = FormatType.EPUB,
    ).toUserListEntry(position = index, addedAtEpochMillis = 1L)
}
