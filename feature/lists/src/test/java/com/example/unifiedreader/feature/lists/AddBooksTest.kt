package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.LibraryDerivedStateComputer
import com.example.unifiedreader.feature.library.LibraryDerivedStateInput
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AddBooksTest {
    private fun issue(id: String, number: String, series: String = "series-7") = ReadableItem(
        id = id,
        sourceType = SourceType.KAVITA,
        libraryId = "kavita:library:1",
        remoteId = id,
        remoteFileType = series,
        title = "Akira $number",
        format = FormatType.CBZ,
        comicMetadata = ComicMetadata(series = "Akira", issueNumber = number),
    )

    @Test
    fun `a picked series goes into a list as its issues, in issue order, each once`() {
        val second = issue("issue-2", "2")
        val first = issue("issue-1", "1")
        val other = issue("other-1", "1", series = "series-9")
        val series = ReadableItem(
            id = seriesContainerId(SourceType.KAVITA, requireNotNull(first.seriesGroupKey())),
            sourceType = SourceType.KAVITA,
            libraryId = first.libraryId,
            title = "Akira",
            format = FormatType.CBZ,
        )
        val book = ReadableItem(
            id = "grimmory:item:3",
            sourceType = SourceType.GRIMMORY,
            libraryId = "g",
            title = "Book",
            format = FormatType.EPUB,
        )

        val books = listOf(book, series, first).withSeriesIssues(catalog = listOf(second, other, first, series))

        assertEquals(listOf("grimmory:item:3", "issue-1", "issue-2"), books.map(ReadableItem::id))

        val mode = ListLibraryMode.AddBooks("list", "Books", SourceType.KAVITA, setOf(first.id))
        mode.selection.toggle(series)
        mode.selection.toggle(second)
        assertEquals(listOf(true to listOf(second.id)), mode.writes(listOf(second, other, first, series)))
    }

    @Test
    fun `picks without a series stay as they are`() {
        val first = issue("issue-1", "1")
        assertEquals(listOf(first), listOf(first).withSeriesIssues(catalog = emptyList()))
    }

    private fun ListLibraryMode.AddBooks.writes(catalog: List<ReadableItem>, saveChanges: Boolean = true) =
        buildList<Pair<Boolean, List<String>>> {
            finishSelection(saveChanges, catalog) { books, inList -> add(inList to books.map(ReadableItem::id)) }
        }

    @Test
    fun `Done after Last read Title Last read without taps never changes membership`() {
        val member = ReadableItem(id = "book", sourceType = SourceType.GRIMMORY, libraryId = "g", title = "Book", format = FormatType.EPUB)
        val input = LibraryDerivedStateInput(SourceType.GRIMMORY, emptyList(), listOf(member))
        val computer = LibraryDerivedStateComputer()
        val mode = ListLibraryMode.AddBooks("list", "Books", SourceType.GRIMMORY, setOf(member.id))
        val keys = listOf(LibrarySortMode.LAST_READ, LibrarySortMode.TITLE, LibrarySortMode.LAST_READ).map { sort ->
            val view = computer.compute(input.copy(selectedLibrarySortMode = sort))
            assertEquals(listOf(member.id), view.visibleItems.filter { mode.selection.isSelected(it.id) }.map(ReadableItem::id))
            view.libraryBrowseContextKey
        }
        assertNotEquals(keys.first(), keys[1])
        assertEquals(keys.first(), keys.last())
        assertTrue(mode.writes(input.items).isEmpty())
    }

    @Test
    fun `Done keeps issue edits after filtering sorting and returning from a series`() {
        val dropped = issue("issue-1", "1")
        val added = issue("issue-2", "2")
        val input = LibraryDerivedStateInput(SourceType.KAVITA, emptyList(), listOf(dropped, added))
        val series = input.copy(selectedSeriesKeys = mapOf(SourceType.KAVITA to requireNotNull(dropped.seriesGroupKey())))
        val computer = LibraryDerivedStateComputer()
        val mode = ListLibraryMode.AddBooks("list", "Books", SourceType.KAVITA, setOf(dropped.id, "unseen"))
        val root = computer.compute(input)
        val issues = computer.compute(series).visibleItems
        assertEquals(setOf(dropped.id, added.id), issues.map(ReadableItem::id).toSet())
        issues.forEach(mode.selection::toggle)
        val empty = computer.compute(series.copy(selectedLibraryFilters = LibraryFilterState(formats = setOf(FormatType.EPUB))))
        assertEquals(emptyList<ReadableItem>(), empty.visibleItems)
        val sorted = computer.compute(series.copy(selectedLibrarySortMode = LibrarySortMode.TITLE))
        assertEquals(listOf(added), sorted.visibleItems.filter { mode.selection.isSelected(it.id) })
        assertEquals(root.libraryBrowseContextKey, computer.compute(input).libraryBrowseContextKey)
        assertEquals(listOf(true to listOf(added.id), false to listOf(dropped.id)), mode.writes(input.items))
    }

    private fun book(id: String, source: SourceType) =
        ReadableItem(id = id, sourceType = source, libraryId = "l", title = id, format = FormatType.EPUB)

    @Test
    fun `a list on this device keeps its picks from library to library`() {
        val mode = ListLibraryMode.AddBooks("list", "Books", SourceType.GRIMMORY, setOf("member"), everySource = true)
        val remote = book("remote", SourceType.GRIMMORY)
        val local = book("local", SourceType.LOCAL)

        assertTrue(SourceType.entries.all(mode::covers))
        mode.selection.toggle(remote)
        mode.selection.toggle(local)

        assertEquals(3, mode.selection.selectedCount)
        assertEquals(listOf(true to listOf("remote", "local")), mode.writes(listOf(local, remote)))
    }

    @Test
    fun `a server's list takes only its own server's books`() {
        val mode = ListLibraryMode.AddBooks("list", "Books", SourceType.KAVITA)
        assertEquals(listOf(SourceType.KAVITA), SourceType.entries.filter(mode::covers))
    }

    @Test
    fun `picks left behind are counted for the question`() {
        val member = book("member", SourceType.LOCAL)
        fun left(vararg toggled: ReadableItem) = ListLibraryMode.AddBooks("list", "Books", SourceType.LOCAL, setOf(member.id))
            .also { mode -> toggled.forEach(mode.selection::toggle) }
        val emptyList = UserList(
            id = "list",
            name = "Books",
            description = null,
            kind = UserListKind.User,
            order = UserListOrder.Custom,
            hideFinished = false,
            createdAtEpochMillis = 1,
            updatedAtEpochMillis = 1,
            lastOpenedAtEpochMillis = 0,
            entries = emptyList(),
        )
        fun summary(mode: ListLibraryMode.AddBooks) = UnsavedListPicks(emptyList, mode).summary

        assertEquals(false, left().selection.hasChanges)
        assertEquals(false, left(member, member).selection.hasChanges)
        assertEquals("1 book removed", summary(left(member)))
        assertEquals("2 books added", summary(left(book("a", SourceType.LOCAL), book("b", SourceType.LOCAL))))
        assertEquals("1 book added, 1 removed", summary(left(book("a", SourceType.LOCAL), member)))
    }

    @Test
    fun `Cancel discards both directions and reopening starts with the original list`() {
        val member = issue("member", "1")
        val other = issue("other", "2")
        fun open() = ListLibraryMode.AddBooks("list", "Books", SourceType.KAVITA, setOf(member.id))
        val mode = open()
        val items = listOf(member, other)
        items.forEach(mode.selection::toggle)
        assertTrue(mode.writes(items, saveChanges = false).isEmpty())
        val reopened = open()
        assertEquals(listOf(member), items.filter { reopened.selection.isSelected(it.id) })
        assertTrue(reopened.writes(items).isEmpty())
    }
}
