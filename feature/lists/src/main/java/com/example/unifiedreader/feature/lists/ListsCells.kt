package com.example.unifiedreader.feature.lists

import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.ui.components.AppLayout

/** One item of the Lists screen's grid. */
internal sealed interface ListsCell {
    val key: String

    data class Places(val places: List<Pair<ListsFilter, Int?>>) : ListsCell {
        override val key = "places"
    }

    data class Tools(val page: ListsPlacePage) : ListsCell {
        override val key = "tools"
    }

    data class Card(val underWay: UserListUnderWay) : ListsCell {
        override val key = "card"
    }

    /** A section's name; beside others it takes only its own [columns]. */
    data class Heading(
        val id: String,
        val title: String,
        val count: Int?,
        val columns: Int? = null,
        val startsLine: Boolean = true,
    ) : ListsCell {
        override val key = "heading:$id"
    }

    /** One list of a [section], the [index]th of [count]; [last] on the drawer's lowest line. */
    data class Folder(
        val section: String,
        val list: UserList,
        private val subtitle: Lazy<String>,
        val index: Int,
        val count: Int,
        val last: Boolean,
        val slot: ListsPileSlot,
        val startsLine: Boolean = true,
    ) : ListsCell {
        override val key = "folder:$section:${list.id}"
        // Only the lazy grid reads this, and scrolling back to the same folder can reuse it.
        val line by subtitle
    }

    /** The place beside a section's last folders that the ones next to it need. */
    data class Blank(override val key: String, val startsLine: Boolean) : ListsCell

    /**
     * One line of a panel of rows (one list, or two side by side on Expanded, each column its own
     * panel): [top] and [bottom] say whether it starts or ends its panels, and [nextCount] how many
     * rows the next line holds, so a column the last line leaves empty ends its panel here. A row's
     * line leaves out the kind under a kind's tab ([withKind]) and names the place on All's search
     * ([withPlace]).
     */
    data class Rows(
        val section: String,
        val lists: List<UserList>,
        val top: Boolean,
        val bottom: Boolean,
        val nextCount: Int,
        val withKind: Boolean = true,
        val withPlace: Boolean = false,
        val highlight: String? = null,
    ) : ListsCell {
        override val key = "rows:$section:${lists.first().id}"

        fun lineOf(list: UserList, progressByItemId: Map<String, ItemProgressSummary>): String {
            val line = list.rowLine(progressByItemId, withKind)
            if (!withPlace) return line
            val place = list.server?.sourceType?.displayName() ?: "This device"
            return "$place · ${line.replaceFirstChar(Char::lowercaseChar)}"
        }
    }

    data class Books(val books: List<ListsFoundBook>, val top: Boolean, val bottom: Boolean, val nextCount: Int) : ListsCell {
        override val key = "books:${books.first().entry.itemId}"
    }

    data class Folds(val finished: List<UserList>, val hidden: List<UserList>) : ListsCell {
        override val key = "folds"
    }

    data class Hidden(val count: Int) : ListsCell {
        override val key = "hidden"
    }

    data class NoMatch(val query: String) : ListsCell {
        override val key = "no-match"
    }
}

/** A cell with the space above and below it, so the grid itself has no vertical spacing of its own. */
internal data class PlacedListsCell(
    val cell: ListsCell,
    val top: Dp,
    val bottom: Dp,
)

/**
 * The screen's cells: the place row, then the search's results while there is a [query]; else
 * All's drawer, or [page] for a place. [columns] is how many folders lie side by side,
 * [rowColumns] how many list rows do.
 */
internal fun buildListsCells(
    catalog: ListsCatalog,
    filter: ListsFilter,
    page: ListsPlacePage?,
    underWay: UserListUnderWay?,
    query: String,
    openFold: ListsFold?,
    columns: Int,
    rowColumns: Int,
): List<PlacedListsCell> = withGaps(
    ListsCellBuilder(catalog.progressByItemId, columns, rowColumns).apply {
        cells += ListsCell.Places(catalog.places)
        when {
            query.isNotEmpty() -> found(catalog.search(query, filter), query, filter)
            page == null -> all(catalog, underWay)
            else -> place(page, openFold)
        }
    }.cells,
)

