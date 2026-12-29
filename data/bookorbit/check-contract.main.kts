// From the repository root with Kotlin 2.x and JDK 17+, run
// kotlin data/bookorbit/check-contract.main.kts --live
// Supply BOOKORBIT_BASE_URL and BOOKORBIT_API_KEY through the environment.
// Without --live, replay the checked-in JSON. No mutations or binary downloads.
@file:DependsOn("org.jetbrains.kotlinx:kotlinx-serialization-json-jvm:1.7.3")

import java.io.File
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.time.Duration
import java.time.LocalDate
import java.time.temporal.IsoFields
import kotlinx.serialization.json.*

val fixtures = File("data/bookorbit/src/test/resources/bookorbit/v3.14.0")
val live = args.singleOrNull() == "--live"
require(args.isEmpty() || live) { "Use --live or no arguments" }
val client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build()
val failures = mutableSetOf<String>()
val structural = setOf("id", "items", "total", "days", "version", "features")
// Only the CBZ count route requires pageCount. It is optional in book metadata.
val integerFields = setOf(
    "pageCount", "page", "pageno", "pageIndex", "pageSize", "size", "total", "limit", "offset",
    "year", "week", "publishedYear", "displayOrder", "bookCount", "workCount", "readCount", "readingCount",
    "ownedVolumeCount", "readVolumeCount", "expectedBookCount", "gapCount", "volume", "chapter", "issue",
    "durationSeconds", "secondsOnDay", "totalSessions", "longestSessionSeconds", "backtrackCount",
    "readNumber", "completedReads", "sessions", "highlightCount", "journalCount", "reads", "completed", "rereads",
)
val longFields = setOf(
    "id", "fileId", "bookId", "bookFileId", "jumpFileId", "libraryId", "seriesId", "userId", "nextBookId",
    "coverBookIds[]", "sessionId", "attemptId", "sizeBytes", "totalSeconds", "seconds", "readingSeconds",
    "listeningSeconds", "removedSeconds", "pages",
)

fun fetch(path: String, query: Boolean): JsonElement {
    val base = checkNotNull(System.getenv("BOOKORBIT_BASE_URL")).trimEnd('/')
    val key = checkNotNull(System.getenv("BOOKORBIT_API_KEY"))
    val server = URI(base)
    require(server.scheme in listOf("https", "http") && server.host != null && server.userInfo == null)
    require(server.query == null && server.fragment == null && key.isNotBlank())
    val url = URI("$base/api/v1/$path")
    val request = HttpRequest.newBuilder(url).timeout(Duration.ofSeconds(30)).header("X-Api-Key", key)
    if (query) {
        val body = """{"sort":[{"field":"addedAt","dir":"asc"}],"pagination":{"page":0,"size":3}}"""
        request.header("Content-Type", "application/json").POST(HttpRequest.BodyPublishers.ofString(body))
    }
    val response = client.send(request.build(), HttpResponse.BodyHandlers.ofString())
    check(response.statusCode() in 200..299)
    return Json.parseToJsonElement(response.body())
}

// Compare types where there is evidence. Ignore additive keys, nulls and changes to list length.
// Require structural fields even if a sample page has no items.
fun compare(sample: JsonElement, actual: JsonElement, path: String, errors: MutableSet<String>) {
    if (sample == JsonNull || actual == JsonNull) return
    when {
        sample is JsonObject && actual is JsonObject -> {
            for ((field, value) in sample) {
                val child = actual[field]
                val required = field in structural || (path == "cbz-pages" && field == "pageCount")
                if (required && value != JsonNull && (child == null || child == JsonNull)) {
                    errors += "$path.$field missing"
                } else if (child != null) {
                    compare(value, child, "$path.$field", errors)
                }
            }
        }
        sample is JsonArray && actual is JsonArray ->
            sample.take(3).forEach { item -> actual.forEach { compare(item, it, "$path[]", errors) } }
        sample is JsonPrimitive && actual is JsonPrimitive -> {
            val field = path.substringAfterLast('.')
            val compatible = when {
                sample.isString -> actual.isString
                actual.isString -> false
                sample.booleanOrNull != null -> actual.booleanOrNull != null
                field in integerFields -> actual.intOrNull != null
                field in longFields -> actual.longOrNull != null
                else -> actual.doubleOrNull?.isFinite() == true
            }
            if (!compatible) errors += "$path changed type"
        }
        else -> errors += "$path changed shape"
    }
}

