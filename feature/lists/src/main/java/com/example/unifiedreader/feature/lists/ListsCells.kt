package com.example.unifiedreader.feature.lists

import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.ui.components.AppLayout

/** One lazy item of a drawer. */
internal sealed interface ListsCell {
    val key: String

    data class Card(val underWay: UserListUnderWay) : ListsCell {
        override val key = "card"
    }

    /** A section's name and total across the columns. */
    data class Heading(
        val id: String,
        val title: String,
        val count: Int?,
    ) : ListsCell {
        override val key = "heading:$id"
    }

    /** Recent may show a second copy of a folder. The main copy keeps its key across width changes. */
    data class Folder(
        val section: String,
        val list: UserList,
        private val subtitle: Lazy<String>,
        val slot: ListsPileSlot,
    ) : ListsCell {
        override val key = if (section == "recent") "recent:${list.id}" else "folder:${list.id}"
        val last = slot.row == slot.run.count - 1
        // Only a laid-out item reads this, and scrolling back to the same folder can reuse it.
        val line by subtitle
    }

    /**
     * One line of a panel of rows (one list, or two side by side on Expanded, each column its own
     * panel): [top] and [bottom] say whether it starts or ends its panels, and [nextCount] how many
     * rows the next line holds, so a column the last line leaves empty ends its panel here. A row's
     * line leaves out the kind under a kind's tab.
     */
    data class Rows(
        val section: String,
        val lists: List<UserList>,
        val top: Boolean,
        val bottom: Boolean,
        val nextCount: Int,
        val withKind: Boolean = true,
    ) : ListsCell {
        override val key = "rows:$section:${lists.first().id}"
    }

    data class Folds(val finished: List<UserList>, val hidden: List<UserList>) : ListsCell {
        override val key = "folds"
    }

    data class Hidden(val count: Int) : ListsCell {
        override val key = "hidden"
    }
}

/** A cell with the space above and below it, so the grid itself has no vertical spacing of its own. */
internal data class PlacedListsCell(
    val cell: ListsCell,
    val top: Dp,
    val bottom: Dp,
)

/** One model per viewport. Only the single drawer scrolls Continue and may expand folded rows two abreast. */
internal fun ListsCatalog.buildListsColumns(
    shown: ListsShown,
    openFold: ListsFold?,
    columns: Int,
    deals: ListsDeals = ListsDeals(),
    rowColumns: Int = 1,
): List<List<PlacedListsCell>> = planListsColumns(shown, openFold, columns, deals, rowColumns).columns

internal fun ListsCatalog.planListsColumns(
    shown: ListsShown,
    openFold: ListsFold?,
    columns: Int,
    deals: ListsDeals,
    rowColumns: Int = 1,
): ListsColumnPlan {
    val builders = List(columns) { ListsCellBuilder(progressByItemId, if (columns == 1) rowColumns else 1) }
    val page = shown.page
    val owners = deals.previous(shown, columns).toMutableMap()
    // Opening directly on a place also fixes the positions of the headings on All for this visit.
    val sections = when {
        page == null -> drawer(columns, shown.choice.sort)
        columns > 1 && columns !in deals.sections -> drawer(columns)
        else -> emptyList()
    }
    val order: List<UserList>
    val layout = deals.propose(sections, columns, owners)
    if (page == null) {
        order = sections.flatMap { it.lists }
        if (columns == 1) {
            shown.underWay?.let { builders.first().cells += ListsCell.Card(it) }
            sections.singleOrNull()?.let { builders.first().section(it, withPlace = true) }
        } else {
            val byId = sections.associateBy { it.id }
            for (section in layout.flatten().distinct().mapNotNull { byId[it] }) {
                val indices = layout.indices.filter { section.id in layout[it] }
                builders.distribute(section, indices, owners)
            }
        }
        val hidden = listsOf(ListsFilter.All).count(::isLeftOut)
        if (hidden > 0) builders.first().cells += ListsCell.Hidden(hidden)
    } else {
        builders.first().section(ListsDrawerSection("recent", "Recent", page.recent))
        val main = ListsDrawerSection("main", page.heading, page.groups.flatMap(ListsGroup::lists))
        order = main.lists
        builders.distribute(main, builders.indices.toList(), owners)
        builders.first().folds(page, openFold)
    }
    return ListsColumnPlan(
        builders.map { withGaps(it.cells) }, layout, shown.place.key, shown.requested, owners, order.map { "folder:${it.id}" },
    )
}

