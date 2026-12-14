@file:Suppress("TooManyFunctions", "MagicNumber") // Small oracle cases; literal vectors are intentional.

package com.example.unifiedreader.data.kavita

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.network.LenientJson
import java.io.File
import java.lang.reflect.Modifier
import java.util.Base64
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Opt-in Kotlin oracle. No network, current time, random values, or handwritten expected outputs. */
class IosFixtureWriterTest {
    @Test fun dtos() = fixture("dtos", ::dtoCases)
    @Test fun progress() = fixture("progress", ::progressCases)
    @Test fun titles() = fixture("titles", ::titleCases)
    @Test fun session() = fixture("session", ::sessionCases)
    @Test fun requests() = fixture("requests", ::requestCases)
}

/*
 * {"functions":{"function":[{"name":"case","input":{...},"output":...}]}}
 * DTO inputs use `body`: the original server JSON STRING, decoded with production LenientJson.
 * Other input keys are receiver/argument names. Requests take a tagged DTO and output a JSON STRING.
 * Records have `type` plus all stored fields sorted by name; null fields are never omitted.
 * Enums: {"type":"EnumClass","name":"ENTRY"}; lists: arrays; maps: {"entries":[{"key","value"}]}.
 * Linked maps retain order; plain HashMaps sort by string key. Production exceptions: {"error":"SimpleName"}.
 * Only compute() is caught: fixture encoding failures must fail the test, not become oracle cases.
 * Journal history converters are file-private in KavitaJournalSyncSupport.kt; no reflective calls to logic.
 */
private class FixtureCases {
    val functions = linkedMapOf<String, MutableList<JsonElement>>()