// Replaying identical fixtures alone cannot detect an overly permissive comparison.
fun checkComparator() {
    fun matches(path: String, sample: String, actual: String): Boolean {
        val errors = mutableSetOf<String>()
        compare(Json.parseToJsonElement(sample), Json.parseToJsonElement(actual), path, errors)
        return errors.isEmpty()
    }
    val count = File(fixtures, "cbz-pages.json").readText()
    check(!matches("cbz-pages", count, "{}"))
    check(!matches("cbz-pages", count, """{"pageCount":null}"""))
    check(!matches("cbz-pages", count, """{"pageCount":12.5}"""))
    check(matches("cbz-pages", count, """{"pageCount":12}"""))
    check(matches("book-detail-epub", count, "{}"))
    check(matches("book", """{"readingProgress":0}""", """{"readingProgress":12.5}"""))
    check(!matches("book", """{"id":1}""", """{"id":1.5}"""))
}

if (!live) checkComparator()

fun probe(name: String, path: String, query: Boolean = false): JsonElement? {
    val sample = Json.parseToJsonElement(File(fixtures, "$name.json").readText())
    // Never print server payloads, identifiers, URLs or exception details.
    val actual = try {
        if (live) fetch(path, query) else sample
    } catch (e: Exception) {
        failures += "$name failed (${e.javaClass.simpleName})"
        return null
    }
    if (actual == JsonNull) failures += "$name null response" else compare(sample, actual, name, failures)
    println("Checked $name")
    return actual
}

fun JsonElement?.rows(): List<JsonObject> {
    val array = if (this is JsonObject) get("items") else this
    return (array as? JsonArray).orEmpty().filterIsInstance<JsonObject>()
}

fun JsonObject.idOf() = (get("id") as? JsonPrimitive)?.longOrNull

val info = probe("app-info", "app-info") as? JsonObject
probe("auth-me", "auth/me")
val libraries = probe("libraries", "libraries").rows()
val cards = probe("books-query-books", "books/query", query = true).rows().toMutableList()
// Both library fixtures describe the same card schema. Never assume recorded ids on a live server.
val cardSamples = listOf("library-books-comics", "library-books-manga")
for ((index, library) in libraries.take(3).withIndex()) {
    val id = library.idOf() ?: continue
    val sample = cardSamples[index % cardSamples.size]
    cards += probe(sample, "libraries/$id/books", query = true).rows()
}
val byFormat = cards.distinctBy { it.idOf() }.associateBy {
    (it["files"].rows().firstOrNull()?.get("format") as? JsonPrimitive)?.content
}
for (format in listOf("epub", "cbz")) {
    val card = byFormat[format]
    if (card == null) {
        println("Skipped $format detail, no example on sampled pages")
        continue
    }
    val id = card.idOf() ?: continue
    probe("book-detail-$format", "books/$id")
    val file = card["files"].rows().firstOrNull()?.idOf()
    if (format == "cbz" && file != null) probe("cbz-pages", "cbz/files/$file/pages")
}
cards.firstOrNull()?.idOf()?.let { id ->
    probe("reading-progress", "reading-progress?bookId=$id")
    cards.first()["files"].rows().firstOrNull()?.idOf()?.let { file ->
        probe("reading-progress", "reading-progress?fileId=$file")
    }
    probe("book-sessions", "books/$id/sessions?page=1&pageSize=25")
    probe("reading-attempts", "books/$id/reading-attempts")
    probe("annotations", "books/$id/annotations")
    probe("bookmarks", "books/$id/bookmarks")
}
probe("series-list", "series?page=0&size=3").rows().firstOrNull()?.idOf()?.let { id ->
    val books = probe("series-books", "series/$id/books?page=0&size=3").rows()
    books.firstOrNull()?.idOf()?.let { book -> probe("series-next", "series/$id/books/$book/next") }
}
probe("collections", "collections").rows().firstOrNull()?.idOf()?.let { id ->
    probe("collection-books", "collections/$id/books?page=0&size=3")
}
probe("reading-history", "reading-history?limit=3&offset=0")
if (JsonPrimitive("reading-timeline") in (info?.get("features") as? JsonArray).orEmpty()) {
    probe("reading-timeline-days", "reading-timeline/days?limit=3")
}
val today = LocalDate.now()
val year = today.get(IsoFields.WEEK_BASED_YEAR)
val week = today.get(IsoFields.WEEK_OF_WEEK_BASED_YEAR)
probe("session-timeline", "user-statistics/session-timeline?year=$year&week=$week")
failures.forEach { System.err.println(it) }
check(failures.isEmpty()) { "BookOrbit contract check failed" }
println(if (live) "Live check passed" else "Offline fixture replay passed")
