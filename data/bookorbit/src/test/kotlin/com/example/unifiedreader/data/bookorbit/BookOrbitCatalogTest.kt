package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.network.RemoteAuthorizationFailure
import io.ktor.http.HttpStatusCode
import kotlinx.serialization.SerializationException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class BookOrbitCatalogTest {
    @get:Rule val folder = TemporaryFolder()

    private fun page(number: Int, total: Int, ids: IntRange): Exchange {
        val items = ids.joinToString { """{"id":$it}""" }
        return Exchange(
            "POST books/query",
            """{"items":[$items],"page":$number,"size":200,"total":$total}""",
            HttpStatusCode.Created,
            """{"sort":[{"field":"addedAt","dir":"asc"}],"pagination":{"page":$number,"size":200}}""",
        )
    }

    @Test
    fun omittedAndExplicitlyEmptyStatusesAreDistinct() = withApi(
        page(0, 2, 1..2).copy(
            response = """{"page":0,"size":200,"total":2,"items":[{"id":1},{"id":2,"readStatus":null}]}""",
        ),
    ) {
        assertEquals(listOf(false, true), catalog.getAllBooks().map { it.hasReadStatus })
    }

    @Test
    fun sixteenThousandCardsTakeEightyRequests() {
        val pages = Array(80) { page(it, 16_000, (it * 200 + 1)..(it * 200 + 200)) }
        withApi(*pages) { assertEquals(16_000, catalog.getAllBooks().size) }
    }

    @Test
    fun fullLastPageDoesNotTriggerExtraRequest() = withApi(page(0, 400, 1..200), page(1, 400, 201..400)) {
        assertEquals((1L..400L).toList(), catalog.getAllBooks().map { it.id })
    }

    @Test
    fun partialLastPage() = withApi(page(0, 201, 1..200), page(1, 201, 201..201)) {
        assertEquals(201L, catalog.getAllBooks().last().id)
    }

    @Test
    fun prematureEmptyPageFailsBeforeReturningPartialBooks() = withApi(page(0, 400, 1..200), page(1, 400, IntRange.EMPTY)) {
        val error = checkNotNull(runSuspendCatching { catalog.getAllBooks() }.exceptionOrNull())
        assertTrue(error is SerializationException)
        assertTrue(BookOrbitContract.shouldHoldQueue(error, BookOrbitServerInfo("3.15.0")))
    }

    @Test
    fun emptyFirstPageWithOutstandingBooksFails() = withApi(page(0, 400, IntRange.EMPTY)) {
        assertTrue(runSuspendCatching { catalog.getAllBooks() }.exceptionOrNull() is SerializationException)
    }

    @Test
    fun wrongPageNumberFailsEvenForEmptyCatalog() = withApi(
        page(0, 0, IntRange.EMPTY).copy(response = """{"items":[],"page":1,"total":0}"""),
    ) {
        assertTrue(runSuspendCatching { catalog.getAllBooks() }.exceptionOrNull() is SerializationException)
    }

    @Test
    fun shrinkingTotalCannotTurnAnInterruptedCatalogIntoACompleteOne() = withApi(
        page(0, 201, 1..200), page(1, 200, IntRange.EMPTY),
    ) {
        assertTrue(runSuspendCatching { catalog.getAllBooks() }.exceptionOrNull() is SerializationException)
    }

    @Test
    fun rejectedCatalogPagesKeepTheirExactMessages() {
        val inconsistent = "Inconsistent BookOrbit catalog page."
        val incomplete = "Incomplete BookOrbit catalog."
        val first = page(0, 2, 1..1)
        val wrongNumber = page(1, 2, 2..2).copy(response = page(0, 2, 2..2).response)
        val cases = listOf(
            wrongNumber to inconsistent,
            page(1, 1, IntRange.EMPTY) to inconsistent,
            page(1, 3, 2..2) to inconsistent,
            page(1, 2, 2..3) to inconsistent,
            page(1, 3, IntRange.EMPTY) to inconsistent,
            page(1, 2, IntRange.EMPTY) to incomplete,
        )
        for ((second, message) in cases) {
            withApi(first, second) {
                val error = runSuspendCatching { catalog.getAllBooks() }.exceptionOrNull()
                assertTrue(second.response, error is SerializationException)
                assertEquals(second.response, message, error?.message)
            }
        }
    }

    @Test
    fun legitimatelyEmptyCatalogStopsAfterOneCall() = withApi(page(0, 0, IntRange.EMPTY)) {
        assertTrue(catalog.getAllBooks().isEmpty())
    }

    @Test
    fun omittedOrNullPageMetadataUsesRequestValues() = withApi(
        page(0, 1, 1..1).copy(response = """{"items":[{"id":1}],"total":1}"""),
        Exchange("GET series?page=2&size=7", """{"items":[],"total":0,"page":null,"size":null}"""),
        Exchange("GET collections/3/books?page=1&size=9", """{"items":[],"total":0}"""),
        Exchange("GET books/1/sessions?page=1&pageSize=8", """{"items":[],"total":0,"page":1}"""),
        Exchange("GET books/1/sessions?page=2&pageSize=6", """{"items":[],"total":0,"pageSize":4}"""),
        Exchange("GET books/1/reading-attempts", """{"items":[],"total":0}"""),
    ) {
        assertEquals(1L, catalog.getAllBooks().single().id)
        val series = catalog.getSeries(2, 7)
        assertEquals(2 to 7, series.page to series.size)
        val books = collections.getBooks(3, 1, 9)
        assertEquals(1 to 9, books.page to books.size)
        assertEquals(8, sessions.getSessions(1, pageSize = 8).pageSize)
        val second = sessions.getSessions(1, 2, 6)
        assertEquals(2 to 4, second.page to second.pageSize)
        val attempts = sessions.getAttempts(1)
        assertEquals(1 to 20, attempts.page to attempts.size)
    }

    @Test
    fun essentialPageFieldsStillFailClosed() = withApi(
        page(0, 0, IntRange.EMPTY).copy(response = """{"items":[]}"""),
        Exchange("GET series?page=0&size=100", """{"total":0}"""),
        Exchange("GET books/1/sessions?page=1&pageSize=25", """{"total":0}"""),
        Exchange("GET books/1/reading-attempts", """{"total":0}"""),
    ) {
        assertTrue(runSuspendCatching { catalog.getAllBooks() }.exceptionOrNull() is SerializationException)
        assertTrue(runSuspendCatching { catalog.getSeries() }.exceptionOrNull() is SerializationException)
        assertTrue(runSuspendCatching { sessions.getSessions(1) }.exceptionOrNull() is SerializationException)
        assertTrue(runSuspendCatching { sessions.getAttempts(1) }.exceptionOrNull() is SerializationException)
    }

    @Test
    fun comicPageCountMustBePresentAndIntegral() = withApi(
        Exchange("GET cbz/files/1/pages", "{}"),
        Exchange("GET cbz/files/1/pages", """{"pageCount":12.5}"""),
    ) {
        repeat(2) {
            assertTrue(runSuspendCatching { media.getPageCount(1) }.exceptionOrNull() is SerializationException)
        }
    }

    @Test
    fun toleratesNewValuesAndAbsentFields() = withApi(
        Exchange(
            "GET books/1",
            """{"id":1,"rating":4,"ratingExact":3.5,"files":[{"format":"unreleased","role":"primary","extra":{}}],
                "seriesUnit":"part","readStatus":{"status":"future"},"tags":null,"more":[1,2]}""",
        ),
    ) {
        val book = catalog.getBook(1)
        assertEquals("future", book.readStatus?.status)
        assertEquals("unreleased", book.primaryFile?.format)
        assertEquals("part", book.seriesUnit)
        assertEquals(3.5, book.personalRating)
        assertTrue(book.tags.isEmpty())
    }

    @Test
    fun downloadChecksStatusBeforeReplacingDestination() = withApi(
        Exchange("GET books/files/12/download", "file contents"),
        Exchange("GET books/files/12/download", "{}", HttpStatusCode.Unauthorized),
    ) {
        val file = folder.newFile()
        media.download(12, file)
        assertEquals("file contents", file.readText())
        val failure = runSuspendCatching { media.download(12, file) }.exceptionOrNull()
        assertTrue(failure is RemoteAuthorizationFailure)
        assertEquals("file contents", file.readText())
    }
}
