package com.example.unifiedreader.data.bookorbit

import io.ktor.client.request.parameter
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException

private const val PAGE_SIZE = 100

@Serializable
private data class HubPage(val items: List<AnnotationDto>, val total: Int, val page: Int, val pageSize: Int)

// Check the unfiltered stream, including rows the EPUB reader won't import.
internal suspend fun BookOrbitHttp.annotationHub(trashed: Boolean): List<BookOrbitAnnotation> {
    val result = mutableListOf<BookOrbitAnnotation>()
    val ids = hashSetOf<Long>()
    var total: Int? = null
    var number = 1
    do {
        val page = read<HubPage>("annotations") {
            parameter("status", if (trashed) "trashed" else "active")
            parameter("page", number)
            parameter("pageSize", PAGE_SIZE)
        }
        checkHub(page.page == number && page.pageSize == PAGE_SIZE && page.total >= 0)
        checkHub(total == null || page.total == total)
        total = page.total
        checkHub(page.items.size == minOf(PAGE_SIZE, page.total - result.size))
        for (row in page.items) {
            checkHub(row.id != null && row.id > 0 && ids.add(row.id))
            checkHub(row.bookId != null && row.bookId > 0 && (row.deletedAt != null) == trashed)
            result += row.toDomain()
        }
        number++
    } while (result.size < page.total)
    return result
}

private fun checkHub(valid: Boolean) {
    if (!valid) throw SerializationException("Incomplete BookOrbit highlights.")
}
