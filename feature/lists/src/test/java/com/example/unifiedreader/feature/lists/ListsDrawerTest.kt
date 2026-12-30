package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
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
    fun `All headings count folded lists just like the tabs on every server and Your lists`() {
        val other = list("g1", UserListKind.ServerShelf, SourceType.GRIMMORY)
        val orbit = List(34) { list("o$it", UserListKind.ServerShelf, SourceType.BOOKORBIT) }
        val finished = listOf(yours.first(), servers.first(), other, orbit.last())
        val read = ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true)
        val progress = finished.associate { it.entries.single().itemId to read }
        val catalog = ListsCatalog(yours, servers + other + orbit, emptyMap(), ListsShowing(), progress)
        val headers = catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 3)
            .flatten().map { it.cell }.filterIsInstance<ListsCell.Heading>()
        assertEquals(34, headers.single { it.title == "BookOrbit" }.count)
        assertEquals(catalog.places.drop(1).associate { it.first.label() to it.second }, headers.associate { it.title to it.count })
    }

    @Test
    fun `one column lays every place in one pile, pinned first and Finished last of yours`() {
        val pile = catalog(mapOf("k3" to ListPreference(pinnedAtEpochMillis = 1))).drawer(columns = 1).single()

        assertEquals("k3", pile.lists.first().id)
        assertEquals(listOf("a", "b", "done"), pile.lists.map(UserList::id).filter { it in setOf("a", "b", "done") })
        assertEquals(9, pile.lists.size)
        assertEquals("done", pile.lists[3].id)
    }

    @Test
    fun `each place gets a pile in rail order with its pins first and no blanks`() {
        val catalog = catalog(mapOf("k3" to ListPreference(pinnedAtEpochMillis = 1)))
        val columns = catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 3)
        val folders = columns.map { it.map(PlacedListsCell::cell).filterIsInstance<ListsCell.Folder>() }
        assertEquals(listOf(3, 5, 1), folders.map { it.size })
        assertEquals("k3", folders[1].first().list.id)
        assertEquals(9, folders.flatten().map { it.key }.distinct().size)
        assertTrue(folders.all { it.last().last && it.count(ListsCell.Folder::last) == 1 })
        assertTrue(columns.all { it.first().cell is ListsCell.Heading })
    }

    @Test
    fun `a spare splits the biggest place and both sides end on real folders`() {
        val catalog = ListsCatalog(yours.take(1), servers.take(5), emptyMap(), ListsShowing(), emptyMap())
        val columns = catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 3)
        val folders = columns.map { it.map(PlacedListsCell::cell).filterIsInstance<ListsCell.Folder>() }
        assertEquals(listOf("k0", "k2", "k4"), folders[1].map { it.list.id })
        assertEquals(listOf("k1", "k3"), folders[2].map { it.list.id })
        assertEquals(listOf(0, 2, 1), columns.map { it.lastFolderIndex() })
        assertEquals(ListsPileSlot(ListsPileRun(1, 2), 1), folders[2].last().slot)
        assertEquals(348, columns[1].measuredClearance())
        assertEquals(24, columns[2].measuredClearance())
    }

    @Test
    fun `the next place starts over after its heading under the shortest pile`() {
        val columns = catalog().buildListsColumns(ListsShown(ListsFilter.All), null, 2)
        val first = columns.first().map { it.cell }
        assertEquals(2, first.count { it is ListsCell.Heading })
        assertEquals(ListsPileRun(1, 3), (first[1] as ListsCell.Folder).slot.run)
        assertEquals(ListsPileRun(5, 1), (first.last() as ListsCell.Folder).slot.run)
        assertEquals(0, columns.first().lastFolderIndex())
        assertEquals(4, columns.last().lastFolderIndex())
    }

    @Test
    fun `Recent precedes main only on the left and the partial row ends each pile locally`() {
        val catalog = catalog()
        val filter = ListsFilter.Server(SourceType.KAVITA)
        val page = catalog.placePage(filter, ListsChoices().placeChoice(filter))
        val columns = catalog.buildListsColumns(ListsShown(filter, page), null, 3)
        val folders = columns.map { it.map(PlacedListsCell::cell).filterIsInstance<ListsCell.Folder>() }
        assertEquals(listOf(5, 0, 0), folders.map { column -> column.count { it.section == "recent" } })
        assertEquals(listOf("k0", "k3"), folders.first().drop(5).map { it.list.id })
        assertEquals(listOf("k1", "k4"), folders[1].map { it.list.id })
        assertEquals(listOf("k2"), folders.last().map { it.list.id })
        assertEquals(listOf(1, 1, 0), columns.map { it.lastFolderIndex() })
        assertEquals(7, folders.first().last().slot.run.first)
    }

    @Test
    fun `the All caption and the place folds close only the first column and expand at its width`() {
        val catalog = catalog(mapOf("k4" to ListPreference(hidden = true)))
        val all = catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 3)
        assertEquals(ListsCell.Hidden(1), all.first().last().cell)
        assertEquals(288, all.first().measuredClearance())
        assertTrue(all.drop(1).all { it.last().cell is ListsCell.Folder })
        val filter = ListsFilter.Server(SourceType.KAVITA)
        val page = catalog.placePage(filter, ListsChoices().placeChoice(filter)).copy(finished = yours)
        val folded = catalog.buildListsColumns(ListsShown(filter, page), null, 3).first()
        assertTrue(folded.last().cell is ListsCell.Folds)
        assertEquals(196, folded.measuredClearance())
        for (fold in ListsFold.entries) {
            val columns = catalog.buildListsColumns(ListsShown(filter, page), fold, 3)
            val first = columns.first().map { it.cell }
            assertEquals(48, columns.first().measuredClearance(viewport = 200, under = 48, onlyLast = true))
            assertTrue(first.last() is ListsCell.Rows)
            assertTrue(first.filterIsInstance<ListsCell.Rows>().all { it.lists.size == 1 })
            assertTrue(first.dropLastWhile { it is ListsCell.Rows }.last() is ListsCell.Folds)
            assertTrue(columns.drop(1).all { it.last().cell is ListsCell.Folder })
        }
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
        val cells = catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 1).single()
        val folders = cells.map { it.cell }.filterIsInstance<ListsCell.Folder>()

        assertEquals(2, folders.size)
        catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 3)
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

    @Test
    fun `return uses the front folder and pixel offset even when the lazy item is its covered predecessor`() {
        val metrics = AppFolderDrawerMetrics(132f, 8f)
        val catalog = catalog()
        val before = catalog.buildListsColumns(ListsShown(ListsFilter.All), null, 3)[1]
        val lead = before.lead(2, 123, metrics)
        assertEquals(ListsLead("folder:k2", 7), lead)
        val newList = list("new", UserListKind.ServerReadingList, SourceType.KAVITA)
        val refreshed = ListsCatalog(yours, listOf(newList) + servers, emptyMap(), ListsShowing(), emptyMap())
        val after = refreshed.buildListsColumns(ListsShown(ListsFilter.All), null, 3)[1]
        val target = requireNotNull(after.target(lead, metrics))
        assertEquals(4, target.index)
        assertEquals(-17, target.offset)
        assertEquals(lead, after.lead(target.index - 1, 132 + target.offset, metrics))
    }

    @Test
    fun `matching headings on a split place remember separate columns and transfer their own folder`() {
        val catalog = catalog()
        val filter = ListsFilter.Server(SourceType.KAVITA)
        val page = catalog.placePage(filter, ListsChoices().placeChoice(filter))
        val columns = catalog.buildListsColumns(ListsShown(filter, page), null, 3)
        val places = ListsColumnPlaces()
        val leads = columns.map { it.lead(0, 0, AppFolderDrawerMetrics(132f, 8f)) }
        places.record(filter.key, leads, 2)
        val restored = places.positions(filter.key, columns.map { column -> column.map { it.cell.key } })
        assertEquals(2, restored.touched)
        assertEquals(leads, restored.leads)
        assertEquals(ListsLead("folder:k2", 0), places.pending(filter.key))
    }

    @Test
    fun `a visit starting on a selected place assigns the fourth place before returning to All`() {
        val fourth = list("orbit", UserListKind.ServerShelf, SourceType.BOOKORBIT)
        val initial = ListsCatalog(yours, servers + fourth, emptyMap(), ListsShowing(), emptyMap())
        val filter = ListsFilter.Yours
        val page = initial.placePage(filter, ListsChoices().placeChoice(filter))
        val places = ListsColumnPlaces()
        val plan = initial.planListsColumns(ListsShown(filter, page), null, 3, places.deals)
        places.deals.commit(plan, complete = true)
        val more = List(8) { list("more$it", UserListKind.ServerShelf, SourceType.GRIMMORY) }
        val refresh = ListsCatalog(yours, servers + more + fourth, emptyMap(), ListsShowing(), emptyMap())
        val columns = refresh.buildListsColumns(ListsShown(ListsFilter.All), null, 3, places.deals)
        assertEquals("folder:orbit", columns.last().last().cell.key)
        places.endVisit()
        val reopened = refresh.buildListsColumns(ListsShown(ListsFilter.All), null, 3, places.deals)
        assertEquals("folder:orbit", reopened.first().last().cell.key)
    }

    private fun entry(id: String, index: Int) = ReadableItem(
        id = id, sourceType = SourceType.LOCAL, libraryId = "test", title = "Book $index", format = FormatType.EPUB,
    ).toUserListEntry(position = index, addedAtEpochMillis = 1L)
}
