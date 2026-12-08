@file:Suppress("TooManyFunctions", "MagicNumber") // Small oracle cases; literal vectors are intentional.

package com.example.unifiedreader.data.grimmory

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ListRule
import com.example.unifiedreader.core.model.ListRuleField
import com.example.unifiedreader.core.model.ListRuleGroup
import com.example.unifiedreader.core.model.ListRuleOperator
import com.example.unifiedreader.core.model.ListRuleTimeUnit
import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.operators
import com.example.unifiedreader.core.network.LenientJson
import com.example.unifiedreader.journal.ItemJournalEntry
import java.io.File
import java.lang.reflect.Modifier
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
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
    @Test fun rules() = fixture("rules", ::ruleCases)
    @Test fun journal() = fixture("journal", ::journalCases)
    @Test fun requests() = fixture("requests", ::requestCases)
}

/*
 * {"functions":{"function":[{"name":"case","input":{...},"output":...}]}}
 * DTO inputs use `body`: the original server JSON STRING, decoded with production LenientJson (login objects use default Json).
 * Other input keys are receiver/argument names. Requests take a tagged DTO and output a JSON STRING.
 * Records have `type` plus all stored fields sorted by name; null fields are never omitted.
 * Enums: {"type":"EnumClass","name":"ENTRY"}; lists: arrays; maps: {"entries":[{"key","value"}]}.
 * Linked maps retain order; plain HashMaps sort by string key. Production exceptions: {"error":"SimpleName"}.
 * Only compute() is caught: fixture encoding failures must fail the test, not become oracle cases.
 * Case totals: dtos 174, progress 136, rules 268, requests 38, journal 57 (673 total).
 * Journal history converters are file-private in GrimmoryJournalSyncSupport.kt; no reflective calls to logic.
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

private const val BASE_URL = "https://books.example/grimmory/"
private const val READ_AT = "2026-04-02T12:00:00Z"
private const val FINISHED_AT = "2026-04-03T12:00:00Z"
private const val READ_EPOCH = 1_775_131_200_000L
private const val BOOK_BODY = """{
    "id":12,"libraryId":4,"libraryName":"Books","title":"Fallback title",
    "primaryFile":{"id":99,"bookId":12,"fileName":"The Left Hand of Darkness.epub","bookType":"EPUB","extension":"epub"},
    "addedOn":"2026-04-01T12:30:00Z","lastReadTime":"2026-04-02T12:00:00Z","personalRating":8,"readStatus":"READING",
    "metadata":{"title":"The Left Hand of Darkness","subtitle":"A novel","description":"Winter on Gethen.\nA journey.",
        "seriesName":" Hainish Cycle ","seriesNumber":4.0,"pageCount":304,
        "authors":[" "," Ursula K. Le Guin ","ursula k. le guin","Guest"],"publisher":" Ace ",
        "categories":["Fallback category"],"genres":[" Science Fiction ","science fiction","Classics"," "],
        "tags":[" Winter ","winter","Politics"],"moods":["Reflective"," ","reflective","Tense"],"language":" en ",
        "coverUpdatedOn":"2026-03-29T20:37:32Z","publishedDate":"1969-03-01","thumbnailUrl":"https://provider.example/x"},
    "epubProgress":{"cfi":"epubcfi(/6/12!/4/2/10)","href":"OEBPS/Text/Chapter 3.xhtml","percentage":39.0},
    "unknownServerField":true
}"""

private fun sampleItem(format: FormatType = FormatType.EPUB): ReadableItem = ReadableItem(
    id = "grimmory:item:12", sourceType = SourceType.GRIMMORY, libraryId = "grimmory:library:4",
    remoteId = "12", remoteFileId = "99", remoteFileType = format.name,
    title = "The Left Hand of Darkness", format = format, pageCount = 304,
)

private fun dtoCases(out: FixtureCases) {
    loginCases(out)
    errorAndLibraryCases(out)
    bookCases(out)
    shelfCases(out)
    coverCases(out)
}

private fun loginCases(out: FixtureCases) {
    val bodies = listOf(
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":"false","unknown":1}""",
        """{"access_token":"access","refresh_token":"refresh","isDefaultPassword":true}""",
        """{"token":"access","refreshToken":"refresh"}""",
        """{"accessToken":"first","access_token":"second","token":"third","refreshToken":"first","refresh_token":"second"}""",
        """{"accessToken":" ","access_token":"access","refreshToken":"","refresh_token":"refresh"}""",
        "{}", """{"accessToken":"access"}""", """{"refreshToken":"refresh"}""",
        """{"accessToken":"","refreshToken":"refresh"}""",
        """{"accessToken":null,"refreshToken":null}""",
        """{"accessToken":123,"refreshToken":false,"isDefaultPassword":1}""",
        """{"accessToken":{},"refreshToken":"refresh"}""",
        """{"accessToken":"access","refreshToken":[]}""",
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":{}}""",
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":null}""",
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":"TRUE"}""",
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":" true "}""",
        """{accessToken:access,refreshToken:refresh}""", "[]", "{",
    )
    bodies.forEachIndexed { index, body ->
        out.case("JsonObject.toLoginSession", "login-$index", obj("body" to body)) {
            Json.decodeFromString<JsonObject>(body).toLoginSession()
        }
    }
    listOf(
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":"true","extra":1}""",
        """{"accessToken":" access ","refreshToken":" refresh ","isDefaultPassword":"TRUE"}""",
        """{"accessToken":"access","refreshToken":"refresh"}""",
        "{}", """{"accessToken":" ","refreshToken":"refresh"}""",
        """{"accessToken":"access","refreshToken":""}""",
        """{"accessToken":null,"refreshToken":"refresh"}""",
        """{"accessToken":"access","refreshToken":"refresh","isDefaultPassword":false}""",
    ).forEachIndexed { index, body ->
        out.decoded<GrimmoryLoginResponseDto>("GrimmoryLoginResponseDto.toSession", "session-$index", body) { it.toSession() }
    }
}

private fun errorAndLibraryCases(out: FixtureCases) {
    listOf(
        "{}", """{"message":"Invalid credentials","detail":"Details","error":"Unauthorized","path":"/auth"}""",
        """{"message":" ","detail":"Token expired","error":"Unauthorized"}""",
        """{"message":null,"detail":"","error":"Unauthorized"}""",
        """{"message":"","detail":" ","error":null}""",
        """{"message":" Keep whitespace ","unknown":true}""", "{", "[]",
    ).forEachIndexed { index, body ->
        out.decoded<GrimmoryApiErrorDto>("GrimmoryApiErrorDto.toUserMessage", "error-$index", body,
            obj("statusDescription" to "Bad Request")) { it.toUserMessage("Bad Request") }
    }
    listOf(
        "{}", """{"id":null,"name":"Books"}""", """{"id":4}""", """{"id":4,"name":null}""",
        """{"id":4,"name":" "}""", """{"id":4,"name":" Books ","unknown":true}""",
        """{"id":9223372036854775807,"name":"Archive"}""",
    ).forEachIndexed { index, body ->
        out.decoded<GrimmoryLibraryDto>("GrimmoryLibraryDto.toDomain", "library-$index", body) { it.toDomain() }
    }
}

private fun bookCases(out: FixtureCases) {
    val bodies = listOf(
        BOOK_BODY, "{}", """{"id":12}""", """{"libraryId":4,"primaryFile":{"bookType":"EPUB"}}""",
        """{"id":12,"libraryId":4,"primaryFile":null}""",
        """{"id":12,"libraryId":4,"primaryFile":{}}""",
        """{"id":12,"libraryId":4,"primaryFile":{"bookType":"EPUB"}}""",
        """{"id":12,"libraryId":4,"primaryFile":{"bookType":"PDF"},"metadata":{}}""",
        """{"id":12,"libraryId":4,"title":" Top title ","primaryFile":{"bookType":"EPUB"},"metadata":{"title":" "}}""",
        """{"id":12,"libraryId":4,"title":" ","primaryFile":{"fileName":"File title.pdf"},"metadata":null}""",
        """{"id":12,"libraryId":4,"title":"","primaryFile":{"bookType":"EPUB","fileName":" "}}""",
        """{"id":12,"libraryId":4,"primaryFile":{"bookType":"EPUB"},"addedOn":"invalid","metadata":{
            "authors":[],"genres":[],"categories":[" Classics ","classics"," "],"tags":null,"moods":[],
            "seriesName":" ","publisher":" ","language":" ","pageCount":0,"publishedDate":"1969"}}""",
        """{"id":12,"libraryId":4,"primaryFile":{"bookType":"PDF"},"metadata":{
            "authors":null,"genres":[" "],"categories":["History"],"pageCount":-1,"publishedDate":"unknown"}}""",
        """{"id":12,"libraryId":4,"primaryFile":{"bookType":"EPUB"},"date_finished":"2026-04-03T12:00:00Z"}""",
        """{"id":12,"libraryId":4,"primaryFile":{"bookType":"EPUB"},"dateFinished":"bad",
            "date_finished":"2026-04-03T12:00:00Z","personalRating":0,"readStatus":"READ"}""",
    ) + bookFileBodies()
    bodies.forEachIndexed { index, body ->
        out.decoded<GrimmoryBookDto>("GrimmoryBookDto.toDomain", "book-$index", body, obj("baseUrl" to BASE_URL)) {
            it.toDomain(BASE_URL)
        }
        listOf(true, false).forEach { included ->
            out.decoded<GrimmoryBookDto>("GrimmoryBookDto.toCatalogEntry", "book-$index-progress-$included", body,
                obj("baseUrl" to BASE_URL, "progressStateIncluded" to included)) { it.toCatalogEntry(BASE_URL, included) }
        }
    }
}

private fun bookFileBodies(): List<String> {
    val files = listOf(
        """{"bookType":"EPUB","extension":"pdf","fileName":"Book.cbz"}""",
        """{"bookType":"PDF"}""", """{"bookType":"CBZ"}""", """{"bookType":"CBR"}""",
        """{"bookType":"CBX","extension":"cbz"}""", """{"bookType":"CBX","extension":"cbr"}""",
        """{"bookType":"CBX"}""", """{"bookType":"MOBI","extension":"mobi"}""",
        """{"bookType":" epub "}""", """{"bookType":"ZIP"}""", """{"bookType":"RAR"}""",
        """{"bookType":" ","extension":".PDF"}""", """{"bookType":null,"extension":"epub"}""",
        """{"bookType":"CBX","extension":"zip"}""", """{"extension":"rar"}""",
        """{"fileName":"Library/Book.EPUB"}""", """{"fileName":"Book.pdf"}""",
        """{"fileName":"Issue.cbz"}""", """{"fileName":"Issue.CBR"}""",
        """{"fileName":"Book"}""", """{"extension":"unknown","fileName":"Book.pdf"}""",
        """{"id":null,"bookType":"EPUB","extension":null,"fileName":null}""",
    )
    return files.map { file -> """{"id":12,"libraryId":4,"primaryFile":$file}""" }
}

private fun shelfCases(out: FixtureCases) {
    listOf(
        "{}", """{"id":9}""", """{"id":null,"name":"Missing ID"}""",
        """{"id":9,"name":" ","filterJson":null,"isPublic":null}""",
        """{"id":9,"name":"Classics","icon":"book","iconType":"LUCIDE","filterJson":"{}","isPublic":true,"extra":1}""",
        """{"id":9,"filterJson":{"type":"group","join":"and","rules":[]},"isPublic":false}""",
        """{"id":9,"filterJson":[{"field":"tags"}]}""",
        """{"id":9,"filterJson":42}""", """{"id":9,"filterJson":false}""",
    ).forEachIndexed { index, body ->
        out.decoded<GrimmoryMagicShelfResponseDto>("GrimmoryMagicShelfResponseDto.toMagicShelf", "magic-$index", body) {
            it.toMagicShelf()
        }
    }
    listOf(
        "{}", """{"id":3}""", """{"id":3,"name":" ","sort":{"field":" "},"bookCount":null}""",
        """{"id":3,"name":"Book club","icon":"book","iconType":"LUCIDE","sort":{"field":"title","direction":"ASC"},
            "userId":1,"publicShelf":true,"bookCount":5,"extra":1}""",
        """{"id":3,"name":null,"sort":null,"userId":null,"publicShelf":null,"bookCount":0}""",
    ).forEachIndexed { index, body ->
        out.decoded<GrimmoryShelfDto>("GrimmoryShelfDto.toShelf", "shelf-$index", body) { it.toShelf() }
    }
}

private fun coverCases(out: FixtureCases) {
    listOf(null, "", "bad", "2026-03-29T20:37:32Z", "2026-03-29T23:37:32+03:00", "2026-03-29T20:37:32.123")
        .forEachIndexed { index, date ->
            val base = if (index % 2 == 0) BASE_URL else "$BASE_URL//"
            out.case("grimmoryBookCoverUrl", "cover-$index",
                obj("baseUrl" to base, "bookId" to "12", "coverUpdatedOn" to date)) { grimmoryBookCoverUrl(base, "12", date) }
        }
}

private fun progressCases(out: FixtureCases) {
    epubReadingCases(out)
    pageReadingCases(out)
    finishedReadingCases(out)
    hrefCases(out)
    epubUpdateCases(out)
    genericUpdateCases(out)
}

private fun FixtureCases.readingCase(name: String, format: FormatType, fields: String) {
    val item = sampleItem(format)
    val body = """{"id":12,"libraryId":4,"primaryFile":{"bookType":"${format.name}"},$fields}"""
    decoded<GrimmoryBookDto>("GrimmoryBookDto.toReadingProgress", name, body, obj("item" to item)) {
        it.toReadingProgress(item)
    }
}

private fun epubReadingCases(out: FixtureCases) {
    val locator = """{"href":"OEBPS\/text\/ch3.xhtml","type":"application\/xhtml+xml","locations":{"progression":0.4}}"""
    val progresses = listOf(
        "null", "{}", """{"cfi":"0","percentage":0}""", """{"cfi":" ","percentage":null}""",
        """{"percentage":1}""", """{"percentage":46.9}""", """{"percentage":-20}""", """{"percentage":120}""",
        """{"cfi":" epubcfi(/6/12!/4/2) "}""", """{"cfi":"epubcfi(/6/12)","percentage":-20}""",
        """{"cfi":"epubcfi(/6/12)","href":"OEBPS/Text/Глава 3.xhtml#ch3","percentage":39}""",
        """{"href":"OEBPS/text/ch3.xhtml","percentage":46.9,"contentSourceProgressPercent":40}""",
        """{"cfi":"0","href":"ch3.xhtml","percentage":0,"contentSourceProgressPercent":40}""",
        """{"cfi":"epubcfi(/6/12)","href":"ch3.xhtml","contentSourceProgressPercent":-5}""",
        """{"href":"ch3.xhtml","percentage":120,"contentSourceProgressPercent":150}""",
        """{"cfi":${JsonPrimitive(locator)},"href":"ignored.xhtml","percentage":46.9}""",
        """{"cfi":"{broken","percentage":25}""",
        """{"cfi":"{\"href\":12,\"type\":\"text\"}","href":"ch3.xhtml","percentage":25}""",
        """{"cfi":"epubcfi(/6/12)","href":" ","percentage":100,"ttsPositionCfi":"ignored"}""",
        """{"cfi":"{\"href\":{},\"type\":[]}","percentage":25}""",
    )
    progresses.forEachIndexed { index, progress ->
        val date = if (index % 2 == 0) READ_AT else "bad"
        out.readingCase("epub-$index", FormatType.EPUB, """"epubProgress":$progress,"lastReadTime":"$date"""")
    }
}

private fun pageReadingCases(out: FixtureCases) {
    val progresses = listOf(
        "null", "{}", """{"page":null,"percentage":25}""", """{"page":5,"percentage":50}""",
        """{"page":0,"percentage":0}""", """{"page":-4,"percentage":-20}""",
        """{"page":400,"percentage":120}""", """{"page":1}""", """{"percentage":0}""",
        """{"page":null,"percentage":null}""",
    )
    listOf(FormatType.PDF, FormatType.CBZ, FormatType.CBR).forEach { format ->
        val key = if (format == FormatType.PDF) "pdfProgress" else "cbxProgress"
        progresses.forEachIndexed { index, progress ->
            out.readingCase("${format.name}-$index", format, """"$key":$progress,"lastReadTime":"$READ_AT"""")
        }
    }
}

private fun finishedReadingCases(out: FixtureCases) {
    listOf(null, "", " ", "READ", " read ", "UNREAD", "READING", "RE_READING", "FINISHED", "PAUSED")
        .forEachIndexed { index, status ->
            listOf("null", """{"percentage":30}""").forEachIndexed { placeIndex, progress ->
                out.readingCase("finish-$index-place-$placeIndex", FormatType.EPUB,
                    """"readStatus":${wire(status)},"dateFinished":"$FINISHED_AT","lastReadTime":"$READ_AT",
                        "epubProgress":$progress""")
            }
        }
    listOf(
        """"date_finished":"$FINISHED_AT","pdfProgress":{"page":2,"percentage":10}""",
        """"dateFinished":"bad","date_finished":"$FINISHED_AT","pdfProgress":{"page":2}""",
        """"dateFinished":null,"date_finished":"$FINISHED_AT","readStatus":"READ"""",
        """"dateFinished":"$FINISHED_AT","readStatus":"READING","pdfProgress":{"page":2}""",
        """"readStatus":"READ"""", """"readStatus":"UNREAD"""",
    ).forEachIndexed { index, fields -> out.readingCase("finish-pdf-$index", FormatType.PDF, fields) }
}

private fun hrefCases(out: FixtureCases) {
    listOf(
        "", "OEBPS/Text/Глава 1.xhtml", "OEBPS/Text/Chapter 1.xhtml#note 2", "OEBPS/text/%D0%93%201.xhtml",
        "text/a%b.xhtml#n1", "text/a%2.xhtml", "text/a%GG.xhtml", "text/a.xhtml?x=1#note?x=1",
        "text/a.xhtml#", "text/a.xhtml#one#two", "../Text/a+b&c;d=@e.xhtml", "text/a%2fb.xhtml#n%20x",
    ).forEachIndexed { index, href ->
        out.case("String.toEncodedEpubHref", "href-$index", obj("receiver" to href)) { href.toEncodedEpubHref() }
    }
}

private fun epubUpdateCases(out: FixtureCases) {
    val base = GrimmoryEpubProgressUpdate("12", "99", "epubcfi(/6/12)", "OEBPS/Text/Chapter 3.xhtml", 0.469, "epubcfi(/6/10)")
    listOf(
        base, base.copy(bookFileId = null, href = null, ttsPositionCfi = null),
        base.copy(bookFileId = "bad", percent = -0.1), base.copy(percent = 1.2),
        base.copy(cfi = "", percent = 0.0), base.copy(bookId = "not-a-book"),
    ).forEachIndexed { index, update ->
        val input = obj("update" to update)
        out.case("GrimmoryEpubProgressUpdate.toGenericProgressUpdate", "epub-$index", input) { update.toGenericProgressUpdate() }
        out.case("GrimmoryEpubProgressUpdate.toRequestDto", "epub-$index", input) { LenientJson.encodeToString(update.toRequestDto()) }
    }
}

private fun genericUpdateCases(out: FixtureCases) {
    val base = GrimmoryProgressUpdate(
        bookId = "12", bookFileId = "99", bookType = "EPUB", positionData = "epubcfi(/6/12)",
        positionHref = "OEBPS/text/ch3.xhtml", percent = 0.469, contentSourceProgressPercent = 40.0,
        ttsPositionCfi = "epubcfi(/6/10)",
    )
    listOf("EPUB", "PDF", "CBX", "CBZ", "CBR", "epub", "pdf", "cbx", "MOBI", null).forEach { type ->
        listOf("99", null).forEach { fileId ->
            val update = base.copy(bookType = type, bookFileId = fileId, positionData = "5")
            out.progressRequest("type-$type-file-$fileId", update)
        }
    }
    listOf(
        base.copy(bookId = "bad"), base.copy(bookId = "9223372036854775808"),
        base.copy(bookFileId = "bad"), base.copy(bookFileId = "9223372036854775808"),
        base.copy(percent = -0.1, contentSourceProgressPercent = -5.0),
        base.copy(percent = 1.2, contentSourceProgressPercent = 150.0),
        base.copy(positionData = null, ttsPositionCfi = null),
        base.copy(positionHref = null, contentSourceProgressPercent = null, ttsPositionCfi = null),
        base.copy(bookFileId = null, bookType = "PDF", positionData = "bad"),
        base.copy(bookFileId = null, bookType = "CBR", positionData = null),
        base.copy(isFinished = true, updatedAtEpochMillis = READ_EPOCH),
        base.copy(isFinished = true, updatedAtEpochMillis = null),
        base.copy(clearsFinishedState = true, percent = 0.0),
        base.copy(isFinished = true, clearsFinishedState = true, updatedAtEpochMillis = READ_EPOCH),
        base.copy(isFinished = true, clearsFinishedState = true, updatedAtEpochMillis = null),
        base.copy(bookFileId = null, percent = 1.0, isFinished = true, updatedAtEpochMillis = READ_EPOCH + 123),
    ).forEachIndexed { index, update -> out.progressRequest("edge-$index", update) }
}

private fun FixtureCases.progressRequest(name: String, update: GrimmoryProgressUpdate) =
    case("GrimmoryProgressUpdate.toRequestDto", name, obj("update" to update)) { LenientJson.encodeToString(update.toRequestDto()) }

private val SHELF_IDS = linkedMapOf("Book club" to "3", "Holiday" to "8", "Imported" to "legacy-id")
private val SHELF_NAMES = SHELF_IDS.entries.associate { it.value to it.key }

private fun ruleCases(out: FixtureCases) {
    writableRuleCases(out)
    refusedRuleCases(out)
    nameRuleReadCases(out)
    numericRuleReadCases(out)
    timeRuleReadCases(out)
    groupRuleReadCases(out)
}

private fun writableRules(): List<ListRule> {
    val names = linkedMapOf(
        ListRuleField.Author to listOf("Ursula K. Le Guin", "Octavia Butler"),
        ListRuleField.Series to listOf("Hainish Cycle"), ListRuleField.Genre to listOf("Classics", "Science Fiction"),
        ListRuleField.Tag to listOf("Winter", "Politics"), ListRuleField.Mood to listOf("Reflective", "Tense"),
        ListRuleField.Language to listOf("en", "ru"), ListRuleField.Publisher to listOf("Ace"),
        ListRuleField.Status to listOf("NOT_STARTED", "IN_PROGRESS", "FINISHED", "IN_PROGRESS"),
        ListRuleField.Format to listOf("EPUB", "pdf", "CBZ", "cbr"),
        ListRuleField.Shelf to listOf("Book club", "Holiday", "Imported"),
    )
    val nameRules = names.flatMap { (field, values) -> field.operators().map { ListRule(field, it, values) } }
    val numberRules = listOf(ListRuleField.Pages, ListRuleField.Published).flatMap { field ->
        val low = if (field == ListRuleField.Pages) 100 else 1850
        val high = if (field == ListRuleField.Pages) 400 else 2020
        listOf(
            ListRule(field, ListRuleOperator.Under, high = high), ListRule(field, ListRuleOperator.Over, low = low),
            ListRule(field, ListRuleOperator.Between, low = low, high = high),
        )
    }
    val timeRules = listOf(ListRuleField.LastRead, ListRuleField.Added).flatMap { field ->
        field.operators().flatMap { operator ->
            ListRuleTimeUnit.entries.map { unit -> ListRule(field, operator, low = 2, unit = unit) }
        }
    }
    return nameRules + numberRules + timeRules
}

private fun writableRuleCases(out: FixtureCases) {
    val rules = writableRules()
    rules.forEachIndexed { index, rule -> out.rulePair("field-$index", ListRules(rules = listOf(rule))) }
    listOf(
        ListRules(), ListRules(matchAll = false), ListRules(groups = listOf(ListRuleGroup())),
        ListRules(matchAll = false, rules = rules.take(2), groups = listOf(ListRuleGroup(true, rules.takeLast(2)))),
        ListRules(rules = rules.take(2), groups = listOf(ListRuleGroup(false, rules.takeLast(2)), ListRuleGroup())),
        ListRules(rules = listOf(ListRule(ListRuleField.Published, ListRuleOperator.Between, low = 999, high = 2026))),
    ).forEachIndexed { index, value -> out.rulePair("group-$index", value) }
}

private fun FixtureCases.rulePair(name: String, rules: ListRules) {
    case("ListRules.toGrimmoryFilterJson", name, obj("rules" to rules, "shelfIdByName" to SHELF_IDS)) {
        rules.toGrimmoryFilterJson(SHELF_IDS::get)
    }
    // These are valid writer inputs. Also record the actual resulting document as an independent reader input.
    readRule(name, rules.toGrimmoryFilterJson(SHELF_IDS::get))
}

private fun refusedRuleCases(out: FixtureCases) {
    val rules = listOf(
        ListRule(ListRuleField.Downloaded, ListRuleOperator.Is),
        ListRule(ListRuleField.Downloaded, ListRuleOperator.IsNot),
        ListRule(ListRuleField.Source, ListRuleOperator.AnyOf, listOf("GRIMMORY")),
        ListRule(ListRuleField.Library, ListRuleOperator.AnyOf, listOf("4")),
        ListRule(ListRuleField.Shelf, ListRuleOperator.AnyOf, listOf("Gone")),
        ListRule(ListRuleField.Format, ListRuleOperator.AnyOf, listOf("MOBI")),
        ListRule(ListRuleField.Status, ListRuleOperator.AnyOf, listOf("READ")),
        ListRule(ListRuleField.Series, ListRuleOperator.AllOf, listOf("Hainish Cycle")),
        ListRule(ListRuleField.Tag, ListRuleOperator.Under, high = 10),
        ListRule(ListRuleField.Tag, ListRuleOperator.AnyOf),
        ListRule(ListRuleField.Pages, ListRuleOperator.Under), ListRule(ListRuleField.Pages, ListRuleOperator.Over),
        ListRule(ListRuleField.Pages, ListRuleOperator.Between, low = 400, high = 100),
        ListRule(ListRuleField.Published, ListRuleOperator.Between, low = 1900),
        ListRule(ListRuleField.LastRead, ListRuleOperator.InLast, low = 0, unit = ListRuleTimeUnit.Days),
        ListRule(ListRuleField.Added, ListRuleOperator.NotInLast, low = 2),
    )
    rules.forEachIndexed { index, rule ->
        val value = if (index % 2 == 0) ListRules(rules = listOf(rule)) else ListRules(groups = listOf(ListRuleGroup(true, listOf(rule))))
        out.case("ListRules.toGrimmoryFilterJson", "refused-$index", obj("rules" to value, "shelfIdByName" to SHELF_IDS)) {
            value.toGrimmoryFilterJson(SHELF_IDS::get)
        }
    }
}

private fun FixtureCases.readRule(name: String, json: String) =
    case("grimmoryFilterJsonToListRules", name, obj("json" to json, "shelfNameById" to SHELF_NAMES)) {
        grimmoryFilterJsonToListRules(json, SHELF_NAMES::get)
    }

private fun ruleDocument(rule: String): String = """{"type":"group","join":"and","rules":[$rule]}"""

private fun nameRuleReadCases(out: FixtureCases) {
    val fields = linkedMapOf(
        "authors" to "Ursula K. Le Guin", "categories" to "Classics", "genre" to "Poetry", "tags" to "Winter",
        "moods" to "Reflective", "shelf" to "3", "seriesName" to "Hainish Cycle", "language" to "en", "publisher" to "Ace",
        "fileType" to "epub", "readStatus" to "READING",
    )
    fields.forEach { (field, value) ->
        listOf("includes_any", "includes_all", "excludes_all", "equals", "not_equals").forEach { operator ->
            val json = """{"field":"$field","operator":"$operator","value":${JsonPrimitive(value)}}"""
            out.readRule("name-$field-$operator", ruleDocument(json))
        }
    }
    listOf(
        """{"field":"readStatus","operator":"includes_any","value":["UNREAD","UNSET","READING","RE_READING",
            "PARTIALLY_READ","PAUSED","READ"]}""",
        """{"field":"readStatus","operator":"includes_any","value":["READING","WONT_READ"]}""",
        """{"field":"fileType","operator":"includes_any","value":["epub","PDF","cbz","CBR"]}""",
        """{"field":"fileType","operator":"includes_any","value":["mobi"]}""",
        """{"field":"shelf","operator":"includes_any","value":[3,"8","legacy-id"]}""",
        """{"field":"shelf","operator":"includes_any","value":[99]}""",
        """{"field":"seriesName","operator":"equals","value":["Hainish Cycle"]}""",
        """{"field":"language","operator":"not_equals","value":["en"]}""",
        """{"field":"tags","operator":"equals","value":["Winter","Winter"]}""",
        """{"field":"tags","operator":"not_equals","value":["Winter"]}""",
        """{"field":"tags","operator":"includes_any","value":[]}""",
        """{"field":"tags","operator":"includes_any","value":null}""",
        """{"field":"tags","operator":"includes_any"}""",
        """{"field":"tags","operator":"includes_any","value":{}}""",
        """{"field":"tags","operator":"includes_any","value":[null]}""",
        """{"field":"tags","operator":"includes_any","value":[{}]}""",
        """{"field":"tags","operator":"includes_any","value":["Winter","Winter",3,true]}""",
        """{"field":"tags","operator":"contains","value":"Winter"}""",
        """{"field":"narrator","operator":"includes_any","value":["Fry"]}""",
        """{"field":"library","operator":"includes_any","value":[4]}""",
        """{"field":4,"operator":"includes_any","value":"Winter"}""",
        """{"field":"tags","operator":null,"value":"Winter"}""",
    ).forEachIndexed { index, rule -> out.readRule("name-edge-$index", ruleDocument(rule)) }
}

private fun numericRuleReadCases(out: FixtureCases) {
    listOf("less_than", "less_than_equal_to", "greater_than", "greater_than_equal_to", "equals", "in_between", "not_equals")
        .forEach { operator ->
            out.readRule("pages-$operator", ruleDocument(
                """{"field":"pageCount","operator":"$operator","value":200,"valueStart":100,"valueEnd":400}""",
            ))
        }
    listOf("\" 200 \"", "200.0", "\"2e2\"", "200.5", "\"bad\"", "2147483648", "null", "{}", "true", "-1")
        .forEachIndexed { index, value ->
            out.readRule("page-number-$index", ruleDocument("""{"field":"pageCount","operator":"equals","value":$value}"""))
        }
    listOf(
        """{"operator":"less_than","value":"2020-01-01"}""",
        """{"operator":"greater_than","value":"2020-12-31"}""",
        """{"operator":"less_than","value":"2020-06-15"}""",
        """{"operator":"greater_than","value":"2020-01-01"}""",
        """{"operator":"in_between","valueStart":"1851-03-04T00:00:00Z","valueEnd":"1899-06-30"}""",
        """{"operator":"in_between","valueStart":"2020","valueEnd":"2026-12-31"}""",
        """{"operator":"equals","value":"2020-01-01"}""",
        """{"operator":"less_than","value":2020}""",
        """{"operator":"in_between","valueStart":"2020-01-01"}""",
    ).forEachIndexed { index, fields ->
        out.readRule("published-$index", ruleDocument("""{"field":"publishedDate",${fields.drop(1)}"""))
    }
    listOf(
        """{"field":"pageCount","operator":"in_between","valueStart":100}""",
        """{"field":"pageCount","operator":"in_between","valueStart":400,"valueEnd":100}""",
    ).forEachIndexed { index, rule -> out.readRule("page-range-$index", ruleDocument(rule)) }
}

private fun timeRuleReadCases(out: FixtureCases) {
    listOf("lastReadTime", "addedOn").forEach { field ->
        listOf("within_last", "older_than").forEach { operator ->
            listOf("days", "WEEKS", "months", "years", "unknown").forEach { unit ->
                out.readRule("time-$field-$operator-$unit", ruleDocument(
                    """{"field":"$field","operator":"$operator","value":"2","valueEnd":"$unit"}""",
                ))
            }
        }
    }
    listOf(
        """{"operator":"within_last","value":5}""",
        """{"operator":"within_last","value":5,"valueEnd":null}""",
        """{"operator":"within_last","value":5,"valueEnd":{}}""",
        """{"operator":"within_last","value":0,"valueEnd":"days"}""",
        """{"operator":"older_than","value":-1,"valueEnd":"days"}""",
        """{"operator":"older_than","value":1.5,"valueEnd":"days"}""",
        """{"operator":"this_period","value":"month"}""",
    ).forEachIndexed { index, fields ->
        out.readRule("time-edge-$index", ruleDocument("""{"field":"addedOn",${fields.drop(1)}"""))
    }
}

private fun groupRuleReadCases(out: FixtureCases) {
    listOf(
        "not JSON", "{", "[]", "null", "42", "{}", """{"type":"other","rules":[]}""",
        """{"join":null,"rules":null}""", """{"join":"and"}""", """{"join":"or","rules":[null]}""",
        """{"join":"AND","rules":[]}""", """{"join":true,"rules":[]}""", """{"join":{},"rules":[]}""",
        """{"join":"and","rules":{}}""", """{"join":"and","rules":[1]}""",
        """{"join":"and","rules":[{"type":"group","join":"or","rules":[]}]}""",
        """{"join":"or","rules":[{"type":"group","join":"and","rules":[]}]}""",
        """{"rules":[{"type":"group","join":"bad","rules":[]}]}""",
        """{"rules":[{"type":"group","rules":{}}]}""",
        """{"rules":[{"type":"group","rules":[1]}]}""",
        """{"rules":[{"type":"group","rules":[{"type":"group","rules":[]}]}]}""",
        """{"name":"Web shelf","rules":[null,{"field":"tags","operator":"includes_any","value":["Winter"]},
            {"type":"group","join":"and","rules":[{"field":"pageCount","operator":"less_than","value":400}]}]}""",
    ).forEachIndexed { index, json -> out.readRule("json-$index", json) }
}

private fun requestCases(out: FixtureCases) {
    out.request("plain", GrimmoryLoginRequestDto("reader", "fixture-password"))
    out.request("escaped", GrimmoryLoginRequestDto("Reader \"One\"", "line\nslash\\таб\t"))
    out.request("empty", GrimmoryLoginRequestDto("", ""))
    out.request("token", GrimmoryRefreshTokenRequestDto("fixture-refresh"))
    out.request("empty", GrimmoryRefreshTokenRequestDto(""))
    out.request("one", GrimmoryPersonalRatingRequestDto(listOf(12L), 8))
    out.request("many", GrimmoryPersonalRatingRequestDto(listOf(12L, 40L), 10))
    out.request("empty", GrimmoryPersonalRatingRequestDto(emptyList(), 1))
    sessionRequestCases(out)
    noteRequestCases(out)
    progressDtoRequestCases(out)
    shelfRequestCases(out)
    // These two endpoints serialize a bare list, not a DTO.
    out.case("resetBookProgress.encode", "ids", obj("bookIds" to listOf(12L))) { LenientJson.encodeToString(listOf(12L)) }
    out.case("resetPersonalRating.encode", "ids", obj("bookIds" to listOf(12L))) { LenientJson.encodeToString(listOf(12L)) }
}

private fun sessionRequestCases(out: FixtureCases) {
    val minimal = GrimmoryReadingSessionRequestDto(
        bookId = 12L, startTime = READ_AT, endTime = "2026-04-02T12:10:00Z", durationSeconds = 600,
    )
    out.request("minimal", minimal)
    out.request("full", minimal.copy(
        bookType = "EPUB", durationFormatted = "10m", startProgress = 10f, endProgress = 46.9f, progressDelta = 36.9f,
        startLocation = "epubcfi(/6/2)", endLocation = "epubcfi(/6/12)",
    ))
    out.request("zero-and-empty", minimal.copy(
        bookType = "PDF", durationSeconds = 0, durationFormatted = "", startProgress = 0f, endProgress = 0f,
        progressDelta = 0f, startLocation = "0", endLocation = "",
    ))
}

private fun noteRequestCases(out: FixtureCases) {
    val create = GrimmoryCreateBookNoteV2RequestDto(12L, "epubcfi(/6/12)", noteContent = "A quiet chapter.")
    out.request("minimal", create)
    out.request("full", create.copy(
        selectedText = "\"Winter\"\nГлава 3", noteContent = "Line one\nLine two\\end", color = "#ffcc00", chapterTitle = "Chapter 3",
    ))
    out.request("reserved-review", GrimmoryCreateBookNoteV2RequestDto(
        bookId = 12L, cfi = GRIMMORY_UNIFIED_READER_REVIEW_CFI, selectedText = GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
        noteContent = "An excellent book.", chapterTitle = GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
    ))
    out.request("empty", GrimmoryUpdateBookNoteV2RequestDto())
    out.request("content-only", GrimmoryUpdateBookNoteV2RequestDto(noteContent = "New text"))
    out.request("full", GrimmoryUpdateBookNoteV2RequestDto("Revised \"review\"", "#00ff00", "Chapter 3"))
    out.request("blank", GrimmoryUpdateBookNoteV2RequestDto("", "", ""))
}

private fun progressDtoRequestCases(out: FixtureCases) {
    out.request("minimal", GrimmoryReadProgressRequestDto(bookId = 12L))
    out.request("clear-finished", GrimmoryReadProgressRequestDto(bookId = 12L, dateFinished = JsonNull))
    out.request("finished", GrimmoryReadProgressRequestDto(bookId = 12L, dateFinished = JsonPrimitive(READ_AT)))
    out.request("file-minimal", GrimmoryReadProgressRequestDto(
        bookId = 12L, fileProgress = GrimmoryBookFileProgressDto(bookFileId = 99L, progressPercent = 0f),
    ))
    out.request("file-full", GrimmoryReadProgressRequestDto(
        bookId = 12L, fileProgress = GrimmoryBookFileProgressDto(99L, "epubcfi(/6/12)", "ch3.xhtml", 46.9f, "tts", 40f),
    ))
    out.request("legacy-epub", GrimmoryReadProgressRequestDto(
        bookId = 12L, deprecatedEpubProgress = GrimmoryEpubProgressDto("epubcfi(/6/12)", "ch3.xhtml", 46.9f, "tts", 40f),
    ))
    out.request("legacy-pdf", GrimmoryReadProgressRequestDto(bookId = 12L, deprecatedPdfProgress = GrimmoryPdfProgressDto(5, 50f)))
    out.request("legacy-cbx", GrimmoryReadProgressRequestDto(bookId = 12L, deprecatedCbxProgress = GrimmoryCbxProgressDto(5, 25f)))
}

private fun shelfRequestCases(out: FixtureCases) {
    val filter = """{"type":"group","join":"and","rules":[{"field":"tags","operator":"includes_any","value":["Winter"]}]}"""
    out.request("create", GrimmoryMagicShelfDto(name = "Winter reads", filterJson = filter))
    out.request("update-public", GrimmoryMagicShelfDto(9L, "Winter reads", "book", "LUCIDE", filter, true))
    out.request("update-private", GrimmoryMagicShelfDto(9L, "Private", "<svg>\"book\"</svg>", "CUSTOM_SVG", "{}", false))
    out.request("create", GrimmoryShelfRequestDto("Book club"))
    out.request("rename-public", GrimmoryShelfRequestDto("Reading club", "book", "LUCIDE", true))
    out.request("rename-private", GrimmoryShelfRequestDto("Reading club", "book", "LUCIDE", false))
    out.request("assign", GrimmoryShelvesAssignmentRequestDto(listOf(12L, 40L), listOf(3L), emptyList()))
    out.request("unassign", GrimmoryShelvesAssignmentRequestDto(listOf(12L), emptyList(), listOf(8L)))
    out.request("move", GrimmoryShelvesAssignmentRequestDto(listOf(12L), listOf(3L), listOf(8L)))
    out.request("empty", GrimmoryShelvesAssignmentRequestDto(emptyList(), emptyList(), emptyList()))
}

private fun journalCases(out: FixtureCases) {
    val base = GrimmoryBookCatalogEntry(sampleItem(), progress = null)
    val progressed = base.copy(progress = LenientJson.decodeFromString<GrimmoryBookDto>(BOOK_BODY).toReadingProgress(base.item))
    val entries = listOf(
        base, base.copy(personalRating = 8), progressed,
        base.copy(lastReadTime = READ_AT), base.copy(dateFinished = FINISHED_AT),
        base.copy(lastReadTime = READ_AT, dateFinished = FINISHED_AT),
        base.copy(lastReadTime = FINISHED_AT, dateFinished = READ_AT),
        base.copy(lastReadTime = "bad", dateFinished = " "),
        base.copy(lastReadTime = "", dateFinished = ""),
        base.copy(lastReadTime = "bad", dateFinished = FINISHED_AT),
        base.copy(lastReadTime = READ_AT, dateFinished = "bad"),
    ) + listOf("READ", " finished ", "Completed", "DONE", "complete", "READING", "UNREAD", " ").map { status ->
        base.copy(readStatus = status)
    }
    entries.forEachIndexed { index, entry ->
        out.case("GrimmoryBookCatalogEntry.shouldFetchReadingSessions", "entry-$index", obj("entry" to entry)) {
            entry.shouldFetchReadingSessions()
        }
        out.case("GrimmoryBookCatalogEntry.lastReadOrFinishedAtEpochMillis", "entry-$index", obj("entry" to entry)) {
            entry.lastReadOrFinishedAtEpochMillis()
        }
    }
    pullScopeCases(out, base, progressed)
}

private fun storedEntry(item: ReadableItem, remoteTime: Long?, rating: Int? = null): ItemJournalEntry = ItemJournalEntry(
    itemId = item.id, sourceType = item.sourceType, libraryId = item.libraryId, itemTitle = item.title,
    coverUrl = item.coverUrl, itemKind = item.kind, format = item.format, rating = rating, reviewText = "",
    reviewedAtEpochMillis = null, updatedAtEpochMillis = READ_EPOCH, remoteUpdatedAtEpochMillis = remoteTime,
)

private fun FixtureCases.scopeCase(name: String, entries: List<GrimmoryBookCatalogEntry>, stored: List<ItemJournalEntry>) =
    case("grimmoryJournalPullScope", name, obj("entries" to entries, "storedEntries" to stored)) {
        grimmoryJournalPullScope(entries, stored)
    }

private fun pullScopeCases(out: FixtureCases, unread: GrimmoryBookCatalogEntry, progressed: GrimmoryBookCatalogEntry) {
    val read = unread.copy(lastReadTime = READ_AT)
    val stored = storedEntry(read.item, READ_EPOCH)
    out.scopeCase("empty", emptyList(), emptyList())
    out.scopeCase("new-unread", listOf(unread), emptyList())
    out.scopeCase("new-read", listOf(read), emptyList())
    out.scopeCase("same-read", listOf(read), listOf(stored))
    out.scopeCase("newer-read", listOf(read), listOf(stored.copy(remoteUpdatedAtEpochMillis = READ_EPOCH - 1)))
    out.scopeCase("older-read", listOf(read), listOf(stored.copy(remoteUpdatedAtEpochMillis = READ_EPOCH + 1)))
    out.scopeCase("retry-failed-history", listOf(read), listOf(stored.copy(remoteUpdatedAtEpochMillis = null)))
    out.scopeCase("new-place-no-time", listOf(progressed), emptyList())
    out.scopeCase("kept-place-no-time", listOf(progressed), listOf(stored))
    out.scopeCase("bad-read-time", listOf(read.copy(lastReadTime = "bad")), listOf(stored))
    out.scopeCase("finished-since-read", listOf(read.copy(dateFinished = FINISHED_AT)), listOf(stored))
    out.scopeCase("rating-only", listOf(unread.copy(personalRating = 8)), listOf(stored))
    out.scopeCase("cleared-rating", listOf(unread), listOf(stored.copy(rating = 8)))
    out.scopeCase("same-rating", listOf(read.copy(personalRating = 8)), listOf(stored.copy(rating = 8)))
    out.scopeCase("clamp-low", listOf(read.copy(personalRating = 0)), listOf(stored.copy(rating = 1)))
    out.scopeCase("clamp-high", listOf(read.copy(personalRating = 11)), listOf(stored.copy(rating = 10)))
    out.scopeCase("duplicate-stored-last-wins", listOf(read),
        listOf(stored.copy(remoteUpdatedAtEpochMillis = READ_EPOCH - 1), stored))
    val second = read.copy(item = read.item.copy(id = "grimmory:item:40", remoteId = "40"))
    out.scopeCase("ordered-distinct-books", listOf(second, read, second), emptyList())
    out.scopeCase("mixed", listOf(second, read, unread.copy(item = unread.item.copy(id = "grimmory:item:50"))), listOf(stored))
}
