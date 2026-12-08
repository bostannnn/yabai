@file:Suppress("TooManyFunctions", "MagicNumber") // Oracle vectors intentionally contain literal server values.

package com.example.unifiedreader.data.stump

import com.example.unifiedreader.core.network.LenientJson
import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngineBase
import io.ktor.client.engine.HttpClientEngineConfig
import io.ktor.client.engine.callContext
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpProtocolVersion
import io.ktor.http.HttpStatusCode
import io.ktor.http.content.OutgoingContent
import io.ktor.http.content.TextContent
import io.ktor.http.headersOf
import io.ktor.util.date.GMTDate
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.InternalAPI
import io.ktor.utils.io.readRemaining
import java.io.File
import java.lang.reflect.Modifier
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.runBlocking
import kotlinx.io.readString
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Opt-in oracle: real Kotlin mapping and API calls, canned HTTP responses, no network or current time. */
class IosFixtureWriterTest {
    @Test fun dtos() = fixture("dtos", ::dtoCases)
    @Test fun progress() = fixture("progress", ::progressCases)
    @Test fun graphql() = fixture("graphql", ::graphQlCases)
    @Test fun requests() = fixture("requests", ::requestCases)
}

/*
 * {"functions":{"function":[{"name":"case","input":{...},"output":...}]}}
 * DTO inputs contain the original JSON string in body, decoded with production LenientJson.
 * Domain records use the sibling writers' type + alphabetically sorted stored fields (no computed getters).
 * Kotlin null is JSON null; a JsonNull stored in a nullable JsonElement field is {"type":"JsonNull"}.
 * JSON objects/arrays otherwise remain raw JSON; nulls inside those trees are necessarily JSON nulls.
 * Enums: {"type","name"}; lists: arrays; maps: {"entries":[{"key","value"}]}, HashMaps sorted by string key.
 * Only production evaluation is caught; encoding/harness failures fail the test. Errors include name AND message.
 * Requests add an ordered requests array beside name/input/output, including on failure. Byte arrays are unsigned arrays.
 * The test-only JSON bridge covers this API's two request DTOs and three response DTOs, using LenientJson like
 * NetworkModule's ContentNegotiation. It adds Accept: application/json and sends UTF-8 JSON without a charset
 * parameter, matching Ktor 3.0.3. URLs, queries and variables come from KtorStumpApi; binary responses use Ktor defaults.
 * Case totals: dtos 138, progress 123, graphql 115, requests 234 (610 total).
 */
private class FixtureCases {
    val functions = linkedMapOf<String, MutableList<JsonElement>>()

    fun case(function: String, name: String, input: JsonObject, compute: () -> Any?) {
        add(function, name, input, outcome(compute))
    }

    fun add(function: String, name: String, input: JsonObject, output: JsonElement, requests: List<JsonObject>? = null) {
        val cases = functions.getOrPut(function) { mutableListOf() }
        check(cases.none { (it as JsonObject)["name"] == JsonPrimitive(name) }) { "Duplicate case: $function/$name" }
        val fields = obj("name" to name, "input" to input).toMutableMap()
        fields["output"] = output
        if (requests != null) fields["requests"] = wire(requests)
        cases += JsonObject(fields)
    }

    inline fun <reified T> decoded(
        function: String,
        name: String,
        body: String,
        arguments: JsonObject = obj(),
        crossinline map: (T) -> Any?,
    ) = case(function, name, JsonObject(obj("body" to body) + arguments)) {
        map(LenientJson.decodeFromString<T>(body))
    }
}

@Suppress("TooGenericExceptionCaught") // Exceptions from production are oracle outputs; cancellation is not.
private fun outcome(compute: () -> Any?): JsonElement {
    val result = try {
        compute()
    } catch (exception: CancellationException) {
        throw exception
    } catch (exception: Exception) {
        return obj("error" to exception.javaClass.simpleName, "message" to exception.message)
    }
    return wire(result)
}

private fun fixture(area: String, build: (FixtureCases) -> Unit) {
    val path = System.getenv("YABAI_IOS_FIXTURES_DIR")
    assumeTrue("Set YABAI_IOS_FIXTURES_DIR to emit iOS oracle fixtures", !path.isNullOrBlank())
    val directory = File(requireNotNull(path))
    check(directory.isDirectory || directory.mkdirs()) { "Cannot create fixture directory: $directory" }
    val cases = FixtureCases().also(build)
    val functions = JsonObject(cases.functions.mapValues { JsonArray(it.value) })
    File(directory, "$area.json").writeText(obj("functions" to functions).toString() + "\n", Charsets.UTF_8)
}

