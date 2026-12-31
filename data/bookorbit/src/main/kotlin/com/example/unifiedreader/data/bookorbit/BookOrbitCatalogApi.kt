package com.example.unifiedreader.data.bookorbit

import io.ktor.client.request.parameter
import io.ktor.http.HttpMethod
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import kotlinx.serialization.json.putJsonObject

internal const val BOOK_PAGE_SIZE = 200

/** The server answers 400 above 100 for series, a series' books and a collection's books (tried on 3.14.0). */
internal const val LIST_PAGE_SIZE = 100

enum class BookOrbitSort(val field: String) {
    ADDED_AT("addedAt"),
    UPDATED_AT("updatedAt"),
    LAST_READ_AT("lastReadAt"),
    TITLE("title"),
}

data class BookOrbitFilterRule(
    val field: String,
    val operator: String,
    val value: List<String>,
)

data class BookOrbitQuery(
    val libraryId: Long? = null,
    val sort: BookOrbitSort = BookOrbitSort.ADDED_AT,
    val descending: Boolean = false,
    val rules: List<BookOrbitFilterRule> = emptyList(),
)

interface BookOrbitCatalogApi {
    suspend fun getServerInfo(): BookOrbitServerInfo
    suspend fun getMe(): BookOrbitUser
    suspend fun getLibraries(): List<BookOrbitLibrary>
    suspend fun getBook(bookId: Long): BookOrbitBook
    suspend fun getBooksPage(
        query: BookOrbitQuery = BookOrbitQuery(),
        page: Int = 0,
        size: Int = BOOK_PAGE_SIZE,
    ): BookOrbitPage<BookOrbitBook>

    suspend fun getAllBooks(query: BookOrbitQuery = BookOrbitQuery()): List<BookOrbitBook>
    suspend fun getSeries(page: Int = 0, size: Int = LIST_PAGE_SIZE): BookOrbitPage<BookOrbitSeries>
    suspend fun getSeriesBooks(seriesId: Long, page: Int = 0, size: Int = LIST_PAGE_SIZE): BookOrbitPage<BookOrbitBook>
    suspend fun getNextBook(seriesId: Long, bookId: Long): BookOrbitNextBook?
}

internal class CatalogApi(private val http: BookOrbitHttp) : BookOrbitCatalogApi {
    override suspend fun getServerInfo() = http.read<ServerInfoDto>("app-info").toDomain()

    override suspend fun getMe() = http.read<UserDto>("auth/me").toDomain()

    override suspend fun getLibraries() = http.read<List<LibraryDto>>("libraries").map { it.toDomain() }

    override suspend fun getBook(bookId: Long): BookOrbitBook {
        val fields = http.read<kotlinx.serialization.json.JsonObject>("books/$bookId")
        return http.bookDetail(fields)
    }

    override suspend fun getBooksPage(query: BookOrbitQuery, page: Int, size: Int): BookOrbitPage<BookOrbitBook> {
        require(page >= 0 && size > 0)
        val route = query.libraryId?.let { "libraries/$it/books" } ?: "books/query"
        // BookOrbit allows this query even with a read-only key.
        return http.read<PageDto<BookDto>>(route, HttpMethod.Post, query.body(page, size))
            .toDomain(page, size) { it.toDomain() }
    }

    override suspend fun getAllBooks(query: BookOrbitQuery): List<BookOrbitBook> {
        val books = mutableListOf<BookOrbitBook>()
        var expectedTotal: Int? = null
        var page = 0
        do {
            val result = getBooksPage(query, page, BOOK_PAGE_SIZE)
            if (expectedTotal == null) expectedTotal = result.total
            when (BookOrbitPageValidation.check(result, page, expectedTotal, books.size)) {
                BookOrbitPageValidation.INCONSISTENT -> throw SerializationException("Inconsistent BookOrbit catalog page.")
                BookOrbitPageValidation.INCOMPLETE -> throw SerializationException("Incomplete BookOrbit catalog.")
                BookOrbitPageValidation.VALID -> books.addAll(result.items)
            }
            page++
        } while (books.size < result.total)
        return books
    }

    override suspend fun getSeries(page: Int, size: Int) = http.read<PageDto<SeriesDto>>("series") {
        parameter("page", page)
        parameter("size", size)
    }.toDomain(page, size) { it.toDomain() }

    override suspend fun getSeriesBooks(seriesId: Long, page: Int, size: Int) =
        http.bookPage("series/$seriesId/books", page, size)

    override suspend fun getNextBook(seriesId: Long, bookId: Long) =
        http.read<NextDto>("series/$seriesId/books/$bookId/next").next?.toDomain()
}

internal suspend fun BookOrbitHttp.bookPage(path: String, page: Int, size: Int) = read<PageDto<BookDto>>(path) {
    parameter("page", page)
    parameter("size", size)
}.toDomain(page, size) { it.toDomain() }

private fun BookOrbitQuery.body(page: Int, size: Int) = buildJsonObject {
    putJsonArray("sort") {
        add(buildJsonObject {
            put("field", sort.field)
            put("dir", if (descending) "desc" else "asc")
        })
    }
    putJsonObject("pagination") {
        put("page", page)
        put("size", size)
    }
    if (rules.isNotEmpty()) {
        putJsonObject("filter") {
            put("type", "group")
            put("join", "AND")
            put("rules", JsonArray(rules.map { it.body() }))
        }
    }
}

private fun BookOrbitFilterRule.body() = buildJsonObject {
    put("type", "rule")
    put("field", field)
    put("operator", operator)
    put("value", JsonArray(value.map { JsonPrimitive(it) }))
}
