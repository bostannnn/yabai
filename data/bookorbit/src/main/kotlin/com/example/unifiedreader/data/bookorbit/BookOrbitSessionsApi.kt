package com.example.unifiedreader.data.bookorbit

import io.ktor.http.HttpStatusCode
import io.ktor.client.request.parameter
import io.ktor.http.HttpMethod
import java.time.LocalDate
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

private const val MAX_SESSION_ID = 64
private const val SESSION_PAGE_SIZE = 25
private const val DEFAULT_ATTEMPT_PAGE_SIZE = 20

/** Creation uses the client's idempotency key. Listing and deletion use the numeric server id. */
data class BookOrbitSessionWrite(
    val sessionId: String,
    val startedAt: String,
    val endedAt: String,
    val durationSeconds: Int,
    val progressDelta: Double? = null,
    val endProgress: Double? = null,
) {
    init {
        require(sessionId.isNotBlank() && sessionId.length <= MAX_SESSION_ID)
    }
}

interface BookOrbitSessionsApi {
    suspend fun createSession(fileId: Long, session: BookOrbitSessionWrite): Boolean
    suspend fun getSessions(bookId: Long, page: Int = 1, pageSize: Int = SESSION_PAGE_SIZE): BookOrbitSessionPage
    suspend fun deleteSession(bookId: Long, sessionId: Long)
    suspend fun getAttempts(bookId: Long, page: Int = 1): BookOrbitPage<BookOrbitReadingAttempt>
    suspend fun createAttempt(bookId: Long, startedOn: LocalDate, endedOn: LocalDate, outcome: String)
    suspend fun startReread(bookId: Long, resetProgress: Boolean)
    suspend fun deleteAttempt(bookId: Long, attemptId: Long)
}

internal class SessionsApi(private val http: BookOrbitHttp) : BookOrbitSessionsApi {
    override suspend fun createSession(fileId: Long, session: BookOrbitSessionWrite): Boolean {
        val response = http.request("books/files/$fileId/sessions", HttpMethod.Post, buildJsonObject {
            put("sessionId", session.sessionId)
            put("startedAt", session.startedAt)
            put("endedAt", session.endedAt)
            put("durationSeconds", session.durationSeconds)
            session.progressDelta?.let { put("progressDelta", it) }
            session.endProgress?.let { put("endProgress", it) }
            put("source", "android")
        })
        val noContent = response.status == HttpStatusCode.NoContent
        http.accepted()
        return noContent
    }

    override suspend fun getSessions(bookId: Long, page: Int, pageSize: Int) =
        http.read<SessionPageDto>("books/$bookId/sessions") {
            parameter("page", page)
            parameter("pageSize", pageSize)
        }.toDomain(bookId, page, pageSize)

    override suspend fun deleteSession(bookId: Long, sessionId: Long) =
        http.write("books/$bookId/sessions/$sessionId", HttpMethod.Delete)

    override suspend fun getAttempts(bookId: Long, page: Int) = http.read<AttemptsDto>("books/$bookId/reading-attempts") {
        require(page > 0)
        if (page > 1) parameter("page", page)
    }.toDomain()

    override suspend fun createAttempt(bookId: Long, startedOn: LocalDate, endedOn: LocalDate, outcome: String) {
        http.write("books/$bookId/reading-attempts", HttpMethod.Post, buildJsonObject {
            put("startedOn", startedOn.toString())
            put("endedOn", endedOn.toString())
            put("outcome", outcome)
        })
    }

    override suspend fun startReread(bookId: Long, resetProgress: Boolean) =
        http.write("books/$bookId/reading-attempts/start-reread", HttpMethod.Post, buildJsonObject {
            put("resetProgress", resetProgress)
        })

    override suspend fun deleteAttempt(bookId: Long, attemptId: Long) =
        http.write("books/$bookId/reading-attempts/$attemptId", HttpMethod.Delete)
}

data class BookOrbitReadingAttempt(
    val id: Long? = null,
    val startedOn: String? = null,
    val endedOn: String? = null,
    val outcome: String? = null,
    val bookId: Long? = null,
    val origin: String? = null,
    val rating: Double? = null,
    val ratingExact: Double? = null,
    val totalSessions: Int? = null,
    val totalSeconds: Long? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
) {
    val personalRating: Double? get() = ratingExact ?: rating
}

@Serializable
internal data class ReadingAttemptDto(
    val id: Long? = null,
    val startedOn: String? = null,
    val endedOn: String? = null,
    val outcome: String? = null,
    val bookId: Long? = null,
    val origin: String? = null,
    val rating: Double? = null,
    val ratingExact: Double? = null,
    val totalSessions: Int? = null,
    val totalSeconds: Long? = null,
    val createdAt: String? = null,
    val updatedAt: String? = null,
)

internal fun ReadingAttemptDto.toDomain() = BookOrbitReadingAttempt(
    id = id,
    startedOn = startedOn,
    endedOn = endedOn,
    outcome = outcome,
    bookId = bookId,
    origin = origin,
    rating = rating,
    ratingExact = ratingExact,
    totalSessions = totalSessions,
    totalSeconds = totalSeconds,
    createdAt = createdAt,
    updatedAt = updatedAt,
)

@Serializable
private data class AttemptsDto(
    val items: List<ReadingAttemptDto>,
    val total: Int? = null,
    val page: Int? = null,
    val pageSize: Int? = null,
)

// Older recorded responses omit the first page number.
private fun AttemptsDto.toDomain() =
    BookOrbitPage(items.map { it.toDomain() }, total ?: -1, page ?: 1, pageSize ?: DEFAULT_ATTEMPT_PAGE_SIZE)
