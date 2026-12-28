package com.example.unifiedreader.data.kavita

import com.example.unifiedreader.core.network.LenientJson
import io.ktor.client.call.body
import io.ktor.client.request.HttpRequestBuilder
import io.ktor.client.statement.HttpResponse
import kotlinx.serialization.Serializable

private const val KAVITA_PAGE_SIZE = 10_000
private const val INCOMPLETE_PAGE_MESSAGE = "Kavita returned an incomplete list. Try syncing again."

@Serializable
internal data class KavitaPagination(
    val currentPage: Int,
    val totalPages: Int,
    val totalItems: Int,
)

internal fun HttpRequestBuilder.kavitaPage(number: Int) {
    url {
        parameters.append("PageNumber", number.toString())
        parameters.append("PageSize", KAVITA_PAGE_SIZE.toString())
    }
}

internal fun HttpResponse.kavitaPagination(): KavitaPagination? =
    headers["Pagination"]?.let { LenientJson.decodeFromString(KavitaPagination.serializer(), it) }

// Missing rows can delete books or cached history. Count the raw rows before filtering unsupported formats.
internal suspend inline fun <reified T> readKavitaPages(
    itemId: (T) -> Int? = { null },
    request: (Int) -> HttpResponse,
): List<T> {
    val first = request(0)
    first.throwIfKavitaError()
    val rows = first.body<List<T>>().toMutableList()
    val paging = first.kavitaPagination()
    if (paging == null) {
        check(rows.size < KAVITA_PAGE_SIZE) { INCOMPLETE_PAGE_MESSAGE }
        return rows
    }

    // Keep the original page-zero request, then follow the server's numbering if it starts at one.
    check(paging.currentPage in 0..1 && paging.totalPages >= 0) { INCOMPLETE_PAGE_MESSAGE }
    check(paging.totalPages > 0 || rows.isEmpty()) { INCOMPLETE_PAGE_MESSAGE }
    val seenIds = rows.mapNotNullTo(mutableSetOf(), itemId)
    for (offset in 1 until paging.totalPages) {
        check(rows.isNotEmpty() && rows.size < paging.totalItems) { INCOMPLETE_PAGE_MESSAGE }
        val number = paging.currentPage + offset
        val next = request(number)
        next.throwIfKavitaError()
        check(next.kavitaPagination() == paging.copy(currentPage = number)) { INCOMPLETE_PAGE_MESSAGE }
        val page = next.body<List<T>>()
        check(page.isNotEmpty()) { INCOMPLETE_PAGE_MESSAGE }
        // A server can advance the header while repeating all or part of an earlier page.
        for (row in page) {
            val id = itemId(row) ?: continue
            check(seenIds.add(id)) { INCOMPLETE_PAGE_MESSAGE }
        }
        rows.addAll(page)
    }
    check(rows.size == paging.totalItems) { INCOMPLETE_PAGE_MESSAGE }
    return rows
}
