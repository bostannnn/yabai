package com.example.unifiedreader.data.bookorbit

import io.ktor.client.request.parameter
import io.ktor.http.HttpMethod
import java.time.LocalDate
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

private const val MAX_WRITES = 25
private const val HALF_STAR = 0.5
private const val MAX_RATING = 5.0

enum class BookOrbitStatus(val value: String) {
    UNREAD("unread"),
    WANT_TO_READ("want_to_read"),
    READING("reading"),
    ON_HOLD("on_hold"),
    REREADING("rereading"),
    READ("read"),
    SKIMMED("skimmed"),
    ABANDONED("abandoned"),
}

data class BookOrbitProgressWrite(
    val fileId: Long,
    val percentage: Double,
    val editedAt: String,
    val cfi: String? = null,
    val page: Int? = null,
) {
    init {
        require(cfi == null || page == null)
    }
}

interface BookOrbitReadingApi {
    suspend fun getBookProgress(bookId: Long): List<BookOrbitReadingProgress>
    suspend fun getFileProgress(fileId: Long): List<BookOrbitReadingProgress>
    suspend fun writeProgress(writes: List<BookOrbitProgressWrite>): List<BookOrbitProgressResult>
    suspend fun deleteProgress(fileId: Long)
    suspend fun updateStatus(
        bookId: Long,
        status: BookOrbitStatus,
        startedAt: LocalDate? = null,
        finishedAt: LocalDate? = null,
    ): BookOrbitReadStatus?
    suspend fun updateRating(bookId: Long, rating: Double?)
    suspend fun updateNote(bookId: Long, note: String?)
}

internal class ReadingApi(private val http: BookOrbitHttp) : BookOrbitReadingApi {
    override suspend fun getBookProgress(bookId: Long) = progress("bookId", bookId)

    override suspend fun getFileProgress(fileId: Long) = progress("fileId", fileId)

    private suspend fun progress(field: String, id: Long) = http.read<ProgressListDto>("reading-progress") {
        parameter(field, id)
    }.items.map { it.toDomain() }

    override suspend fun writeProgress(writes: List<BookOrbitProgressWrite>): List<BookOrbitProgressResult> =
        writes.chunked(MAX_WRITES).flatMap { batch ->
            val body = buildJsonObject { put("writes", JsonArray(batch.map { it.body() })) }
            http.read<ProgressResponseDto>("reading-progress", HttpMethod.Put, body).results.map { it.toDomain() }
        }

    override suspend fun deleteProgress(fileId: Long) = http.write("reading-progress/$fileId", HttpMethod.Delete)

    override suspend fun updateStatus(
        bookId: Long,
        status: BookOrbitStatus,
        startedAt: LocalDate?,
        finishedAt: LocalDate?,
    ): BookOrbitReadStatus? {
        val body = buildJsonObject {
            put("status", status.value)
            startedAt?.let { put("startedAt", it.toString()) }
            finishedAt?.let { put("finishedAt", it.toString()) }
        }
        return http.writeAndRead<ReadStatusDto>("books/$bookId/status", HttpMethod.Patch, body)?.toDomain()
    }

    override suspend fun updateRating(bookId: Long, rating: Double?) {
        require(rating == null || (rating in HALF_STAR..MAX_RATING && rating % HALF_STAR == 0.0))
        http.write("books/$bookId/personal-rating", HttpMethod.Patch, buildJsonObject { put("rating", JsonPrimitive(rating)) })
    }

    override suspend fun updateNote(bookId: Long, note: String?) {
        http.write("books/$bookId/personal-note", HttpMethod.Patch, buildJsonObject { put("note", JsonPrimitive(note)) })
    }
}

private fun BookOrbitProgressWrite.body() = buildJsonObject {
    put("fileId", fileId)
    put("percentage", percentage)
    put("editedAt", editedAt)
    if (cfi != null || page != null) {
        putJsonObject("text") {
            cfi?.let { put("cfi", it) }
            page?.let { put("page", it) }
        }
    }
}

data class BookOrbitReadingProgress(
    val fileId: Long? = null,
    val percentage: Double? = null,
    val updatedAt: String? = null,
    val cfi: String? = null,
    val page: Int? = null,
    val textUpdatedAt: String? = null,
)

data class BookOrbitProgressResult(
    val fileId: Long? = null,
    val status: String? = null,
    val progress: BookOrbitReadingProgress? = null,
)

@Serializable
private data class ProgressListDto(val items: List<ProgressDto>)

@Serializable
private data class ProgressResponseDto(val results: List<ProgressResultDto>)

@Serializable
private data class ProgressResultDto(
    val fileId: Long? = null,
    val status: String? = null,
    val progress: ProgressDto? = null,
)

@Serializable
private data class ProgressDto(
    val fileId: Long? = null,
    val percentage: Double? = null,
    val updatedAt: String? = null,
    val text: ProgressTextDto? = null,
)

@Serializable
private data class ProgressTextDto(
    val cfi: String? = null,
    val page: Int? = null,
    val updatedAt: String? = null,
)

private fun ProgressDto.toDomain() = BookOrbitReadingProgress(fileId, percentage, updatedAt, text?.cfi, text?.page, text?.updatedAt)

private fun ProgressResultDto.toDomain() = BookOrbitProgressResult(fileId, status, progress?.toDomain())