private fun obj(vararg fields: Pair<String, Any?>): JsonObject = JsonObject(fields.associate { it.first to wire(it.second) })

private fun wire(value: Any?): JsonElement = when (value) {
    null -> JsonNull
    JsonNull -> obj("type" to "JsonNull")
    is JsonElement -> value
    is String -> JsonPrimitive(value)
    is Number -> {
        require(value.toDouble().isFinite()) { "Non-finite fixture number" }
        JsonPrimitive(value)
    }
    is Boolean -> JsonPrimitive(value)
    is Enum<*> -> obj("type" to value.declaringJavaClass.simpleName, "name" to value.name)
    is ByteArray -> JsonArray(value.map { JsonPrimitive(it.toInt() and 0xff) })
    is Iterable<*> -> JsonArray(value.map(::wire))
    is Map<*, *> -> mapWire(value)
    is Unit -> obj("type" to "Unit")
    else -> recordWire(value)
}

private fun mapWire(value: Map<*, *>): JsonObject {
    val entries = if (value is HashMap<*, *> && value !is LinkedHashMap<*, *>) {
        check(value.keys.all { it is String }) { "Add an explicit ordering for this map's keys" }
        value.entries.sortedBy { it.key as String }
    } else {
        value.entries.toList()
    }
    return obj("entries" to entries.map { obj("key" to it.key, "value" to it.value) })
}

private fun recordWire(value: Any): JsonObject {
    check(value.javaClass.name.startsWith("com.example.unifiedreader.")) { "Missing encoder for ${value.javaClass}" }
    val fields = linkedMapOf<String, JsonElement>("type" to JsonPrimitive(value.javaClass.simpleName))
    value.javaClass.declaredFields
        .filterNot { Modifier.isStatic(it.modifiers) || it.isSynthetic || it.name.contains('$') }
        .sortedBy { it.name }
        .forEach { field ->
            field.isAccessible = true
            fields[field.name] = wire(field.get(value))
        }
    return JsonObject(fields)
}

private const val BASE_URL = "https://stump.example/reader/"
private const val READ_AT = "2026-04-01T12:00:00Z"
private const val FINISHED_AT = "2026-04-02T12:00:00Z"
private const val MEDIA_ID = "media-1"
private const val ITEM_ID = "stump:item:media-1"
private const val TOKEN = "fixture-access"
private const val MEDIA_BODY = """{
    "id":"media-1","resolvedName":"Saga 001.cbz","extension":"cbz","pages":28,
    "thumbnail":{"url":"/api/v2/media/media-1/thumbnail"},
    "metadata":{"title":" Opening Shot ","summary":"A family on the run.\nIssue one.","volume":1,"number":"01",
        "pageCount":32,"publisher":" Image ","genres":[" Fantasy ","fantasy","Sci-Fi"," "],
        "language":" en ","year":2012},
    "tags":[{"name":" Space Opera "},{"name":"space opera"},{"name":"Family"},{"name":null},{}],
    "readProgress":{"page":3,"percentageCompleted":9.375,"updatedAt":"2026-04-01T12:00:00Z"},
    "readHistory":[],"unknownServerField":true
}"""

private fun seriesSample(): StumpSeriesEntry = StumpSeriesEntry(
    "series-1", "library-1", "Saga", "https://stump.example/reader/api/v2/series/series-1/thumbnail",
)

private fun dtoCases(out: FixtureCases) {
    sessionCases(out)
    libraryCases(out)
    seriesCases(out)
    mediaCases(out)
    mediaMetadataCases(out)
    detailCases(out)
    jsonElementCases(out)
}

private fun sessionCases(out: FixtureCases) {
    listOf(
        "{}", """{"accessToken":null,"refreshToken":null}""", """{"accessToken":""}""",
        """{"accessToken":" \t"}""", """{"accessToken":"access"}""",
        """{"accessToken":" access ","refreshToken":" refresh ","unknown":true}""",
        """{"accessToken":"access","refreshToken":""}""", """{"accessToken":"access","refreshToken":" "}""",
        """{"accessToken":"access","refreshToken":null}""", """{"access_token":"wrong-field"}""",
    ).forEachIndexed { index, body ->
        out.decoded<StumpLoginResponseDto>("StumpLoginResponseDto.toSession", "login-$index", body) { it.toSession() }
        out.decoded<StumpRefreshTokenResponseDto>("StumpRefreshTokenResponseDto.toSession", "refresh-$index", body) { it.toSession() }
    }
}

