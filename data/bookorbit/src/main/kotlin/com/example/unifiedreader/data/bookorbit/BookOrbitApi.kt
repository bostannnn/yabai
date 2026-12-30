package com.example.unifiedreader.data.bookorbit

import io.ktor.client.HttpClient
import io.ktor.util.AttributeKey
import java.net.URI

/** One server and key. The caller owns the shared Ktor client and its engine. */
class BookOrbitApi internal constructor(http: BookOrbitHttp) {
    val catalog: BookOrbitCatalogApi = CatalogApi(http)
    val media: BookOrbitMediaApi = MediaApi(http)
    val reading: BookOrbitReadingApi = ReadingApi(http)
    val sessions: BookOrbitSessionsApi = SessionsApi(http)
    val history: BookOrbitHistoryApi = HistoryApi(http)
    val collections: BookOrbitCollectionsApi = CollectionsApi(http)
    val annotations: BookOrbitAnnotationsApi = AnnotationsApi(http)
}

private val BookOrbitClient = AttributeKey<HttpClient>("BookOrbitClient")

fun createBookOrbitApi(
    httpClient: HttpClient, baseUrl: String, apiKey: String, onWriteAccepted: suspend () -> Unit = {},
): BookOrbitApi {
    require(apiKey.isNotBlank() && apiKey.all { it in ' '..'~' }) {
        "BookOrbit API key must be nonblank printable ASCII."
    }
    require('?' !in baseUrl && '#' !in baseUrl) { "BookOrbit base URL must not include a query or fragment." }
    val server = URI(baseUrl)
    require(server.scheme in setOf("https", "http") && server.rawAuthority != null && server.rawUserInfo == null)
    // Ktor forwards custom headers on redirects. Share a redirect-free configuration per engine owner,
    // keeping credentials only in the per-server transport and never in client defaults.
    val client = httpClient.attributes.computeIfAbsent(BookOrbitClient) {
        httpClient.config {
            followRedirects = false
            expectSuccess = false
        }
    }
    return BookOrbitApi(BookOrbitHttp(client, baseUrl, apiKey, onWriteAccepted))
}