    @Suppress("TooGenericExceptionCaught") // A throwing production case is part of the oracle contract.
    fun case(function: String, name: String, input: JsonObject, compute: () -> Any?) {
        val result = try {
            compute()
        } catch (exception: Exception) {
            obj("error" to exception.javaClass.simpleName)
        }
        val cases = functions.getOrPut(function) { mutableListOf() }
        check(cases.none { (it as JsonObject)["name"] == JsonPrimitive(name) }) { "Duplicate case: $function/$name" }
        cases += obj("name" to name, "input" to input, "output" to wire(result))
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

    inline fun <reified T> request(name: String, value: T) =
        case("${T::class.java.simpleName}.encode", name, obj("value" to value)) {
            LenientJson.encodeToString(value)
        }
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
    is JsonElement -> value
    is String -> JsonPrimitive(value)
    is Number -> {
        require(value.toDouble().isFinite()) { "Non-finite fixture number" }
        JsonPrimitive(value)
    }
    is Boolean -> JsonPrimitive(value)
    is Enum<*> -> obj("type" to value.declaringJavaClass.simpleName, "name" to value.name)
    is Map<*, *> -> mapWire(value)
    is Iterable<*> -> JsonArray(value.map(::wire))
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

/** Same stored-field convention as core:model, without kotlin-reflect or invoking computed getters. */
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

private const val BASE_URL = "https://books.example/kavita/"
private const val NOW = 1_775_729_730_123L
private const val SERIES_BODY = """{
    "id":12,"libraryId":5,"name":"Saga","format":1,"pages":180,"pagesRead":28,
    "created":"2026-04-09T10:15:30","lastChapterAddedUtc":"2026-04-10T13:15:30+03:00",
    "latestReadDate":"2026-04-10T10:15:30.1234567","coverImage":"ignored.jpg",
    "writers":[{"id":1,"name":"Brian K. Vaughan"}],"pencillers":[{"name":"Fiona Staples"}],
    "publishers":[{"name":"Image"}],"genres":[{"title":"Fantasy"}],
    "tags":[{"title":"Space Opera"}],"language":"en","unknownServerField":true
}"""
private const val CHAPTER_BODY = """{
    "id":21,"volumeId":7,"range":"1-2","number":"1","minNumber":1.0,"maxNumber":2.0,
    "title":" Opening Shot ","pages":28,"pagesRead":9,"lastReadingProgressUtc":"2026-04-07T06:00:00Z",
    "summary":"A family on the run.","releaseDate":"2012-03-14T00:00:00","isSpecial":false,
    "writers":[{"name":" Chapter Writer "}],"pencillers":[{"name":"Chapter Artist"}],
    "publishers":[{"name":" Image "}],"genres":[{"title":"fantasy"},{"title":"Adventure"}],
    "tags":[{"title":"space opera"},{"title":"Family"}],"language":"fr",
    "locations":[{"name":" Landfall "},{"name":"landfall"},{"name":"Wreath"}],"unknown":1
}"""

private fun seriesSample(): KavitaSeriesEntry = requireNotNull(
    LenientJson.decodeFromString<KavitaSeriesDto>(SERIES_BODY).toEntry(BASE_URL, "fixture-key"),
)

private fun itemSample(): ReadableItem = ReadableItem(
    id = "kavita:item:21", sourceType = SourceType.KAVITA, libraryId = "kavita:library:5",
    remoteId = "21", remoteFileId = "7", remoteFileType = "12", title = "Opening Shot",
    format = FormatType.CBZ, pageCount = 28,
)

private fun dtoCases(out: FixtureCases) {
    libraryCases(out)
    seriesCases(out)
    chapterCases(out)
    detailCases(out)
    fileFormatCases(out)
    metadataCases(out)
    nameCases(out)
    listCases(out)
}

private fun libraryCases(out: FixtureCases) {
    val bodies = listOf("{}", """{"id":null,"name":"Missing ID"}""", """{"id":5}""",
        """{"id":5,"name":" ","type":null}""") + (0..6).map { type ->
        """{"id":5,"name":"Comics","type":$type,"coverImage":"cover.jpg","unknown":true}"""
    }
    bodies.forEachIndexed { index, body ->
        out.decoded<KavitaLibraryDto>("KavitaLibraryDto.toDomain", "library-$index", body) { it.toDomain() }
    }
}

private fun seriesCases(out: FixtureCases) {
    val bodies = listOf(SERIES_BODY, "{}", """{"id":12,"format":1}""", """{"libraryId":5,"format":1}""",
        """{"id":12,"libraryId":5}""",
        """{"id":12,"libraryId":5,"format":1,"name":" ","pages":-1,"pagesRead":-2,
            "created":"invalid","lastChapterAddedUtc":"","latestReadDate":" "}""") + (0..5).map { format ->
        """{"id":12,"libraryId":5,"format":$format,"name":"Guide","pages":0,"pagesRead":0}"""
    }
    bodies.forEachIndexed { index, body ->
        val apiKey = listOf(null, "", " ", "fixture-key")[index % 4]
        out.decoded<KavitaSeriesDto>("KavitaSeriesDto.toEntry", "series-$index", body,
            obj("baseUrl" to BASE_URL, "apiKey" to apiKey)) { it.toEntry(BASE_URL, apiKey) }
    }
    listOf("{}", """{"seriesId":12}""",
        """{"seriesId":12,"libraryId":5,"chapterId":21,"volumeId":7,"count":2,"created":"2026-04-09T10:15:30"}""",
        """{"seriesId":12,"count":-1,"created":"invalid"}""",
    ).forEachIndexed { index, body ->
        out.decoded<KavitaGroupedSeriesDto>("KavitaGroupedSeriesDto.toUpdateEntry", "update-$index", body) {
            it.toUpdateEntry()
        }
    }
}

private fun chapterCases(out: FixtureCases) {
    val series = seriesSample()
    val bodies = listOf(CHAPTER_BODY, "{}", """{"id":21}""",
        """{"id":21,"pages":-5,"pagesRead":-2,"title":"Chapter -100000","range":" ","number":"3"}""",
        """{"id":21,"pages":0,"pagesRead":5,"releaseDate":"unknown","writers":[],"language":" "}""",
        """{"id":21,"pages":28,"pagesRead":28,"title":"Chapter 2","lastReadingProgressUtc":"bad"}""",
        """{"id":21,"pages":28,"pagesRead":90,"range":"2","summary":"","releaseDate":"2019"}""",
        """{"id":21,"pages":28,"pagesRead":0,"publishers":[{"name":" "}],"writers":[{}],"pencillers":null}""",
    )
    bodies.forEachIndexed { index, body ->
        val volume = if (index % 2 == 0) "2" else null
        val base = if (index % 2 == 0) BASE_URL else null
        out.decoded<KavitaChapterDto>("KavitaChapterDto.toCatalogEntry", "chapter-$index", body,
            obj("series" to series, "volumeName" to volume, "baseUrl" to base, "apiKey" to "fixture-key",
                "issueTitleOverride" to null, "formatOverride" to null)) {
            it.toCatalogEntry(series, volume, base, "fixture-key")
        }
    }
    listOf("Editorial title", "").forEachIndexed { index, title ->
        out.decoded<KavitaChapterDto>("KavitaChapterDto.toCatalogEntry", "override-$index", CHAPTER_BODY,
            obj("series" to series, "volumeName" to "Vol. 2", "baseUrl" to BASE_URL, "apiKey" to " ",
                "issueTitleOverride" to title, "formatOverride" to FormatType.PDF)) {
            it.toCatalogEntry(series, "Vol. 2", BASE_URL, " ", title, FormatType.PDF)
        }
    }
}

private const val DETAIL_BODY = """{
    "chapters":[{"id":21,"volumeId":7,"pages":28},{"id":22,"pages":30,"volumeTitle":" "},{"pages":1}],
    "specials":[{"id":21,"title":"Duplicate"},{"id":23,"volumeTitle":"Specials","isSpecial":true}],
    "storylineChapters":[{"id":22},{"id":24,"title":"Chapter -100000","volumeId":8}],
    "volumes":[{"id":7,"name":"Old name"},{"id":7,"name":"1","chapters":[
        {"id":21,"files":[{"fileName":"Saga 001.cbr"}]},{"id":25,"volumeId":7,"volumeTitle":"Own title"}]},
        {"id":8,"name":"Vol. 2"},{"name":"No ID","chapters":[{"id":26}]}]
}"""

private fun detailCases(out: FixtureCases) {
    val series = seriesSample()
    listOf("{}", """{"chapters":null,"volumes":[],"specials":[],"storylineChapters":null}""", DETAIL_BODY)
        .forEachIndexed { index, body ->
            out.decoded<KavitaSeriesDetailDto>("KavitaSeriesDetailDto.resolvedChapters", "detail-$index", body) {
                it.resolvedChapters()
            }
            out.catalogCase("detail-$index", body, series)
        }
    val supplements = linkedMapOf(
        "21" to """{"chapterTitle":"Supplemental title","seriesFormat":4}""",
        "22" to """{"title":"Saga 002.epub","pageDimensions":[{"fileName":"Saga 002.epub"}]}""",
        "26" to """{"seriesFormat":99}""",
    )
    out.catalogCase("supplemental", DETAIL_BODY, series, supplementalBodies = supplements)
    out.catalogCase("override-and-supplemental", DETAIL_BODY, series,
        linkedMapOf("21" to "Editorial title", "22" to "", "missing" to "Unused"), supplements)
    out.catalogCase("override-only", DETAIL_BODY, series, linkedMapOf("21" to "Override"))
    out.catalogCase("no-cover", DETAIL_BODY, series.copy(coverUrl = null))
    out.catalogCase("unrecognized-cover", DETAIL_BODY, series.copy(coverUrl = "https://books.example/cover.jpg"))
    out.catalogCase("cover-query-tail", DETAIL_BODY, series.copy(coverUrl = "$BASE_URL/api/Image/series-cover?apiKey=k&v=2"))
}

private fun FixtureCases.catalogCase(
    name: String,
    body: String,
    series: KavitaSeriesEntry,
    overrides: Map<String, String> = emptyMap(),
    supplementalBodies: Map<String, String> = emptyMap(),
) {
    decoded<KavitaSeriesDetailDto>("KavitaSeriesDetailDto.toCatalogEntries", name, body,
        obj("series" to series, "issueTitleOverridesByChapterId" to overrides,
            "supplementalChapterInfoBodiesByChapterId" to supplementalBodies)) { detail ->
        val supplemental = supplementalBodies.mapValues { LenientJson.decodeFromString<KavitaChapterInfoDto>(it.value) }
        detail.toCatalogEntries(series, overrides, supplemental)
    }
}

private fun fileFormatCases(out: FixtureCases) {
    val files = listOf(
        "[]", "null", """[{"format":1},{"fileName":"Saga 001.cbr"}]""",
        """[{"fileName":"Saga 001","filePath":"/comics/Saga 001.cbr","format":1}]""",
        """[{"extension":".pdf","fileName":"Saga.cbz","format":3}]""",
        """[{"extension":"epub"}]""", """[{"format":3}]""", """[{"format":4}]""",
        """[{"format":0}]""", """[{"format":1}]""", """[{"format":99}]""",
        """[{"fileName":"page.jpg"},{"format":4}]""",
        """[{"format":4},{"fileName":"Saga.CBR"}]""",
        """[{"fileName":"Saga.cbz"},{"fileName":"Saga.epub"}]""",
    )
    files.forEachIndexed { index, body ->
        out.catalogCase("files-$index", """{"chapters":[{"id":21,"title":"Issue 1","files":$body}]}""", seriesSample())
    }
    out.catalogCase("last-duplicate-format", """{
        "chapters":[{"id":21,"files":[{"fileName":"first.pdf"}]}],
        "specials":[{"id":21,"files":[{"fileName":"last.epub"}]}]
    }""", seriesSample())
}

private const val METADATA_BODY = """{
    "summary":" A long war. ","genres":[{"title":"fantasy"},{"title":"Mystery"},{"title":" MYSTERY "},{}],
    "tags":[{"title":"Space Opera"},{"title":"Family"}],"writers":[{"name":"Brian K. Vaughan"},{"name":"Guest"}],
    "pencillers":[{"name":"Fiona Staples"},{"name":"Guest Artist"}],"publishers":[{"name":"image"},{"name":"Other"}],
    "language":" fr ","genresLocked":true
}"""

private fun metadataCases(out: FixtureCases) {
    val series = seriesSample()
    listOf("{}", METADATA_BODY, """{"summary":" ","genres":null,"tags":[],"language":null}""")
        .forEachIndexed { index, body ->
            out.decoded<KavitaSeriesMetadataDto>("KavitaSeriesMetadataDto.toMetadata", "metadata-$index", body) {
                it.toMetadata()
            }
            out.decoded<KavitaSeriesMetadataDto>("KavitaSeriesEntry.withMetadata", "metadata-$index", body,
                obj("series" to series)) { series.withMetadata(it.toMetadata()) }
        }
    val samples = listOf(emptyList<String>() to emptyList(), listOf("Fantasy") to emptyList(),
        emptyList<String>() to listOf("Fantasy"),
        listOf("Fantasy", "FANTASY", " Space ") to listOf("fantasy", "Mystery", "Space", "MYSTERY"))
    samples.forEachIndexed { index, (first, second) ->
        out.case("plusDistinct", "lists-$index", obj("receiver" to first, "other" to second)) { first.plusDistinct(second) }
    }
}

private fun nameCases(out: FixtureCases) {
    val people = listOf("null", "[]", """[{"name":" Brian K. Vaughan "},{"name":"brian k. vaughan"},
        {"name":"Fiona Staples"},{"name":""},{"name":" "},{"name":null},{"id":9}]""")
    people.forEachIndexed { index, body ->
        out.decoded<List<KavitaPersonDto>?>("List<KavitaPersonDto>.toPersonNames", "people-$index", body) {
            it.toPersonNames()
        }
        out.decoded<List<KavitaPersonDto>?>("List<KavitaPersonDto>.toPublisherNames", "people-$index", body) {
            it.toPublisherNames()
        }
    }
    val tags = listOf("null", "[]", """[{"title":" Fantasy "},{"title":"FANTASY"},{"title":"Science Fiction"},
        {"title":""},{"title":" "},{"title":null},{}]""")
    tags.forEachIndexed { index, body ->
        out.decoded<List<KavitaGenreTagDto>?>("List<KavitaGenreTagDto>.toFacetNames", "genres-$index", body) {
            it.toFacetNames()
        }
        out.decoded<List<KavitaTagDto>?>("List<KavitaTagDto>.toTagNames", "tags-$index", body) { it.toTagNames() }
    }
    listOf(null, "", " \t", " en ", "en,fr").forEachIndexed { index, value ->
        out.case("String.toFacetNames", "language-$index", obj("receiver" to value)) { value.toFacetNames() }
    }
}

private fun listCases(out: FixtureCases) {
    val collections = listOf("{}", """{"id":5}""",
        """{"id":5,"title":" ","owner":" ","itemCount":-3,"summary":null,"promoted":null}""",
        """{"id":5,"title":"Space operas","summary":"Big ships","promoted":true,
            "coverImageLocked":true,"itemCount":3,"owner":"reader","source":0,"coverImage":"x"}""") +
        listOf("null", "1", "2", "\"Kavita\"", "\"kAvItA\"", "\"AniList\"", "\"0\"").map { source ->
            """{"id":5,"source":$source}"""
        }
    collections.forEachIndexed { index, body ->
        out.decoded<KavitaUserCollectionDto>("KavitaUserCollectionDto.toCollection", "collection-$index", body) {
            it.toCollection()
        }
    }
    listOf("{}", """{"id":4}""",
        """{"id":4,"title":"Eclipse War","itemCount":22,"promoted":true,"ownerUserName":"admin",
            "startingYear":2019,"endingYear":2020,"unknown":true}""",
        """{"id":4,"title":" ","itemCount":-2,"ownerUserName":" ","startingYear":0,"endingYear":-1}""",
        """{"id":4,"title":null,"promoted":null,"ownerUserName":null,"startingYear":null,"endingYear":null}""",
    ).forEachIndexed { index, body ->
        out.decoded<KavitaReadingListInfoDto>("KavitaReadingListInfoDto.toReadingList", "list-$index", body) { it.toReadingList() }
    }
}

private fun progressCases(out: FixtureCases) {
    val pages = listOf(null, -1, 0, 1, 9, 28, 90)
    pages.forEachIndexed { index, page ->
        val body = """{"chapterId":21,"pageNum":$page,"lastModifiedUtc":"2026-04-07T06:00:00.1234567Z"}"""
        readingProgressCase(out, "page-$index", body, 28)
    }
    listOf(null, -1, 0, 1).forEachIndexed { index, count ->
        readingProgressCase(out, "count-$index", """{"pageNum":5,"lastModifiedUtc":"invalid"}""", count)
    }
    readingProgressCase(out, "missing-page", "{}", 28)
    readingProgressCase(out, "no-date", """{"pageNum":1}""", 28)
    updatePageCases(out)
    updateIdentityCases(out)
}

private fun readingProgressCase(out: FixtureCases, name: String, body: String, pageCount: Int?) {
    out.decoded<KavitaProgressDto>("KavitaProgressDto.toReadingProgress", name, body,
        obj("itemId" to "kavita:item:21", "pageCount" to pageCount)) {
        it.toReadingProgress("kavita:item:21", pageCount)
    }
}

private fun updatePageCases(out: FixtureCases) {
    val item = itemSample()
    listOf(-1, 0, 9, 27, 28, 90).forEach { page ->
        listOf(false, true).forEach { finished ->
            out.progressUpdateCase("page-$page-finished-$finished", "{}", item, page, finished)
        }
    }
    listOf<Int?>(null, 0, -1).forEachIndexed { index, count ->
        listOf(false, true).forEach { finished ->
            out.progressUpdateCase("unknown-count-$index-finished-$finished", "{}", item.copy(pageCount = count), 9, finished)
        }
    }
    listOf("""{"pages":0}""", """{"pages":-1}""", """{"pages":40}""",
        """{"volumeId":70,"seriesId":120,"libraryId":50,"pages":1}""",
    ).forEachIndexed { index, body ->
        listOf(false, true).forEach { finished ->
            out.progressUpdateCase("info-count-$index-finished-$finished", body, item, 90, finished)
        }
    }
}

private fun updateIdentityCases(out: FixtureCases) {
    val item = itemSample()
    val invalidItems = listOf(
        item.copy(remoteId = null), item.copy(remoteId = "chapter"), item.copy(remoteId = "2147483648"),
        item.copy(remoteFileId = null), item.copy(remoteFileId = "volume"),
        item.copy(remoteFileType = null), item.copy(remoteFileType = "series"),
        item.copy(libraryId = "5"), item.copy(libraryId = "kavita:library:bad"),
    )
    invalidItems.forEachIndexed { index, invalid ->
        out.progressUpdateCase("invalid-id-$index", "{}", invalid, 9, false)
    }
    val incomplete = item.copy(remoteFileId = null, remoteFileType = null, libraryId = "missing")
    out.progressUpdateCase("info-supplies-identities",
        """{"volumeId":7,"seriesId":12,"libraryId":5}""", incomplete, 9, false)
}

private fun FixtureCases.progressUpdateCase(
    name: String,
    body: String,
    item: ReadableItem,
    page: Int,
    finished: Boolean,
) {
    val input = obj("item" to item, "page" to page, "isFinished" to finished, "updatedAtEpochMillis" to NOW)
    decoded<KavitaChapterInfoDto>("KavitaChapterInfoDto.toProgressUpdate", name, body, input) {
        it.toProgressUpdate(item, page, finished, NOW)
    }
    case("ReadableItem.toKavitaProgressUpdate", name, input) { item.toKavitaProgressUpdate(page, finished, NOW) }
}

private fun titleCases(out: FixtureCases) {
    preferredTitleCases(out)
    fallbackTitleCases(out)
    resolvedFormatCases(out)
    listOf("-100000", "-1", "-0", "0", "1.5", "9999", "10000", "10000.01", "100000",
        "Special 1", "", " 12 ", "1-2", "1e5", "NaN", "Infinity").forEachIndexed { index, token ->
        out.case("isValidKavitaChapterToken", "token-$index", obj("token" to token)) { isValidKavitaChapterToken(token) }
    }
}

private fun preferredTitleCases(out: FixtureCases) {
    val samples = listOf(
        null to null, "" to "", " \t" to " ", " Opening Shot " to "2", null to "2", null to "Vol. 2",
        null to "volume 2", null to "VOLUME 2", "Chapter -100000" to "2", "Chapter -1" to null,
        "CHAPTER 10001" to "Vol. 2", "Chapter 10000" to "2", "Chapter 0" to null,
        "Chapter 1.5" to null, "Chapter -0" to null, "Chapter 1-2" to null, "Chapter -1 extra" to null,
    )
    samples.forEachIndexed { index, (title, volume) ->
        out.case("preferredKavitaIssueTitle", "title-$index", obj("explicitTitle" to title, "volumeName" to volume)) {
            preferredKavitaIssueTitle(title, volume)
        }
        val body = obj("title" to title, "range" to "42", "number" to "42").toString()
        out.decoded<KavitaChapterDto>("KavitaChapterDto.preferredIssueTitle", "title-$index", body,
            obj("volumeName" to volume)) { it.preferredIssueTitle(volume) }
    }
}

private fun fallbackTitleCases(out: FixtureCases) {
    val bodies = listOf(
        "{}", """{"chapterTitle":" Romance Dawn ","title":"One Piece v02.cbz"}""",
        """{"chapterTitle":"Chapter -100000","title":"Saga 001.CBR"}""",
        """{"title":"/comics/Saga 001.cbz"}""", """{"title":"C:\\Comics\\Saga 001.cbz"}""",
        """{"title":"Plain metadata title"}""", """{"title":"Chapter -1"}""",
        """{"title":" ","pageDimensions":[{"fileName":"001.jpg"},{"fileName":"Saga 001.epub"}]}""",
        """{"pageDimensions":[{"fileName":"001.jpg"},{}]}""",
        """{"pageDimensions":[{"fileName":".cbz"},{"fileName":"Saga.pdf"},{"fileName":"Other.cbr"}]}""",
    )
    bodies.forEachIndexed { index, body ->
        listOf(null, "2").forEach { volume ->
            out.decoded<KavitaChapterInfoDto>("KavitaChapterInfoDto.preferredKavitaIssueTitleFallback",
                "info-$index-volume-$volume", body, obj("volumeName" to volume)) {
                it.preferredKavitaIssueTitleFallback(volume)
            }
        }
    }
    listOf("cbz", "cbr", "cb7", "cbt", "zip", "rar", "7z", "pdf", "epub").forEach { extension ->
        val body = """{"pageDimensions":[{"fileName":"Saga.$extension"}]}"""
        out.decoded<KavitaChapterInfoDto>("KavitaChapterInfoDto.preferredKavitaIssueTitleFallback",
            "archive-$extension", body, obj("volumeName" to null)) { it.preferredKavitaIssueTitleFallback(null) }
    }
}

private fun resolvedFormatCases(out: FixtureCases) {
    val bodies = listOf("{}", """{"seriesFormat":null,"pageDimensions":null}""",
        """{"seriesFormat":1,"pageDimensions":[{"fileName":"001.jpg"},{"fileName":"Saga.CBR"}]}""",
        """{"seriesFormat":3,"pageDimensions":[{"fileName":"Saga.pdf"},{"fileName":"Other.epub"}]}""",
        """{"pageDimensions":[{}, {"fileName":"No extension"}]}""") + (0..5).map { format ->
        """{"seriesFormat":$format}"""
    }
    bodies.forEachIndexed { index, body ->
        listOf(null, FormatType.CBR).forEach { fallback ->
            out.decoded<KavitaChapterInfoDto>("KavitaChapterInfoDto.resolvedFormat", "format-$index-fallback-$fallback",
                body, obj("fallback" to fallback)) { it.resolvedFormat(fallback) }
        }
    }
}

private fun sessionCases(out: FixtureCases) {
    val bodies = listOf(
        "{}", """{"token":null}""", """{"token":""}""", """{"token":" \t"}""",
        """{"id":1,"username":"reader","token":"access","refreshToken":"refresh","apiKey":"key","roles":["Reader"]}""",
        """{"token":" access ","refreshToken":" ","apiKey":""}""", """{"token":"access"}""",
        """{"token":"access","refreshToken":null,"apiKey":null}""",
    )
    bodies.forEachIndexed { index, body ->
        out.decoded<KavitaUserDto>("KavitaUserDto.toSession", "user-$index", body) { it.toSession() }
        val apiKey = listOf(null, "", " ", "fixture-key")[index % 4]
        out.decoded<KavitaTokenRequestDto>("KavitaTokenRequestDto.toSession", "refresh-$index", body,
            obj("apiKey" to apiKey)) { it.toSession(apiKey) }
    }
    renewalCases(out)
}

private fun jwt(claims: String): String {
    val encoder = Base64.getUrlEncoder().withoutPadding()
    return listOf("""{"alg":"HS512","typ":"JWT"}""", claims)
        .joinToString(".") { encoder.encodeToString(it.toByteArray(Charsets.UTF_8)) } + ".fixture-signature"
}

private fun renewalCases(out: FixtureCases) {
    // Fixed seconds, including an odd lifetime and the nbf fallback. Boundary is test input, not an expected result.
    val claimsAndBoundaries = listOf(
        """{"iat":1775000000,"exp":1775864000}""" to 1_775_432_000L,
        """{"exp":1775864000}""" to 1_775_777_600L,
        """{"nbf":1775000000,"exp":1775864000}""" to 1_775_432_000L,
        """{"iat":1775864000,"exp":1775864000}""" to 1_775_777_600L,
        """{"iat":1775865000,"exp":1775864000}""" to 1_775_777_600L,
        """{"iat":1775000000,"nbf":1775100000,"exp":1775000005}""" to 1_775_000_002L,
        """{"iat":null,"nbf":1775000000,"exp":1775864000}""" to 1_775_777_600L,
        """{"iat":"1775000000","exp":"1775864000"}""" to 1_775_432_000L,
    )
    claimsAndBoundaries.forEachIndexed { index, (claims, boundary) ->
        listOf(-1L, 0L, 1_000L).forEach { offset ->
            renewalCase(out, "claims-$index-offset-$offset", jwt(claims), boundary * 1_000L + offset)
        }
    }
    listOf("not-a-jwt", "a.%%%.c", "a..c", jwt("{}"), jwt("not json"), jwt("[]"),
        jwt("""{"exp":"invalid"}"""), jwt("""{"exp":null}"""), jwt("""{"exp":{}}"""),
    ).forEachIndexed { index, token -> renewalCase(out, "unreadable-$index", token, NOW) }
    renewalCase(out, "expired", jwt("""{"iat":1775000000,"exp":1775000005}"""), NOW)
}

private fun renewalCase(out: FixtureCases, name: String, token: String, now: Long) {
    out.case("kavitaAccessTokenWantsRenewal", name, obj("accessToken" to token, "nowEpochMillis" to now)) {
        kavitaAccessTokenWantsRenewal(token, now)
    }
}

private fun requestCases(out: FixtureCases) {
    out.request("credentials", KavitaLoginRequestDto(username = "reader", password = "test-password"))
    out.request("escaped", KavitaLoginRequestDto(username = "Читатель", password = "quote\" slash\\ line\n"))
    out.request("defaults", KavitaLoginRequestDto())
    out.request("api-key-field", KavitaLoginRequestDto(apiKey = "fixture-key"))
    out.request("tokens", KavitaTokenRequestDto(token = "access", refreshToken = "refresh"))
    out.request("refresh-only", KavitaTokenRequestDto(refreshToken = "refresh"))
    out.request("defaults", KavitaTokenRequestDto())
    listOf(0f, 3.5f, 5f).forEach { rating -> out.request("rating-$rating", KavitaUpdateRatingDto(12, 21, rating)) }
    listOf(null, "", "Strong chapter.\n\"Great\" & <bold> — Хорошо").forEachIndexed { index, body ->
        out.request("review-$index", KavitaUpdateUserReviewDto(12, 21, body))
    }
    out.request("progress", KavitaProgressDto(volumeId = 7, chapterId = 21, pageNum = 28, seriesId = 12,
        libraryId = 5, lastModifiedUtc = "2026-04-09T10:15:30.123Z"))
    collectionRequestCases(out)
    readingListRequestCases(out)
    filterRequestCases(out)
}

private fun collectionRequestCases(out: FixtureCases) {
    val blank = KavitaCollectionUpdateDto(5, "Space operas", "", coverImageLocked = false, promoted = false)
    val full = KavitaCollectionUpdateDto(5, "Space operas", "Big ships\nSecond line", coverImageLocked = true, promoted = true)
    out.request("empty-summary-and-false", blank)
    out.request("full", full)
    out.request("remove-series", KavitaCollectionSeriesUpdateDto(full, listOf(7, 9)))
    out.request("empty-series", KavitaCollectionSeriesUpdateDto(blank, emptyList()))
    out.request("want-to-read", KavitaWantToReadRequestDto(listOf(7, 9)))
}

private fun readingListRequestCases(out: FixtureCases) {
    out.request("create", KavitaCreateReadingListDto("Eclipse War"))
    out.request("rename-full", KavitaUpdateReadingListDto(4, "Eclipse War", "Story arc", promoted = true,
        coverImageLocked = true, startingMonth = 1, startingYear = 2019, endingMonth = 12, endingYear = 2020,
        tags = listOf("Events", "Sci-Fi")))
    out.request("rename-empty", KavitaUpdateReadingListDto(4, "New title", "", promoted = false,
        coverImageLocked = false, startingMonth = 0, startingYear = 0, endingMonth = 0, endingYear = 0, tags = emptyList()))
    out.request("add-chapter", KavitaReadingListChapterDto(4, 21, 0))
    out.request("move", KavitaReadingListPositionDto(4, 31, 5, 0))
    out.request("remove", KavitaReadingListPositionDto(4, 31, 0, 0))
}

private fun filterRequestCases(out: FixtureCases) {
    out.request("all-series", KavitaFilterV2Dto())
    out.request("empty-statements", KavitaFilterV2Dto(statements = emptyList(), combination = 0, limitTo = 0))
    out.request("full", KavitaFilterV2Dto(id = 7, name = "Comics", statements = listOf(
        KavitaFilterStatementDto(comparison = 0, field = 1, value = "5"),
        KavitaFilterStatementDto(comparison = 1, field = 2, value = "Saga"),
    ), combination = 1, sortOptions = KavitaSortOptionsDto(sortField = 0, isAscending = false), limitTo = 50))
    out.request("nested-defaults", KavitaFilterV2Dto(statements = listOf(KavitaFilterStatementDto()),
        sortOptions = KavitaSortOptionsDto()))
}