private fun libraryCases(out: FixtureCases) {
    listOf("{}", """{"id":null}""", """{"id":""}""", """{"id":" "}""", """{"id":"library-1"}""",
        """{"id":"library-1","name":null}""", """{"id":"library-1","name":" "}""",
        """{"id":" library-1 ","name":" Comics ","unknown":1}""",
    ).forEachIndexed { index, body ->
        out.decoded<StumpLibraryNodeDto>("StumpLibraryNodeDto.toDomain", "library-$index", body) { it.toDomain() }
    }
}

private fun seriesCases(out: FixtureCases) {
    listOf("{}", """{"id":null}""", """{"id":""}""", """{"id":" "}""", """{"id":"series-1"}""",
        """{"id":"series-1","resolvedName":" ","thumbnail":null}""",
        """{"id":" series-1 ","resolvedName":" Saga ","thumbnail":{}}""",
    ).forEachIndexed { index, body -> seriesCase(out, "identity-$index", body, BASE_URL) }
    coverValues().forEachIndexed { index, cover ->
        listOf(BASE_URL, BASE_URL.trimEnd('/')).forEachIndexed { baseIndex, base ->
            val body = """{"id":"series-1","resolvedName":"Saga","thumbnail":{"url":${wire(cover)}}}"""
            seriesCase(out, "cover-$index-base-$baseIndex", body, base)
            mediaCase(out, "cover-$index-base-$baseIndex", """{"thumbnail":{"url":${wire(cover)}}}""", base)
        }
    }
}

private fun coverValues(): List<String?> = listOf(
    null, "", " ", "/api/v2/media/media-1/thumbnail", "api/v2/media/media-1/thumbnail",
    "https://covers.example/saga.jpg", "HTTP://covers.example/saga.jpg", "//covers.example/saga.jpg",
)

private fun seriesCase(out: FixtureCases, name: String, body: String, base: String) {
    out.decoded<StumpSeriesNodeDto>("StumpSeriesNodeDto.toEntry", name, body,
        obj("baseUrl" to base, "libraryId" to "library-1")) { it.toEntry(base, "library-1") }
}

/** Patch server JSON fields, never construct a DTO in mapping cases. */
private fun mediaBody(patch: String): String {
    val defaults = LenientJson.parseToJsonElement("""{"id":"media-1","extension":"cbz"}""") as JsonObject
    return JsonObject(defaults + (LenientJson.parseToJsonElement(patch) as JsonObject)).toString()
}

private fun mediaCase(out: FixtureCases, name: String, patch: String, base: String = BASE_URL) {
    val series = seriesSample()
    val publishers = listOf("Series Publisher")
    val genres = listOf("Series Genre")
    val tags = listOf("Series Tag")
    out.decoded<StumpMediaNodeDto>("StumpMediaNodeDto.toCatalogEntry", name, mediaBody(patch),
        obj("baseUrl" to base, "series" to series, "seriesPublishers" to publishers, "seriesGenres" to genres,
            "seriesTags" to tags)) { it.toCatalogEntry(base, series, publishers, genres, tags) }
}

private fun mediaCases(out: FixtureCases) {
    mediaCase(out, "full", MEDIA_BODY)
    listOf(null, "", " ", "cbz", "CBR", "zip", "RAR", ".cbz", " .CBR ", "pdf", "EPUB", ".PDF", ".epub",
        "cb7", "cbt", "7z", "tar", "jpg", "mobi", "unknown").forEachIndexed { index, extension ->
        mediaCase(out, "format-$index", """{"extension":${wire(extension)}}""")
    }
    listOf(null, "", " ", " media-1 ").forEachIndexed { index, id ->
        mediaCase(out, "id-$index", """{"id":${wire(id)}}""")
    }
    listOf(
        "{}", """{"resolvedName":"File name","metadata":null}""",
        """{"resolvedName":"Saga","metadata":{}}""",
        """{"resolvedName":" ","metadata":{"title":" ","summary":" "},"thumbnail":{}}""",
        """{"resolvedName":"File name","metadata":{"title":"Metadata title","summary":" Keep spaces "}}""",
        """{"pages":28,"metadata":{"pageCount":0}}""", """{"pages":28,"metadata":{"pageCount":-1}}""",
        """{"pages":0}""", """{"pages":-1}""", """{"pages":28,"metadata":{"pageCount":null}}""",
    ).forEachIndexed { index, patch -> mediaCase(out, "fallback-$index", patch) }
}