/** Only new ids use their current row-by-row column. Keep the sort order within each pile. */
private fun List<ListsCellBuilder>.distribute(
    section: ListsDrawerSection,
    indices: List<Int>,
    owners: MutableMap<String, Int>,
) {
    val rows = List(indices.size) { mutableListOf<UserList>() }
    section.lists.forEachIndexed { index, list ->
        val side = if (indices.size == 1) 0 else owners.getOrPut(list.id) { index % indices.size }
        rows[side].add(list)
    }
    indices.forEachIndexed { side, column -> this[column].section(section, side, rows[side]) }
}

private class ListsCellBuilder(
    private val progress: Map<String, ItemProgressSummary>,
    private val rowColumns: Int,
) {
    val cells = mutableListOf<ListsCell>()

    fun section(section: ListsDrawerSection, index: Int = 0, lists: List<UserList> = section.lists, withPlace: Boolean = false) {
        if (lists.isEmpty()) return
        if (!withPlace) cells += ListsCell.Heading("${section.id}:$index", section.title, section.lists.size)
        val run = ListsPileRun(cells.size, lists.size)
        lists.forEachIndexed { row, list ->
            cells += ListsCell.Folder(section.id, list, lazy { list.folderLine(progress, withPlace) }, ListsPileSlot(run, row))
        }
    }

    fun folds(page: ListsPlacePage, openFold: ListsFold?) {
        if (page.finished.isEmpty() && page.hidden.isEmpty()) return
        cells += ListsCell.Folds(page.finished, page.hidden)
        val withKind = page.choice.kind == ListsKind.All
        when (openFold) {
            ListsFold.Finished -> rows("finished", page.finished, withKind)
            ListsFold.Hidden -> rows("hidden", page.hidden, withKind)
            null -> Unit
        }
    }

    private fun rows(
        section: String,
        lists: List<UserList>,
        withKind: Boolean = true,
    ) {
        val lines = lists.chunked(rowColumns)
        lines.forEachIndexed { index, line ->
            val nextCount = lines.getOrNull(index + 1)?.size ?: 0
            cells += ListsCell.Rows(
                section, line, top = index == 0, bottom = index == lines.lastIndex, nextCount, withKind,
            )
        }
    }
}

private fun withGaps(cells: List<ListsCell>): List<PlacedListsCell> =
    cells.mapIndexed { index, cell -> PlacedListsCell(cell, gapBefore(cells.getOrNull(index - 1), cell), gapAfter(cell)) }

/**
 * The space above [cell]: none at the top, inside a panel or a pile of folders, or under a heading (it keeps
 * its own gap below); a section gap above a heading; a grid gap after the reading order.
 */
private fun gapBefore(previous: ListsCell?, cell: ListsCell): Dp = when {
    previous == null || previous is ListsCell.Heading -> Dp.Hairline
    cell is ListsCell.Rows && !cell.top -> Dp.Hairline
    cell is ListsCell.Folder && previous is ListsCell.Folder -> Dp.Hairline
    cell is ListsCell.Heading -> AppLayout.sectionGap
    previous is ListsCell.Card -> AppLayout.gridGap
    previous is ListsCell.Folds || cell is ListsCell.Hidden -> AppLayout.headingGap
    else -> AppLayout.sectionGap
}

private fun gapAfter(cell: ListsCell): Dp = if (cell is ListsCell.Heading) AppLayout.headingGap else Dp.Hairline
