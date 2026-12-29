package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.deriveGridRootsWithMembers
import com.example.unifiedreader.core.model.deriveSeriesGrouping
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.LibrarySeriesContinuationResolver
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitSeriesTest {
    private val type = SourceType.BOOKORBIT
    private val books = type.remoteLibraryId("2")
    private val comics = type.remoteLibraryId("3")

    private fun member(id: Int, library: Int, type: String, series: Int, index: Int?): String {
        val number = index?.let { ""","seriesIndex":"$it"""" }.orEmpty()
        return card(id, library, type).dropLast(1) + ""","seriesId":$series,"seriesName":"Group"$number}"""
    }

    @Test
    fun majorityDefaultAndOverridesAreLocalAndFollowTheInstance() = orbitTest {
        connectAndChooseAll()
        val cards = listOf(
            member(1, 2, "epub", 9, 1), member(2, 2, "pdf", 9, 2),
            member(3, 3, "cbz", 8, 1), member(4, 3, "cbr", 8, 2), card(5, 3),
            card(6, 4, "cb7"), card(7, 4),
        )
        val list = page(0, cards.size, cards.joinToString())
        pages += list
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        val choice = checkNotNull(store.sessionFlow.value).librarySync
        assertTrue(choice.showsSeries(comics))
        assertFalse(choice.showsSeries(books))
        assertFalse(choice.showsSeries(type.remoteLibraryId("4")))
        assertEquals(setOf(comics, type.remoteLibraryId("4")), choice.comicLibraries)
        suspend fun groups() = deriveSeriesGrouping(type, writer.getItemsForSourceType(type)).issuesBySeriesKey
        assertEquals(setOf("8"), groups().keys)
        val calls = routes.size
        management.showSeries(comics, true)
        assertEquals(1, writer.commits)
        management.showSeries(comics, false)
        assertTrue(groups().isEmpty())
        management.showSeries(books, true)
        assertEquals(setOf("9"), groups().keys)
        assertEquals(calls, routes.size)
        assertEquals(3, writer.commits)
        connect()
        pages += list
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        assertEquals(setOf("9"), groups().keys)
        assertEquals(3, writer.commits)
        info = """{"version":"3.14.0","instanceId":"replacement"}"""
        connect()
        assertTrue(checkNotNull(store.sessionFlow.value).librarySync.seriesOverrides.isEmpty())
    }

    @Test
    fun failedPreferenceSaveRestoresThePreviousRoots() = orbitTest {
        connectAndChooseAll()
        pages += page(0, 1, member(1, 3, "cbz", 8, 1))
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        val before = writer.rows
        store.failSave = true
        assertTrue(runCatching { management.showSeries(comics, false) }.exceptionOrNull() is IllegalStateException)
        assertTrue(checkNotNull(store.sessionFlow.value).librarySync.showsSeries(comics))
        assertEquals(before, writer.rows)
    }

    @Test
    fun serverOrderBreaksTiesAndKeepsSpecialsLast() = orbitTest {
        connectAndChooseAll()
        val members = listOf(4 to null, 2 to 10, 3 to null, 1 to 2, 5 to 2)
        pages += page(0, members.size, members.joinToString { (id, index) -> member(id, 3, "cbz", 6001, index) })
        series = page(0, 1, """{"id":6001,"coverBookIds":[3090]}""")
        seriesBooks = page(0, members.size, listOf(3, 5, 4, 1, 2).joinToString { card(it, 3, "cbz") })
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        val items = writer.getItemsForSourceType(type).reversed()
        val root = deriveGridRootsWithMembers(type, items).single()
        assertEquals("bookorbit:series:6001", root.root.id)
        assertEquals(listOf(5, 1, 2, 3, 4).map { "bookorbit:item:$it" }, root.memberItemIds)
        val session = checkNotNull(store.sessionFlow.value)
        BookOrbitCoverAccess(store, server).thumbnail(address, session, root.root)
        assertEquals("books/3090/thumbnail", routes.last())
        val resolver = LibrarySeriesContinuationResolver()
        val numbered = items.single { it.remoteId == "2" }
        assertEquals("6001", numbered.seriesGroupKey())
        val next = checkNotNull(resolver.nextUnreadAfter(numbered, items, emptyMap()))
        assertEquals("3", next.remoteId)
        assertEquals("4", resolver.nextUnreadAfter(next, items, emptyMap())?.remoteId)
    }
}