private fun mediaMetadataCases(out: FixtureCases) {
    listOf(
        "null", "{}", """{"publisher":" ","genres":[" ",""],"language":" "}""",
        """{"publisher":"Image, Dark Horse","genres":null,"language":null}""",
        """{"publisher":" Image ","genres":[" Fantasy ","fantasy","FANTASY","Sci-Fi"],"language":" en,fr "}""",
    ).forEachIndexed { index, metadata ->
        mediaCase(out, "facets-$index", """{"metadata":$metadata,"tags":[{}, {"name":" "},{"name":null}]}""")
    }
    listOf("null", "[]", """[{"name":" Space "},{"name":"space"},{"name":"SPACE"},{"name":"Adventure"}]""")
        .forEachIndexed { index, tags -> mediaCase(out, "tags-$index", """{"tags":$tags}""") }
    listOf("null", "1", "1.5", "\"02\"", "\" 2 \"", "\"\"", "\" \"", "true", "[1,\"2\"]", "{\"label\":\"Annual\"}")
        .forEachIndexed { index, value ->
            mediaCase(out, "display-$index", """{"metadata":{"volume":$value,"number":$value}}""")
        }
    listOf(null, 0, 1, 999, 1000, 2012, 9999, 10000).forEachIndexed { index, year ->
        mediaCase(out, "year-$index", """{"metadata":{"year":$year}}""")
    }
}

private fun detailCases(out: FixtureCases) {
    val series = seriesSample()
    listOf(
        "{}", """{"media":null}""", """{"media":[]}""",
        """{"id":"ignored","resolvedName":"Ignored title","metadata":{"publisher":" Image ",
            "genres":[" Fantasy ","fantasy","Sci-Fi"]},"tags":[{"name":" Space "},{"name":"space"}],
            "media":[$MEDIA_BODY,{}, {"id":"skip","extension":"epub"},{"id":"media-2","extension":"rar"},
                {"id":"media-1","extension":"zip","resolvedName":"Duplicate retained"}]}""",
        """{"metadata":null,"tags":null,"media":[{"id":"media-1","extension":"cbz"}]}""",
        """{"metadata":{"publisher":" ","genres":[" "]},"tags":[{}],
            "media":[{"id":"media-1","extension":"cbz","metadata":{"publisher":" Own ","genres":["Own"]}}]}""",
    ).forEachIndexed { index, body ->
        out.decoded<StumpSeriesDetailDto>("StumpSeriesDetailDto.toCatalogEntries", "detail-$index", body,
            obj("baseUrl" to BASE_URL, "series" to series)) { it.toCatalogEntries(BASE_URL, series) }
    }
}

private fun jsonElementCases(out: FixtureCases) {
    // These are serializer probes, separate from raw-server-body mapping cases. Preserve null vs JsonNull in inputs.
    listOf<JsonElement?>(null, JsonNull, JsonPrimitive("null"), JsonPrimitive(1)).forEachIndexed { index, value ->
        val dto = StumpMediaMetadataDto(volume = value, number = value)
        out.case("StumpMediaMetadataDto.encode", "nullable-element-$index", obj("value" to dto)) {
            LenientJson.encodeToString(dto)
        }
    }
}

private fun progressCases(out: FixtureCases) {
    activeProgressCases(out)
    finishedProgressCases(out)
    epubProgressCases(out)
    listOf("{}", """{"readProgress":null,"readHistory":null}""", """{"readHistory":[]}""",
        """{"readHistory":[{}, {"completedAt":null},{"completedAt":"bad"}]}""",
        """{"readProgress":{}}""", """{"readProgress":{"page":0,"percentageCompleted":0}}""",
    ).forEachIndexed { index, fields -> progressCase(out, "unread-$index", fields, 28) }
}

private fun progressCase(out: FixtureCases, name: String, fields: String, count: Int?) {
    // pages deliberately disagrees with the argument: the mapper uses the supplied count.
    val body = JsonObject(obj("id" to MEDIA_ID, "pages" to 500) +
        (LenientJson.parseToJsonElement(fields) as JsonObject)).toString()
    out.decoded<StumpMediaProgressDto>("StumpMediaProgressDto.toReadingProgress", name, body,
        obj("itemId" to ITEM_ID, "pageCount" to count)) { it.toReadingProgress(ITEM_ID, count) }
    val media = JsonObject((LenientJson.parseToJsonElement(body) as JsonObject) +
        (LenientJson.parseToJsonElement("""{"metadata":{"pageCount":$count},"pages":$count}""") as JsonObject))
    mediaCase(out, "progress-$name", media.toString())
}

