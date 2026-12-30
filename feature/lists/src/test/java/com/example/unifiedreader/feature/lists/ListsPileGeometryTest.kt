package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ListsPileGeometryTest {
    private val metrics = AppFolderDrawerMetrics(pitch = 132f, edge = 8f)

    @Test
    fun `each run measures only its own items after its headings`() {
        val run = ListsPileRun(first = 17, count = 300)
        assertEquals(26430f, run.scrolled(217, -30, metrics.pitch), 0f)
        assertEquals(30f, ListsPileRun(1, 3).scrolled(1, -30, metrics.pitch), 0f)
        assertFalse(16 in run.items)
        assertFalse(317 in run.items)
    }

    @Test
    fun `each lazy column keeps four edges at its own stop and leaves with its own last folder`() {
        for (count in listOf(120, 300)) {
            val run = ListsPileRun(3, count)
            val end = metrics.scrolledTo(count - 1)
            val last = ListsPileSlot(run, count - 1)
            assertEquals(listOf(0f, 8f, 16f, 24f, 32f), (count - 5 until count).map { top(ListsPileSlot(run, it), end) })
            assertTrue(ListsPileSlot(run, count - 6).pose(end, metrics).depth > AppFolderDrawerMetrics.Hidden)
            assertEquals(0f, last.pose(end, metrics).depth, 0f)
            assertEquals(12f, top(last, end + 20f), 0f)
        }
    }

    @Test
    fun `one folder leaves immediately when its own next section arrives`() {
        val only = ListsPileSlot(ListsPileRun(4, 1), 0)
        assertEquals(24f, top(only, -24f), 0f)
        assertEquals(0f, top(only, 0f), 0f)
        assertEquals(-10f, top(only, 10f), 0f)
    }

    @Test
    fun `a partial last row has two independent stops`() {
        val left = ListsPileSlot(ListsPileRun(4, 3), 1)
        val right = ListsPileSlot(ListsPileRun(1, 2), 1)
        val half = (metrics.scrolledTo(1) + metrics.scrolledTo(2)) / 2
        val rightStop = metrics.scrolledTo(1)
        val held = right.pose(rightStop, metrics)
        for (leftScroll in listOf(half, metrics.scrolledTo(2))) {
            val poses = listOf(left, right).zip(listOf(leftScroll, rightStop)) { slot, at -> slot.pose(at, metrics) }
            assertEquals(held, poses.last())
            assertEquals(8f, top(right, rightStop), 0f)
            assertEquals(if (leftScroll == half) 0.5f else 1f, poses.first().depth, 0f)
        }
        assertEquals(16f, top(ListsPileSlot(left.run, 2), metrics.scrolledTo(2)), 0f)
        assertEquals(-54f, top(right, rightStop + 62f), 0f)
        assertEquals(0f, right.pose(rightStop + 62f, metrics).depth, 0f)
    }

    @Test
    fun `a jump addresses just the matching column after its own heading and at most four edges`() {
        val (letters, columns) = letters()
        for ((letter, index) in listOf('A' to 0, 'B' to 4, 'C' to 5, 'D' to 9, 'Z' to 59)) {
            val target = requireNotNull(letters.target(letter, metrics))
            val cell = columns[target.column][target.index].cell as ListsCell.Folder
            val run = cell.slot.run
            assertEquals(index.toString(), cell.list.id)
            assertEquals(index % 3, target.column)
            assertEquals(run.first + index / 3, target.index)
            assertEquals(-8 * minOf(index / 3, 4), target.offset)
            val distance = run.scrolled(target.index, -target.offset, metrics.pitch)
            assertEquals(index / 3, run.front(distance, metrics))
        }
    }

    @Test
    fun `the letter follows the active column even when two letters start side by side`() {
        val letters = letters().first
        assertEquals('A', letters.current(0, 1))
        assertEquals('B', letters.current(1, 1))
        assertEquals('C', letters.current(2, 1))
        assertEquals('C', letters.current(1, 2))
    }

    private fun letters(): Pair<ListsLetters, List<List<PlacedListsCell>>> {
        val lists = List(60) { index ->
            val letter = when (index) {
                in 0..3 -> 'A'
                4 -> 'B'
                in 5..8 -> 'C'
                59 -> 'Z'
                else -> 'D'
            }
            UserList("$index", "$letter${index.toString().padStart(2, '0')}", null, UserListKind.User,
                UserListOrder.Custom, false, 1, 1, 1, emptyList())
        }
        val catalog = ListsCatalog(lists, emptyList(), emptyMap(), ListsShowing(), emptyMap())
        val filter = ListsFilter.Yours
        val page = catalog.placePage(filter, ListsChoices().placeChoice(filter).copy(sort = ListsSort.Name))
        val columns = catalog.buildListsColumns(ListsShown(filter, page), null, 3)
        return ListsLetters(page.groups, columns) to columns
    }

    @Test
    fun `a single column still follows the phone drawer past the last stop`() {
        val phone = AppFolderDrawerMetrics(112f, 8f)
        val run = ListsPileRun(2, 12)
        repeat(run.count) { row ->
            val slot = ListsPileSlot(run, row)
            for (scroll in -10..1500 step 5) {
                val at = scroll.toFloat()
                val pose = slot.pose(at, phone)
                assertEquals(phone.top(row, at, run.count), row * phone.pitch - at + pose.shift, 0.001f)
                assertEquals(phone.depth(row, at, run.count), pose.depth, 0f)
            }
        }
    }

    private fun top(slot: ListsPileSlot, scroll: Float): Float =
        slot.row * metrics.pitch - scroll + slot.pose(scroll, metrics).shift
}