private class ListsCellBuilder(
    private val progress: Map<String, ItemProgressSummary>,
    private val columns: Int,
    private val rowColumns: Int,
) {
    val cells = mutableListOf<ListsCell>()

    fun found(found: ListsSearchResult, query: String, filter: ListsFilter) {
        if (found.lists.isEmpty() && found.books.isEmpty()) cells += ListsCell.NoMatch(query)
        if (found.lists.isNotEmpty()) {
            cells += ListsCell.Heading("found-lists", "Lists", found.lists.size)
            rows("found", found.lists, withPlace = filter == ListsFilter.All, highlight = query)
        }
        if (found.books.isNotEmpty()) {
            cells += ListsCell.Heading("found-books", "Books in your lists", found.books.size)
            val lines = found.books.chunked(rowColumns)
            lines.forEachIndexed { index, line ->
                val nextCount = lines.getOrNull(index + 1)?.size ?: 0
                cells += ListsCell.Books(line, top = index == 0, bottom = index == lines.lastIndex, nextCount)
            }
        }
    }

    fun all(catalog: ListsCatalog, underWay: UserListUnderWay?) {
        underWay?.let { cells += ListsCell.Card(it) }
        drawerBands(catalog.drawer(columns), columns).forEach { band ->
            if (columns > 1) {
                band.forEachIndexed { index, (section, width) ->
                    cells += ListsCell.Heading(section.id, section.title, section.lists.size, columns = width, startsLine = index == 0)
                }
            }
            folders(band, withPlace = columns == 1)
        }
        val hidden = catalog.listsOf(ListsFilter.All).count(catalog::isLeftOut)
        if (hidden > 0) cells += ListsCell.Hidden(hidden)
    }

    fun place(page: ListsPlacePage, openFold: ListsFold?) {
        cells += ListsCell.Tools(page)
        section("recent", "Recent", page.recent)
        section("main", page.heading, page.groups.flatMap(ListsGroup::lists))
        if (page.finished.isEmpty() && page.hidden.isEmpty()) return
        cells += ListsCell.Folds(page.finished, page.hidden)
        val withKind = page.choice.kind == ListsKind.All
        when (openFold) {
            ListsFold.Finished -> rows("finished", page.finished, withKind)
            ListsFold.Hidden -> rows("hidden", page.hidden, withKind)
            null -> Unit
        }
    }

    private fun section(id: String, title: String, lists: List<UserList>) {
        if (lists.isEmpty()) return
        cells += ListsCell.Heading(id, title, lists.size)
        folders(listOf(ListsDrawerSection(id, title, lists) to columns), withPlace = false)
    }

    /** The sections of one band, line by line: a section's own columns, then the next one's. */
    private fun folders(band: List<Pair<ListsDrawerSection, Int>>, withPlace: Boolean) {
        val lines = band.maxOf { (section, width) -> rowsIn(section.lists.size, width) }
        val pileBand = ListsBand(cells.size, columns, lines)
        repeat(lines) { line ->
            var column = 0
            band.forEach { (section, width) ->
                repeat(width) { across ->
                    val index = line * width + across
                    val list = section.lists.getOrNull(index)
                    cells += if (list == null) {
                        ListsCell.Blank("blank:${section.id}:$index", startsLine = column == 0)
                    } else {
                        ListsCell.Folder(
                            section.id, list, lazy { list.folderLine(progress, withPlace) }, index, section.lists.size,
                            last = line == lines - 1,
                            slot = ListsPileSlot(pileBand, column, line, rowsIn(section.lists.size - across, width)),
                            startsLine = column == 0,
                        )
                    }
                    column++
                }
            }
        }
    }

    private fun rows(
        section: String,
        lists: List<UserList>,
        withKind: Boolean = true,
        withPlace: Boolean = false,
        highlight: String? = null,
    ) {
        val lines = lists.chunked(rowColumns)
        lines.forEachIndexed { index, line ->
            val nextCount = lines.getOrNull(index + 1)?.size ?: 0
            cells += ListsCell.Rows(
                section, line, top = index == 0, bottom = index == lines.lastIndex, nextCount, withKind, withPlace, highlight,
            )
        }
    }
}

/** Cells of one line get the same space above them. */
private fun withGaps(cells: List<ListsCell>): List<PlacedListsCell> {
    var previous: ListsCell? = null
    var above = Dp.Hairline
    return cells.map { cell ->
        if (cell.startsLine()) above = gapBefore(previous, cell)
        previous = cell
        PlacedListsCell(cell, top = above, bottom = gapAfter(cell))
    }
}

private fun ListsCell.startsLine(): Boolean = when (this) {
    is ListsCell.Heading -> startsLine
    is ListsCell.Folder -> startsLine
    is ListsCell.Blank -> startsLine
    else -> true
}

/**
 * The space above [cell]: none at the top, inside a panel or a pile of folders, or under a heading (it keeps
 * its own gap below); a section gap above a heading; a grid gap after the place row.
 */
private fun gapBefore(previous: ListsCell?, cell: ListsCell): Dp = when {
    previous == null || previous is ListsCell.Heading -> Dp.Hairline
    cell is ListsCell.Rows && !cell.top -> Dp.Hairline
    cell is ListsCell.Books && !cell.top -> Dp.Hairline
    cell.isInDrawer() && previous.isInDrawer() -> Dp.Hairline
    cell is ListsCell.Heading -> AppLayout.sectionGap
    previous is ListsCell.Places || previous is ListsCell.Card -> AppLayout.gridGap
    previous is ListsCell.Folds || cell is ListsCell.Hidden -> AppLayout.headingGap
    else -> AppLayout.sectionGap
}

private fun ListsCell.isInDrawer() = this is ListsCell.Folder || this is ListsCell.Blank

private fun gapAfter(cell: ListsCell): Dp = if (cell is ListsCell.Heading) AppLayout.headingGap else Dp.Hairline