private fun activeProgressCases(out: FixtureCases) {
    listOf("null", "0", "-20", "0.75", "1", "1.01", "75", "99.9", "100", "120", "\"75\"", "\"0.75\"",
        "\"1\"", "\"bad\"", "true", "{}", "[]").forEachIndexed { index, percentage ->
        progressCase(out, "percent-$index",
            """{"readProgress":{"page":3,"percentageCompleted":$percentage,"updatedAt":"$READ_AT"}}""", 28)
    }
    listOf<Int?>(null, -3, 0, 1, 27, 28, 29).forEachIndexed { index, page ->
        progressCase(out, "page-$index", """{"readProgress":{"page":$page,"percentageCompleted":1}}""", 28)
    }
    listOf<Int?>(null, -1, 0, 1, 28).forEachIndexed { index, count ->
        progressCase(out, "count-$index", """{"readProgress":{"page":40,"percentageCompleted":0.3}}""", count)
        progressCase(out, "finished-count-$index", """{"readProgress":{"percentageCompleted":100}}""", count)
    }
    listOf<String?>(null, "", "bad", "2026-04-01T15:00:00+03:00", "2026-04-01T12:00:00.1234567Z")
        .forEachIndexed { index, date ->
            progressCase(out, "date-$index", """{"readProgress":{"page":3,"updatedAt":${wire(date)}}}""", 28)
        }
}

private fun finishedProgressCases(out: FixtureCases) {
    val history = """[{"completedAt":"$READ_AT"},{"completedAt":"$FINISHED_AT"},{"completedAt":"bad"},{}]"""
    listOf<Int?>(null, -1, 0, 1, 28).forEachIndexed { index, count ->
        progressCase(out, "history-$index", """{"readHistory":$history}""", count)
    }
    listOf<String?>(null, "bad", READ_AT, FINISHED_AT, "2026-04-03T12:00:00Z").forEachIndexed { index, date ->
        progressCase(out, "history-vs-active-$index",
            """{"readHistory":$history,"readProgress":{"page":3,"percentageCompleted":0.3,"updatedAt":${wire(date)}}}""", 28)
    }
    progressCase(out, "history-unsorted",
        """{"readHistory":[{"completedAt":"$FINISHED_AT"},{"completedAt":"$READ_AT"}]}""", 28)
    progressCase(out, "history-invalid-active-valid",
        """{"readHistory":[{"completedAt":"bad"}],"readProgress":{"page":3,"percentageCompleted":0.3}}""", 28)
}

private fun epubProgressCases(out: FixtureCases) {
    // Stump currently has no EPUB mapping/locator branch. Unknown locator fields are ignored; capture that fact.
    listOf(
        """{"readProgress":{"cfi":"epubcfi(/6/12!/4/2)","locator":{"href":"chapter3.xhtml"}}}""",
        """{"readProgress":{"cfi":"epubcfi(/6/12!/4/2)","percentageCompleted":0.4}}""",
        """{"readProgress":{"percentageCompleted":"40"}}""",
    ).forEachIndexed { index, fields ->
        progressCase(out, "epub-shaped-$index", fields, null)
        mediaCase(out, "epub-rejected-$index", """{"extension":"epub",${fields.drop(1)}""")
    }
}

private fun graphQlCases(out: FixtureCases) {
    graphQlBodyCases(out)
    graphQlAuthorizationCases(out)
    listOf(
        StumpGraphQlErrorDetail("resolver failed"),
        StumpGraphQlErrorDetail(" resolver failed ", listOf("seriesById", "media", "0", "thumbnail"), "INTERNAL"),
        StumpGraphQlErrorDetail("failure", listOf("", "media", "")),
    ).forEachIndexed { index, detail ->
        out.case("StumpGraphQlErrorDetail.displayMessage", "detail-$index", obj("receiver" to detail)) { detail.displayMessage }
    }
    out.case("StumpGraphQlException", "empty-errors", obj("errors" to emptyList<StumpGraphQlErrorDetail>())) {
        throw StumpGraphQlException(emptyList())
    }
}

