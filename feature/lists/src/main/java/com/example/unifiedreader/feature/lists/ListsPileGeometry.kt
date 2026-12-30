package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.ui.components.AppFolderDrawerMetrics
import kotlin.math.ceil

/** One uninterrupted pile inside one lazy list. Its heading, if present, precedes [first]. */
internal data class ListsPileRun(val first: Int, val count: Int) {
    val items = first until first + count

    fun scrolled(index: Int, y: Int, pitch: Float): Float = (index - first) * pitch - y

    fun front(scrolled: Float, metrics: AppFolderDrawerMetrics): Int = metrics.reached(scrolled, count).toInt()

    fun offsetFor(row: Int, metrics: AppFolderDrawerMetrics): Int = ceil(metrics.scrolledTo(row) - row * metrics.pitch).toInt()
}

internal data class ListsPileSlot(val run: ListsPileRun, val row: Int) {
    fun pose(scrolled: Float, metrics: AppFolderDrawerMetrics): ListsFolderPose {
        val own = row * metrics.pitch - scrolled
        return ListsFolderPose(metrics.top(row, scrolled, run.count) - own, metrics.depth(row, scrolled, run.count))
    }
}

internal data class ListsFolderPose(val shift: Float, val depth: Float)

internal data class ListsTarget(val column: Int, val index: Int, val offset: Int)

/** The first folder of a letter can be anywhere after a refresh, including beside an empty pile. */
internal class ListsLetters(groups: List<ListsGroup>, columns: List<List<PlacedListsCell>>) {
    private val targets = mutableMapOf<Char, Pair<Int, ListsPileSlot>>()
    private val letters: List<List<Char?>>
    val runs: List<ListsPileRun?>

    init {
        val starts = groups.associateBy { it.lists.firstOrNull()?.id }
        val byId = groups.flatMap { group -> group.lists.map { it.id to group.letter } }.toMap()
        val folders = columns.map { cells ->
            cells.mapNotNull { (it.cell as? ListsCell.Folder)?.takeIf { folder -> folder.section == "main" } }
        }
        runs = folders.map { it.firstOrNull()?.slot?.run }
        letters = folders.mapIndexed { column, pile ->
            pile.map { folder ->
                starts[folder.list.id]?.letter?.let { targets[it] = column to folder.slot }
                byId[folder.list.id]
            }
        }
    }

    fun current(column: Int, row: Int): Char? = letters[column].getOrNull(row)

    fun target(letter: Char, metrics: AppFolderDrawerMetrics): ListsTarget? = targets[letter]?.let { (column, slot) ->
        ListsTarget(column, slot.run.first + slot.row, slot.run.offsetFor(slot.row, metrics))
    }
}
