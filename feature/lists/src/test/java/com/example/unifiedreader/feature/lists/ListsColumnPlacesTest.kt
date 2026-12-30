package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ListsColumnPlacesTest {
    private val metrics = AppFolderDrawerMetrics(132f, 8f)
    private val server = ListsFilter.Server(SourceType.KAVITA)
    private val places = ListsRouteState().drawerPlaces
    private val choice = ListsChoices().placeChoice(server)
    private val lists = List(140) { index ->
        UserList(
            "$index", "A${index.toString().padStart(3, '0')}", null, UserListKind.ServerReadingList,
            UserListOrder.Custom, false, 1, 1, 0, emptyList(), server = ServerListRef(SourceType.KAVITA, "$index", true),
        )
    }

    private fun plan(
        rows: List<UserList>,
        order: ListsPlaceChoice = choice,
        prefs: Map<String, ListPreference> = emptyMap(),
    ): ListsColumnPlan {
        val catalog = ListsCatalog(emptyList(), rows, prefs, ListsShowing(), emptyMap())
        val shown = ListsShown(server, catalog.placePage(server, order))
        return catalog.planListsColumns(shown, places.deals.fold(server.key), 2, places.deals)
    }

    private fun open(plan: ListsColumnPlan) = plan.columns.also { places.deals.commit(plan, complete = true) }

    @Test
    fun twoColumnsDiscardThirdFolderAndItsNeighbours() {
        val third = ListsLead("folder:8", 17)
        val three = listOf(listOf("folder:0"), listOf("folder:1"), listOf("folder:2", third.key, "folder:11"))
        val leads = listOf(ListsLead("folder:0", 5), ListsLead("folder:1", 8), third)
        places.record(server.key, leads, 2, three)
        val two = listOf(listOf("folder:0", third.key), listOf("folder:1"))
        assertEquals(ListsPositions(listOf(third, null), 0), places.positions(server.key, two))
        val pair = listOf(ListsLead("folder:0", 1), ListsLead("folder:1", 2))
        places.record(server.key, pair, 1, two)
        val restored = ListsColumnPlaces.restore(places.save())
        assertEquals(ListsPositions(leads, 2), restored.positions(server.key, three))
        assertEquals(ListsPositions(pair, 1), restored.positions(server.key, two))
        assertEquals(pair.last(), restored.pending(server.key))
        val removed = three.map { it - third.key }
        assertEquals(ListsLead("folder:11", 17), places.positions(server.key, removed).leads.last())
    }

    @Test
    fun `inserting at 50 between leaders 20 and 101 keeps both viewports and the letter target`() {
        val before = open(plan(lists))
        val leads = listOf(before[0].lead(11, 0, metrics), before[1].lead(51, 0, metrics))
        assertEquals(listOf(ListsLead("folder:20", 32), ListsLead("folder:101", 32)), leads)
        places.record(server.key, leads, 1, before.columnKeys())
        val extra = lists.first().copy(id = "new", name = "A049b")
        val changed = lists.mapIndexed { i, list -> if (i < 101) list else list.copy(name = "B" + list.name) } + extra
        val after = open(plan(changed))
        val keys = after.columnKeys()
        assertTrue("folder:new" in keys[0])
        assertEquals(before.columnKeys()[0], keys[0] - "folder:new")
        assertEquals(before.columnKeys()[1], keys[1])
        val restored = places.positions(server.key, keys)
        assertEquals(ListsPositions(leads, 1), restored)
        val left = ListsViewport(before[0], metrics, leads[0])
        val right = ListsViewport(before[1], metrics, leads[1])
        assertNull(left.update(after[0], metrics, restored.leads[0]))
        assertNull(right.update(after[1], metrics, restored.leads[1]))
        assertEquals(ListsTarget(0, 11, 0), after[0].target(restored.leads[0], metrics))
        assertEquals(ListsTarget(0, 51, 0), after[1].target(restored.leads[1], metrics))
        val page = ListsCatalog(emptyList(), changed, emptyMap(), ListsShowing(), emptyMap()).placePage(server, choice)
        val letters = ListsLetters(page.groups, after)
        assertEquals(ListsTarget(1, 51, -32), letters.target('B', metrics))
        assertEquals('B', letters.current(1, 50))
    }

    @Test
    fun `a deliberate sort deals again and each side finds its own nearest surviving anchor`() {
        val before = open(plan(lists))
        val leads = listOf(ListsLead("folder:20", 2), ListsLead("folder:101", 5))
        places.record(server.key, leads, 1, before.columnKeys())
        val extra = lists.first().copy(id = "new", name = "A049b")
        val sorted = plan(lists + extra, choice.copy(sort = ListsSort.Size))
        val after = open(sorted)
        val keys = after.columnKeys()
        assertTrue("folder:101" in keys[0])
        assertEquals(listOf(leads.first(), ListsLead("folder:102", 5)), places.positions(server.key, keys, sorted.order).leads)
    }

    @Test
    fun `a kind change deals the remaining folders in order after an insertion above both leaders`() {
        val mixed = lists.mapIndexed { i, list -> if (i % 2 == 0) list.copy(kind = UserListKind.ServerCollection) else list }
        val before = open(plan(mixed))
        val leads = listOf(ListsLead("folder:20", 2), ListsLead("folder:101", 5))
        places.record(server.key, leads, 1, before.columnKeys())
        val changed = mixed + lists.first().copy(id = "new", name = "A")
        val after = open(plan(changed))
        assertEquals(leads, places.positions(server.key, after.columnKeys()).leads)
        assertEquals(ListsTarget(0, 12, -30), after[0].target(leads.first(), metrics))
        val left = ListsViewport(before[0], metrics, leads.first())
        assertEquals(ListsTarget(0, 12, -30), left.update(after[0], metrics, leads.first()))
        val filtered = open(plan(changed, choice.copy(kind = ListsKind.ReadingLists)))
        assertEquals(listOf("folder:new", "folder:3"), filtered[0].drop(1).take(2).map { it.cell.key })
        assertEquals("folder:1", filtered[1][1].cell.key)
    }

    @Test
    fun `hiding the leader skips missing neighbours then falls back to the previous folder`() {
        val before = open(plan(lists))
        val lead = ListsLead("folder:101", 7)
        places.record(server.key, listOf(null, lead), 1, before.columnKeys())
        val hidden = listOf("101", "103").associateWith { ListPreference(hidden = true) }
        val after = open(plan(lists, prefs = hidden))
        assertEquals(ListsLead("folder:105", 7), places.positions(server.key, after.columnKeys()).leads[1])
        val shorter = open(plan(lists.take(101)))
        assertEquals(ListsLead("folder:99", 7), places.positions(server.key, shorter.columnKeys()).leads[1])
    }

    @Test
    fun `each place reopens its fold before restoring the row or its panel`() {
        val hidden = lists.take(50).associate { it.id to ListPreference(hidden = true) }
        places.deals.setFold(server.key, ListsFold.Hidden)
        val before = open(plan(lists, prefs = hidden))
        val lead = ListsLead("rows:hidden:35", 8)
        places.record(server.key, listOf(lead, null), 0, before.columnKeys())
        places.deals.setFold("yours", ListsFold.Finished)
        val returned = open(plan(lists, prefs = hidden))
        assertTrue(lead.key in returned.columnKeys()[0])
        assertEquals(lead, places.positions(server.key, returned.columnKeys()).leads.first())
        val after = open(plan(lists, prefs = hidden - "35"))
        assertEquals(ListsLead("folds", 0), places.positions(server.key, after.columnKeys()).leads.first())
        assertEquals(ListsFold.Finished, places.deals.fold("yours"))
        places.endVisit()
        assertNull(places.deals.fold(server.key))
    }

    @Test
    fun `incomplete and discarded proposals cannot take the spare from the larger server`() {
        val own = lists.take(4).map { it.copy(id = "own" + it.id, server = null, kind = UserListKind.User) }
        fun all(rows: List<UserList>, local: List<UserList> = own) =
            ListsCatalog(local, rows, emptyMap(), ListsShowing(), emptyMap())
                .planListsColumns(ListsShown(ListsFilter.All), null, 3, places.deals)
        val partial = all(emptyList())
        places.deals.commit(partial, complete = false)
        all(lists.take(1))
        val first = all(lists)
        val expected = listOf(listOf("yours"), listOf(server.key), listOf(server.key))
        assertEquals(expected, first.sections)
        open(first)
        assertEquals(expected, all(lists.take(2)).sections)
        places.endVisit()
        assertEquals(listOf("yours"), all(lists.take(2)).sections[1])
    }

    @Test
    fun `a later server goes below the shorter half of a split without moving its folders`() {
        val own = lists.take(4).map { it.copy(id = "own" + it.id, server = null, kind = UserListKind.User) }
        fun all(rows: List<UserList>) = ListsCatalog(own, rows, emptyMap(), ListsShowing(), emptyMap())
            .planListsColumns(ListsShown(ListsFilter.All), null, 3, places.deals)
        val before = open(all(lists.take(5))).columnKeys()
        val shelf = lists.first().copy(
            id = "shelf", server = ServerListRef(SourceType.GRIMMORY, "shelf", true), kind = UserListKind.ServerShelf,
        )
        val after = open(all(lists.take(5) + shelf)).columnKeys()
        assertEquals(before.take(2), after.take(2))
        assertEquals(before.last(), after.last().dropLast(2))
        assertEquals("folder:shelf", after.last().last())
    }

    @Test
    fun `collapse waits for the folder and an accepted request then splits at the single leader`() {
        val keys = open(plan(lists)).columnKeys()
        val left = ListsLead("folder:20", 26)
        val right = ListsLead("folder:101", 9)
        places.record(server.key, listOf(left, right), 1, keys)
        places.record("yours", listOf(ListsLead("other", 17), null), 0)
        places.collapse(server.key, null, complete = false) { error("Missing folder") }
        places.single(server.key, left)
        assertEquals(right, places.pending(server.key))
        val target = ListsTarget(0, 101, -23)
        places.collapse(server.key, target, complete = true) { false }
        assertEquals(right, places.pending(server.key))
        places.collapse(server.key, null, complete = true) { error("Missing folder") }
        assertNull(places.pending(server.key))
        places.record(server.key, listOf(left, right), 1, keys)
        places.collapse(server.key, target, complete = false) { it == target }
        assertNull(places.pending(server.key))
        val single = ListsLead("folder:41", 12)
        places.single(server.key, single)
        assertEquals(ListsPositions(listOf(left, single), 1), places.positions(server.key, keys))
        assertEquals(ListsLead("other", 17), places.positions("yours", listOf(listOf("other"), emptyList())).leads[0])
    }

    @Test
    fun `a changed left column cannot request a scroll on the right and pitch changes restore the offset`() {
        val before = open(plan(lists))
        val after = open(plan(lists.drop(2) + lists[1]))
        val right = ListsViewport(before[1], metrics, ListsLead("folder:101", 32))
        val state = right.list
        assertNull(right.update(after[1], metrics, ListsLead("folder:101", 32)))
        assertTrue(state === right.list)
        val tall = AppFolderDrawerMetrics(236f, 8f, 116f)
        assertEquals(ListsTarget(0, 51, 116), right.update(after[1], tall, ListsLead("folder:101", 32)))
        assertTrue(state === right.list)
    }

    @Test
    fun `a temporarily empty column remembers its folder during a refresh`() {
        val left = ListsLead("a", 26)
        val right = ListsLead("b", 9)
        places.record("all", listOf(left, right), 1)
        places.record("all", listOf(left, null), 1)
        assertEquals(listOf(left, right), places.positions("all", listOf(listOf("a"), listOf("b"))).leads)
    }
}