private fun graphQlBodyCases(out: FixtureCases) {
    listOf(
        "{}", """{"data":null}""", """{"data":{}}""", """{"data":{"seriesById":null}}""",
        """{"data":{"libraries":{"nodes":[{"id":"library-1","name":"Comics"}]}},"unknown":true}""",
        """{"data":{},"errors":[]}""", """{"data":{},"errors":null}""",
        """{"errors":[{"message":"resolver failed"}]}""",
        """{"data":{"seriesById":null},"errors":[{"message":"thumbnail resolver failed",
            "path":["seriesById","media",0,"thumbnail"],"extensions":{"code":"INTERNAL"}},
            {"message":"second failure","path":[]}]}""",
        """{"data":{},"errors":[{}, {"message":null},{"message":""},{"message":" "}]}""",
        """{"errors":[{}, {"message":" "}]}""",
        """{"data":{},"errors":[{"message":"odd path","path":[null,true,2,{"field":"media"},[1]],
            "extensions":{"code":{"kind":"INTERNAL"}}}]}""",
        """{"data":{},"errors":[{"message":"failure","extensions":{"code":null}}]}""",
        """{"data":{},"errors":[{"message":"failure","extensions":{"code":" "}}]}""",
        """{"data":{},"errors":[{"extensions":{"code":"UNAUTHORIZED"}}]}""",
        """{"data":{},"errors":[null]}""", """{"data":{},"errors":[42]}""",
        """{"data":{},"errors":[{"message":{}}]}""", """{"data":{},"errors":[{"message":"x","path":"bad"}]}""",
        """{"data":{},"errors":[{"message":"x","extensions":[]}]}""",
    ).forEachIndexed { index, body -> graphQlCase(out, "body-$index", body) }
}

private fun graphQlCase(out: FixtureCases, name: String, body: String) {
    listOf(false, true).forEach { partial ->
        out.decoded<StumpGraphQlResponseDto>("StumpGraphQlResponseDto.requireGraphQlData", "$name-partial-$partial", body,
            obj("allowPartialData" to partial)) { it.requireGraphQlData(partial) }
    }
}

private fun graphQlAuthorizationCases(out: FixtureCases) {
    val messages = listOf("", "Unauthorized", "UNAUTHORIZED access", "user is not authenticated", "Invalid Token supplied",
        "token expired", "Unauthenticated", "not authorized", "not  authenticated", "invalid-token", "resolver failed")
    messages.forEachIndexed { index, message ->
        out.case("String.isUnauthorizedGraphQlMessage", "message-$index", obj("receiver" to message)) {
            message.isUnauthorizedGraphQlMessage()
        }
        graphQlCase(out, "message-$index", """{"data":{},"errors":[{"message":${wire(message)}}]}""")
    }
    val codes = listOf("", "UNAUTHENTICATED", "unauthorized", " invalid-token ", "TOKEN_EXPIRED", "jwt-expired",
        "Authentication_Error", "INVALID TOKEN", "FORBIDDEN", "X_UNAUTHORIZED", "UNAUTHORIZED_X", "internal")
    codes.forEachIndexed { index, code ->
        out.case("String.isUnauthorizedGraphQlExtensionCode", "code-$index", obj("receiver" to code)) {
            code.isUnauthorizedGraphQlExtensionCode()
        }
        graphQlCase(out, "code-$index",
            """{"data":{},"errors":[{"message":"resolver failed","extensions":{"code":${wire(code)}}}]}""")
    }
    graphQlCase(out, "auth-after-ordinary-error", """{"data":{},"errors":[{"message":"resolver failed"},
        {"message":"not authenticated"}]}""")
}

// Only the transformations needed by this module; no content-negotiation/mock-engine dependency is required.
private val FIXTURE_JSON = createClientPlugin("StumpFixtureJson") {
    transformRequestBody { request, content, _ ->
        request.headers.append(HttpHeaders.Accept, ContentType.Application.Json.toString())
        val text = when (content) {
            is StumpLoginRequestDto -> LenientJson.encodeToString(content)
            is StumpGraphQlRequestDto -> LenientJson.encodeToString(content)
            else -> null
        }
        text?.let {
            request.headers.remove(HttpHeaders.ContentType)
            TextContent(it, ContentType.Application.Json)
        }
    }
    transformResponseBody { _, content, requestedType ->
        when (requestedType.type) {
            StumpLoginResponseDto::class -> LenientJson.decodeFromString<StumpLoginResponseDto>(content.readRemaining().readString())
            StumpRefreshTokenResponseDto::class ->
                LenientJson.decodeFromString<StumpRefreshTokenResponseDto>(content.readRemaining().readString())
            StumpGraphQlResponseDto::class -> LenientJson.decodeFromString<StumpGraphQlResponseDto>(content.readRemaining().readString())
            else -> null
        }
    }
}

private class FixtureEngine(private val response: CannedResponse) : HttpClientEngineBase("stump-fixtures") {
    override val config = HttpClientEngineConfig()
    val requests = mutableListOf<JsonObject>()

