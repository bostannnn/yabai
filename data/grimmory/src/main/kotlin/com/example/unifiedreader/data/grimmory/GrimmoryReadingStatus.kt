package com.example.unifiedreader.data.grimmory

import com.example.unifiedreader.core.model.LibraryReadingStatus
import io.ktor.client.HttpClient
import io.ktor.client.request.bearerAuth
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.http.ContentType
import io.ktor.http.contentType
import kotlinx.serialization.Serializable

fun String?.grimmorySetAside(): LibraryReadingStatus? = when (this?.trim()?.uppercase()) {
    "PAUSED" -> LibraryReadingStatus.ON_HOLD
    "ABANDONED" -> LibraryReadingStatus.DROPPED
    else -> null
}

@Serializable
internal data class GrimmoryReadingStatus(val bookIds: List<Long>, val status: String)

internal suspend fun HttpClient.postBookStatus(baseUrl: String, token: String, request: GrimmoryReadingStatus) =
    authenticatedRequest {
        post("$baseUrl/api/v1/books/status") {
            bearerAuth(token)
            contentType(ContentType.Application.Json)
            setBody(request)
        }.throwIfGrimmoryError()
    }
