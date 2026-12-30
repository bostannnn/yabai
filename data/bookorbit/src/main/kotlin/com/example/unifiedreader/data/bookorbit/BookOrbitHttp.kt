package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.network.LenientJson
import com.example.unifiedreader.core.network.RemoteAuthorizationFailure
import com.example.unifiedreader.core.network.downloadTo
import io.ktor.client.HttpClient
import io.ktor.client.request.HttpRequestBuilder
import io.ktor.client.request.header
import io.ktor.client.request.prepareGet
import io.ktor.client.request.request
import io.ktor.client.request.setBody
import io.ktor.client.statement.HttpResponse
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.contentType
import io.ktor.http.isSuccess
import java.io.File
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

private const val REQUEST_FAILED = "BookOrbit request failed."

open class BookOrbitApiException(
    val statusCode: Int,
    message: String,
    val errorCode: String? = null,
    val targetBookId: Long? = null,
) : RuntimeException(message) {
    val missingPermission: Boolean
        get() = statusCode == HttpStatusCode.Forbidden.value && errorCode == null
}

class BookOrbitUnauthorizedException(message: String, errorCode: String?) :
    BookOrbitApiException(HttpStatusCode.Unauthorized.value, message, errorCode), RemoteAuthorizationFailure

@Serializable
private data class ErrorDto(
    val message: JsonElement? = null,
    val errorCode: String? = null,
    val errorMeta: ErrorMetaDto? = null,
)

@Serializable
private data class ErrorMetaDto(val targetBookId: Long? = null)

private fun JsonElement?.errorMessage(): String? = when (this) {
    is JsonPrimitive -> contentOrNull
    is JsonArray -> mapNotNull { (it as? JsonPrimitive)?.contentOrNull }.joinToString("\n")
    else -> null
}

internal class BookOrbitHttp(
    private val client: HttpClient,
    baseUrl: String,
    private val apiKey: String,
    private val onWriteAccepted: suspend () -> Unit,
) {
    private val root = "${baseUrl.trimEnd('/')}/api/v1"

    fun url(path: String): String = "$root/$path"

    suspend inline fun <reified T> read(
        path: String,
        method: HttpMethod = HttpMethod.Get,
        body: JsonObject? = null,
        noinline configure: HttpRequestBuilder.() -> Unit = {},
    ): T {
        val response = request(path, method, body, configure)
        return decode(response.bodyAsText())
    }

    // Decoder messages and causes can include raw JSON, including echoed credentials.
    private inline fun <reified T> decode(content: String): T = try {
        LenientJson.decodeFromString<T>(content)
    } catch (_: SerializationException) {
        throw SerializationException("Invalid BookOrbit response.")
    }

    fun bookDetail(fields: JsonObject): BookOrbitBook = decode<BookDto>(fields.toString()).toDomain().copy(
        hasReadStatus = "readStatus" in fields,
        hasRating = "ratingExact" in fields || "rating" in fields,
    )

    suspend fun write(path: String, method: HttpMethod, body: JsonObject? = null) {
        request(path, method, body)
        accepted()
    }

    suspend fun accepted() = onWriteAccepted()

    suspend inline fun <reified T> writeAndRead(
        path: String, method: HttpMethod, body: JsonObject, valid: (T) -> Boolean = { true },
    ): T? {
        val content = request(path, method, body).bodyAsText()
        val result = if (content.isBlank()) null else decode<T>(content)
        if (result != null && !valid(result)) throw SerializationException("Unexpected BookOrbit response.")
        accepted()
        return result
    }

    suspend fun request(
        path: String,
        method: HttpMethod,
        body: JsonObject?,
        configure: HttpRequestBuilder.() -> Unit = {},
    ): HttpResponse = client.request(url(path)) {
        this.method = method
        header("X-Api-Key", apiKey)
        if (body != null) {
            contentType(ContentType.Application.Json)
            setBody(body.toString())
        }
        configure()
    }.also {
        validate(it)
        if (it.status == HttpStatusCode.PartialContent) throw SerializationException("Incomplete BookOrbit response.")
    }

    suspend fun download(fileId: Long, destination: File) {
        var expectedLength: Long? = null
        client.prepareGet(url("books/files/$fileId/download")) {
            header("X-Api-Key", apiKey)
        }.downloadTo(destination) { response ->
            validate(response)
            if (response.status != HttpStatusCode.OK) {
                throw BookOrbitApiException(response.status.value, REQUEST_FAILED)
            }
            expectedLength = response.headers[HttpHeaders.ContentLength]?.toLongOrNull()
        }
        // Both callers supply the atomic writer's temporary file. Fail before it can be published.
        val actualLength = destination.length()
        if (actualLength == 0L || (expectedLength != null && actualLength != expectedLength)) {
            throw BookOrbitApiException(HttpStatusCode.OK.value, REQUEST_FAILED)
        }
    }

    private suspend fun validate(response: HttpResponse) {
        val status = response.status
        if (status.isSuccess()) return
        val error = runSuspendCatching { decode<ErrorDto>(response.bodyAsText()) }.getOrNull()
        val message = error?.message.errorMessage()?.takeIf { it.isNotBlank() }?.replace(apiKey, "[redacted]")
            ?: REQUEST_FAILED
        val code = error?.errorCode?.takeIf { it.isNotBlank() }?.replace(apiKey, "[redacted]")
        if (status.value == HttpStatusCode.Unauthorized.value) throw BookOrbitUnauthorizedException(message, code)
        val target = if (status.value == HttpStatusCode.NotFound.value && code == "BOOK_MERGED") error?.errorMeta?.targetBookId else null
        throw BookOrbitApiException(status.value, message, code, target)
    }
}