    @OptIn(InternalAPI::class)
    override suspend fun execute(data: HttpRequestData): HttpResponseData {
        val text = when (val body = data.body) {
            is OutgoingContent.ByteArrayContent -> body.bytes().toString(Charsets.UTF_8)
            is OutgoingContent.NoContent -> ""
            else -> throw AssertionError("Unexpected fixture request body: ${body.javaClass.simpleName}")
        }
        requests += obj("method" to data.method.value, "url" to data.url.toString(), "body" to text,
            "headers" to obj(
                HttpHeaders.Authorization to data.headers[HttpHeaders.Authorization],
                HttpHeaders.ContentType to (data.body.contentType?.toString() ?: data.headers[HttpHeaders.ContentType]),
                HttpHeaders.Accept to data.headers[HttpHeaders.Accept],
            ))
        return HttpResponseData(
            HttpStatusCode.fromValue(response.status), GMTDate(0), headersOf(HttpHeaders.ContentType, response.contentType),
            HttpProtocolVersion.HTTP_1_1, ByteReadChannel(response.bytes), callContext(),
        )
    }
}

private data class CannedResponse(
    val body: String = "{\"data\":{}}",
    val status: Int = 200,
    val contentType: String = "application/json",
) {
    val bytes: ByteArray get() = body.toByteArray(Charsets.UTF_8)
}

private data class ApiCall(
    val method: String,
    val name: String,
    val arguments: JsonObject,
    val response: CannedResponse,
    val invoke: suspend (StumpApi) -> Any?,
)

private fun requestCases(out: FixtureCases) {
    val calls = authCalls() + queryCalls() + mutationCalls() + downloadCalls()
    listOf("https://stump.example/reader", BASE_URL, "https://stump.example/reader/api",
        "https://stump.example/reader/api/", "https://stump.example/reader/api/v2",
        "https://stump.example/reader/api/v2/").forEachIndexed { index, base ->
        calls.forEach { call -> requestCase(out, "base-$index-${call.name}", base, call) }
    }
    requestErrorCases(out, calls)
}

private fun requestCase(out: FixtureCases, name: String, base: String, call: ApiCall) {
    val engine = FixtureEngine(call.response)
    val client = HttpClient(engine) { install(FIXTURE_JSON) }
    try {
        val api = KtorStumpApi(client, base)
        val output = outcome { runBlocking { call.invoke(api) } }
        val input = JsonObject(obj("baseUrl" to base, "response" to obj("status" to call.response.status,
            "contentType" to call.response.contentType, "body" to call.response.body)) + call.arguments)
        out.add("KtorStumpApi.${call.method}", name, input, output, engine.requests.toList())
    } finally {
        client.close()
        engine.close()
    }
}

private fun authCalls(): List<ApiCall> {
    val response = CannedResponse("""{"accessToken":" fixture-access ","refreshToken":"fixture-refresh","unknown":true}""")
    return listOf(
        ApiCall("login", "login", obj("username" to "reader", "password" to "quote\" line\nпароль"), response) {
            it.login("reader", "quote\" line\nпароль")
        },
        ApiCall("refreshSession", "refresh", obj("refreshToken" to "fixture-refresh"), response) {
            it.refreshSession("fixture-refresh")
        },
    )
}

private fun queryCalls(): List<ApiCall> {
    val series = seriesSample()
    val detail = CannedResponse("""{"data":{"seriesById":{"media":[$MEDIA_BODY,{"id":"skip","extension":"epub"}]}}}""")
    val libraries = CannedResponse("""{"data":{"libraries":{"nodes":[{}, {"id":"library-1","name":"Comics"}]}}}""")
    val entries = CannedResponse("""{"data":{"series":{"nodes":[{}, {"id":"series-1","resolvedName":"Saga",
        "thumbnail":{"url":"/api/v2/series/series-1/thumbnail"}}]}}}""")
    val progress = CannedResponse("""{"data":{"mediaById":{"readProgress":{"page":3,"percentageCompleted":75}}}}""")
    return listOf(
        ApiCall("getLibraries", "libraries", obj("accessToken" to TOKEN), libraries) { it.getLibraries(TOKEN) },
        ApiCall("getSeries", "series", obj("accessToken" to TOKEN, "libraryId" to "library-1"), entries) {
            it.getSeries(TOKEN, "library-1")
        },
        ApiCall("getSeriesDetail", "detail", obj("accessToken" to TOKEN, "series" to series), detail) {
            it.getSeriesDetail(TOKEN, series)
        },
        ApiCall("getSeriesDetailResult", "detail-result", obj("accessToken" to TOKEN, "series" to series), detail) {
            it.getSeriesDetailResult(TOKEN, series)
        },
        ApiCall("getProgress", "progress", obj("accessToken" to TOKEN, "mediaId" to MEDIA_ID,
            "itemId" to ITEM_ID, "pageCount" to 28), progress) { it.getProgress(TOKEN, MEDIA_ID, ITEM_ID, 28) },
    )
}

private fun mutationCalls(): List<ApiCall> {
    val updates = listOf(-1, 0, 27).map { page ->
        ApiCall("updatePagedProgress", "update-$page", obj("accessToken" to TOKEN, "mediaId" to MEDIA_ID,
            "pageIndex" to page), CannedResponse()) { it.updatePagedProgress(TOKEN, MEDIA_ID, page) }
    }
    val completions = listOf(false, true).flatMap { complete ->
        listOf<Int?>(null, 0, 27).map { page ->
            ApiCall("markMediaComplete", "complete-$complete-page-$page", obj("accessToken" to TOKEN, "mediaId" to MEDIA_ID,
                "isComplete" to complete, "pageIndex" to page), CannedResponse()) {
                it.markMediaComplete(TOKEN, MEDIA_ID, complete, page)
            }
        }
    }
    return updates + completions
}

private fun downloadCalls(): List<ApiCall> {
    val response = CannedResponse("fixture\u0000bytes\né", contentType = "application/octet-stream")
    val args = obj("accessToken" to TOKEN, "mediaId" to MEDIA_ID)
    val calls = listOf(
        ApiCall("downloadPageImage", "page", JsonObject(args + obj("pageIndex" to 0)), response) {
            it.downloadPageImage(TOKEN, MEDIA_ID, 0)
        },
        ApiCall("downloadThumbnail", "thumbnail", args, response) { it.downloadThumbnail(TOKEN, MEDIA_ID) },
        ApiCall("downloadSeriesThumbnail", "series-thumbnail", obj("accessToken" to TOKEN, "seriesId" to "series-1"), response) {
            it.downloadSeriesThumbnail(TOKEN, "series-1")
        },
        ApiCall("downloadMediaFile", "file", args, response) { downloadFileBytes(it) },
    )
    return calls + listOf("/reader/cover.jpg", "cover.jpg?size=small", "https://stump.example/reader/cover.jpg",
        "https://other.example/cover.jpg", "http://stump.example/cover.jpg").mapIndexed { index, url ->
        ApiCall("downloadUrl", "url-$index", obj("accessToken" to TOKEN, "url" to url), response) { it.downloadUrl(TOKEN, url) }
    }
}

private suspend fun downloadFileBytes(api: StumpApi): ByteArray {
    val destination = File.createTempFile("stump-fixture-", ".bin")
    return try {
        api.downloadMediaFile(TOKEN, MEDIA_ID, destination)
        destination.readBytes()
    } finally {
        check(destination.delete()) { "Could not remove fixture download" }
    }
}

private fun requestErrorCases(out: FixtureCases, calls: List<ApiCall>) {
    // Every method takes the common HTTP error path. Avoid cases that reject a URL before sending any request.
    val methods = calls.distinctBy { it.method }
    val responses = listOf(
        CannedResponse("not JSON", 401), CannedResponse("Backend unavailable", 503),
        CannedResponse("", 500), CannedResponse("Upstream UNAUTHORIZED", 403),
    )
    methods.forEach { call ->
        responses.forEachIndexed { index, response ->
            requestCase(out, "http-error-$index", BASE_URL, call.copy(response = response))
        }
    }
    val graphQl = queryCalls() + mutationCalls().distinctBy { it.method }
    val graphQlResponses = listOf(
        CannedResponse("""{"errors":[{"message":"resolver failed"}]}"""),
        CannedResponse("""{"data":{"seriesById":{"media":[$MEDIA_BODY]}},"errors":[
            {"message":"thumbnail failed","path":["seriesById","media",0,"thumbnail"]}]}"""),
        CannedResponse("""{"data":{},"errors":[{"message":"failure","extensions":{"code":"TOKEN_EXPIRED"}}]}"""),
        CannedResponse("""{"data":{}}"""),
    )
    graphQl.forEach { call ->
        graphQlResponses.forEachIndexed { index, response ->
            requestCase(out, "graphql-response-$index", BASE_URL, call.copy(response = response))
        }
    }
}
