@file:Suppress("TooManyFunctions", "MagicNumber") // One fixture test per source; literal test vectors are intentional.

package com.example.unifiedreader.core.model

import com.example.unifiedreader.SourceCapability
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalFacetRow
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.journal.JournalPeriod
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.journal.classifyJournalMedia
import com.example.unifiedreader.journal.finishedProgressJournalEvent
import com.example.unifiedreader.journal.journalMediaType
import com.example.unifiedreader.journal.periodBounds
import com.example.unifiedreader.journal.readingTimeLeftMillis
import com.example.unifiedreader.journal.toItemRef
import com.example.unifiedreader.journal.toJournalEntry
import java.io.File
import java.lang.reflect.Modifier
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.TimeZone
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Opt-in oracle data. All computations below call production code; no expected results are reimplemented. */
class IosFixtureWriterTest {
    @Test fun comicVolumeNames() = fixture("ComicVolumeNames", ::volumeCases)
    @Test fun domainModels() = fixture("DomainModels", ::domainCases)
    @Test fun hashing() = fixture("Hashing", ::hashCases)
    @Test fun itemMetadata() = fixture("ItemMetadata", ::metadataCases)
    @Test fun libraryAlphabetRail() = fixture("LibraryAlphabetRail", ::alphabetCases)
    @Test fun libraryBrowse() = fixture("LibraryBrowse", ::browseCases)
    @Test fun libraryFilterFacetCounts() = fixture("LibraryFilterFacetCounts", ::facetCountCases)
    @Test fun libraryFilterPanels() = fixture("LibraryFilterPanels", ::panelCases)
    @Test fun libraryFilters() = fixture("LibraryFilters", ::filterCases)
    @Test fun libraryPageFilter() = fixture("LibraryPageFilter", ::pageCases)
    @Test fun libraryPlaceCountries() = fixture("LibraryPlaceCountries", ::countryCases)
    @Test fun libraryRootFacets() = fixture("LibraryRootFacets", ::rootFacetCases)
    @Test fun librarySearchMatches() = fixture("LibrarySearchMatches", ::searchMatchCases)
    @Test fun librarySeriesRoots() = fixture("LibrarySeriesRoots", ::seriesRootCases)
    @Test fun libraryTagKinds() = fixture("LibraryTagKinds", ::tagKindCases)
    @Test fun libraryTagSorting() = fixture("LibraryTagSorting", ::tagSortingCases)
    @Test fun libraryView() = fixture("LibraryView", ::viewCases)
    @Test fun listRules() = fixture("ListRules", ::listRuleCases)
    @Test fun publishedYear() = fixture("PublishedYear", ::yearCases)
    @Test fun readableFormatSupport() = fixture("ReadableFormatSupport", ::formatCases)
    @Test fun remoteDownloadActionItems() = fixture("RemoteDownloadActionItems", ::downloadCases)
    @Test fun remoteDownloadRequestScope() = fixture("RemoteDownloadRequestScope", ::downloadScopeCases)
    @Test fun serverTimestamps() = fixture("ServerTimestamps", ::timestampCases)
    @Test fun shortDayLabel() = fixture("ShortDayLabel", ::dayCases)
    @Test fun sourceTypeSupport() = fixture("SourceTypeSupport", ::sourceCases)
    @Test fun sourceProfiles() = fixture("SourceProfiles", ::profileCases)
    @Test fun sourceOrder() = fixture("SourceOrder", ::sourceOrderCases)
    @Test fun finishedProgressJournalEvent() = fixture("FinishedProgressJournalEvent", ::finishedEventCases)
    @Test fun journalModels() = fixture("JournalModels", ::journalCases)
    @Test fun journalReadingPace() = fixture("JournalReadingPace", ::paceCases)
}

/*
 * Wire format: {"functions":{"qualified function/property name":[{"name", "input", "output"}]}}.
 * Overloads use receiver/signature suffixes. Input keys name arguments, including the receiver.
 * Records: {"type":"KotlinSimpleName", ...constructor fields}; enums: {"type":"EnumName","name":"ENTRY"}.
 * Maps: {"entries":[{"key":...,"value":...}]} in iteration order, including empty maps. Sets are arrays.
 * Pair: {"first":...,"second":...}; IntRange: {"first":n,"last":n} (inclusive UTF-16 indices).
 * ByteArray: signed byte integers. Dates: ISO local-date strings; instants: epoch-millisecond integers.
 * No fields are omitted for null. A caught production exception is {"throws":"SimpleClassName"}.
 * Callback inputs are materialized maps, or a named policy with its data; see the call beside each case.
 */
private data class JsonObject(val fields: Map<String, Any?>)

private fun obj(vararg fields: Pair<String, Any?>): JsonObject = JsonObject(fields.toMap())

private class FixtureCases {
    val functions = linkedMapOf<String, MutableList<JsonObject>>()

    @Suppress("TooGenericExceptionCaught") // Exceptions are part of the oracle; serialization failures still fail the test.
    fun case(function: String, name: String, input: JsonObject, compute: () -> Any?) {
        val result = try {
            compute()
        } catch (exception: Exception) {
            obj("throws" to exception.javaClass.simpleName)
        }
        val cases = functions.getOrPut(function) { mutableListOf() }
        check(cases.none { it.fields["name"] == name }) { "Duplicate case: $function/$name" }
        cases += obj("name" to name, "input" to wireValue(input), "output" to wireValue(result))
    }
}

private fun fixture(source: String, build: (FixtureCases) -> Unit) {
    val path = System.getenv("YABAI_IOS_FIXTURES_DIR")
    assumeTrue("Set YABAI_IOS_FIXTURES_DIR to emit iOS oracle fixtures", !path.isNullOrBlank())
    val directory = File(requireNotNull(path))
    check(directory.isDirectory || directory.mkdirs()) { "Cannot create fixture directory: $directory" }
    val cases = FixtureCases().also(build)
    val functions = JsonObject(cases.functions.mapValues { it.value })
    File(directory, "$source.json").writeText(json(obj("functions" to functions)) + "\n", Charsets.UTF_8)
}

private fun wireValue(value: Any?): Any? = when (value) {
    null, is String, is Number, is Boolean -> value
    is JsonObject -> JsonObject(value.fields.mapValues { wireValue(it.value) })
    is Enum<*> -> obj("type" to value.declaringJavaClass.simpleName, "name" to value.name)
    is IntRange -> obj("first" to value.first, "last" to value.last)
    is Pair<*, *> -> obj("first" to wireValue(value.first), "second" to wireValue(value.second))
    is ByteArray -> value.map { it.toInt() }
    is Map<*, *> -> obj("entries" to value.entries.map { obj("key" to wireValue(it.key), "value" to wireValue(it.value)) })
    is Iterable<*> -> value.map(::wireValue)
    is LocalDate -> value.toString()
    else -> recordValue(value)
}

/**
 * The text counts in [LibraryFilterFacetCounts] come from a `HashMap` (`tallyTextFacet`), whose order Kotlin does
 * not define, so their entries are written sorted by key. Its enum-keyed counts keep their defined order.
 */
private fun stableFieldValue(owner: Any, raw: Any?): Any? =
    if (owner is LibraryFilterFacetCounts && raw is Map<*, *> && raw.keys.all { it is String }) {
        raw.entries.sortedBy { it.key as String }.associate { it.key to it.value }
    } else {
        raw
    }

/** Java field access needs no kotlin-reflect and serializes stored data, never computed getters or lazy delegates. */
private fun recordValue(value: Any): JsonObject {
    check(value.javaClass.name.startsWith("com.example.unifiedreader.")) { "Missing wire encoder: ${value.javaClass}" }
    val fields = linkedMapOf<String, Any?>("type" to value.javaClass.simpleName)
    value.javaClass.declaredFields
        .filterNot { Modifier.isStatic(it.modifiers) || it.isSynthetic || it.name.contains('$') }
        .sortedBy { it.name }
        .forEach { field ->
            field.isAccessible = true
            fields[field.name] = wireValue(stableFieldValue(value, field.get(value)))
        }
    return JsonObject(fields)
}

private fun json(value: Any?, depth: Int = 0): String = when (value) {
    null -> "null"
    is String -> quoteJson(value)
    is Boolean -> value.toString()
    is Number -> {
        require(value.toDouble().isFinite()) { "JSON requires finite numbers: $value" }
        value.toString()
    }
    is JsonObject -> jsonSequence(value.fields.entries.toList(), depth, "{", "}") { entry ->
        quoteJson(entry.key) + ": " + json(entry.value, depth + 1)
    }
    is List<*> -> jsonSequence(value, depth, "[", "]") { json(it, depth + 1) }
    else -> error("Unencoded JSON value: ${value.javaClass}")
}

private fun <T> jsonSequence(values: List<T>, depth: Int, open: String, close: String, render: (T) -> String): String {
    if (values.isEmpty()) return open + close
    val indent = "  ".repeat(depth + 1)
    return values.joinToString(",\n", "$open\n", "\n${"  ".repeat(depth)}$close") { indent + render(it) }
}

private fun quoteJson(text: String): String = buildString {
    append('"')
    text.forEach { char ->
        when (char) {
            '"' -> append("\\\"")
            '\\' -> append("\\\\")
            '\b' -> append("\\b")
            '\u000c' -> append("\\f")
            '\n' -> append("\\n")
            '\r' -> append("\\r")
            '\t' -> append("\\t")
            else -> if (char < ' ') append("\\u" + char.code.toString(16).padStart(4, '0')) else append(char)
        }
    }
    append('"')
}

private const val FIXED_NOW = 1796601600000L // 2026-12-07T00:00:00Z
private val ZONES = listOf("UTC", "Europe/Moscow")
private val TITLES = listOf("", " ", "Dune", "dune", "Dune Vol. 2", "Война и мир", "Ёжик", "進撃の巨人", "東京 2", "1984")
private val TAG_NAMES = listOf(
    "", " ", "Tokyo", " JAPAN ", "Moscow", "New York", "Paris", "Sydney", "Cairo", "Gotham", "Россия", "東京",
    "Espionage", "1930s", "1850s", "19th century", "20th century", "21st century", "21st c.", "22nd century",
    "5th century", "14th century", "15th century", "2nd century BCE", "World War II", "Cold War", "Medieval",
    "Ancient", "Stone Age", "Future", "1900s", "1890s", "1935s", "1930s extra", "Near Future", "Europe",
)

private fun bookMetadataSamples(): List<BookMetadata> = listOf(
    BookMetadata(), BookMetadata(author = " "), BookMetadata(author = "Frank Herbert"),
    BookMetadata(author = " Frank Herbert ", authors = listOf("frank herbert", "Ursula Le Guin", "")),
    BookMetadata(authors = listOf("", "Лев Толстой", "ЛЕВ ТОЛСТОЙ", "藤本タツキ")),
    BookMetadata(author = "Alexandre Dumas", seriesName = "D'Artagnan 1", genres = listOf("Adventure")),
    BookMetadata(author = "Virginia Woolf", seriesName = " ", publishers = listOf("Vintage", " vintage ")),
    BookMetadata(seriesName = "Dune", tags = listOf("Tokyo", "1930s", "Espionage", "TOKYO"), languages = listOf("en", "ja")),
    BookMetadata(moods = listOf("tense", "Tense", "reflective"), shelves = listOf("Read next", "Favorites")),
    BookMetadata(author = "Иван Тургенев", tags = listOf("Moscow", "19th century"), languages = listOf("ru")),
    BookMetadata(authors = listOf("宮崎駿", "手塚治虫"), seriesName = "風の谷", tags = listOf("Japan", "Future")),
    BookMetadata(author = "Anne de Vries", genres = listOf("War", "war"), tags = listOf("quote\"", "line\nnext", "slash\\")),
)

private fun comicMetadataSamples(): List<ComicMetadata> = listOf(
    ComicMetadata(), ComicMetadata(series = " ", issueTitle = " "),
    ComicMetadata(series = "Dune", issueTitle = "Dune", issueNumber = "1"),
    ComicMetadata(series = "進撃の巨人", issueTitle = "Chapter v1", issueNumber = "v1"),
    ComicMetadata(series = "Saga", issueTitle = "Issue Vol. 2", issueNumber = "2"),
    ComicMetadata(series = "Ёжик", issueTitle = "Начало", volume = "2", issueNumber = "3"),
    ComicMetadata(series = "Saga", issueTitle = "  A beginning  ", writers = listOf(" Brian Vaughan ", "brian vaughan")),
    ComicMetadata(series = "東京", pencillers = listOf("藤本タツキ"), publishers = listOf("集英社"), languages = listOf("ja")),
    ComicMetadata(series = "Batman", tags = listOf("Tokyo", "1930s", "Espionage"), locations = listOf("Tokyo", "Gotham")),
    ComicMetadata(series = "Batman", tags = listOf("TOKYO", "War", "World War II"), locations = listOf("Moscow", "Paris")),
    ComicMetadata(series = "Saga", genres = listOf("Fantasy", " fantasy "), issueTitle = "Chapter v2.5"),
    ComicMetadata(series = " ", issueNumber = "vol. 03", issueTitle = "Chapter v1 extra"),
)

private fun catalog(): List<ReadableItem> = TITLES.mapIndexed { index, title ->
    ReadableItem(
        id = "item:$index", sourceType = SourceType.entries[index % SourceType.entries.size],
        libraryId = if (index % 2 == 0) "lib:comics" else "lib:books", remoteId = index.toString(),
        title = title, format = FormatType.entries[index % FormatType.entries.size],
        pageCount = listOf(null, 0, -1, 24, 100, 300, 1000, 1500, 200, 200)[index],
        bookMetadata = bookMetadataSamples()[index], comicMetadata = comicMetadataSamples()[index],
        description = listOf(null, "", "Dr. Smith visits Tokyo. War follows!", "Москва. Ёжик в тумане.")[index % 4],
        addedAtEpochMillis = if (index % 3 == 0) null else FIXED_NOW - (index % 2) * 86400000L,
        publishedYear = listOf(null, 1, 1965, 2021, 2021)[index % 5], issueCount = index % 3,
        isLocalImport = index == 9, remoteFileType = if (index % 2 == 0) "series:1" else null,
        coverUrl = "https://books.example/api/Image/chapter-cover?chapterId=$index&apiKey=fixture-key&size=small",
        seriesCoverUrl = if (index % 2 == 0) "https://books.example/series/1" else " ",
    )
}

private fun itemSamples(): List<ReadableItem> {
    val items = catalog()
    val comic = items[2].copy(sourceType = SourceType.KAVITA, kind = ReadableItemKind.COMIC)
    return items + listOf(
        comic.copy(id = "kavita:series:lib:comics::series:1", remoteId = "lib:comics::series:1"),
        comic.copy(id = "grimmory:series:lib:comics::series:1", sourceType = SourceType.GRIMMORY, remoteId = "lib:comics::series:1"),
        comic.copy(id = "blank", title = " ", remoteFileType = " ", comicMetadata = null),
        comic.copy(id = "fallback", remoteFileType = null, comicMetadata = ComicMetadata(series = "Saga")),
        comic.copy(id = "kavita:series:missing", remoteId = null),
        comic.copy(id = "grimmory:series:missing", sourceType = SourceType.GRIMMORY, remoteId = " "),
        comic.copy(id = "fallback-title", title = "Saga", remoteFileType = null, comicMetadata = null),
        comic.copy(id = "grimmory-fallback", sourceType = SourceType.GRIMMORY, remoteFileType = "", comicMetadata = null),
    )
}

private fun catalogLists(): List<List<ReadableItem>> {
    val items = catalog()
    return listOf(emptyList(), items, items.reversed(), items.take(1), items.take(4), items.drop(4)) +
        SourceType.entries.map { source -> items.map { it.copy(sourceType = source) } } +
        listOf(items + items.first(), items.map { it.copy(title = "Dune", addedAtEpochMillis = FIXED_NOW, pageCount = 100) })
}

private fun sortingSamples(): List<LibraryTagSorting> = listOf(
    LibraryTagSorting(),
    LibraryTagSorting(
        tags = linkedMapOf(
            "tokyo" to LibraryTagChoice(LibraryTagKind.PLACE, LibraryPlaceRegion.ASIA),
            "1930s" to LibraryTagChoice(LibraryTagKind.ERA),
            "espionage" to LibraryTagChoice(LibraryTagKind.THEME),
            "19th century" to LibraryTagChoice(LibraryTagKind.ERA),
            "world war ii" to LibraryTagChoice(LibraryTagKind.ERA),
        ),
        locationRegions = linkedMapOf("tokyo" to LibraryPlaceRegion.ASIA, "gotham" to LibraryPlaceRegion.MADE_UP),
    ),
)

private fun volumeCases(out: FixtureCases) {
    val numbers = listOf(null, "", " ", "v1", " V2 ", "vol. 03", "Volume 12", "v1.5", "1", "#1", "v-1", "v1 extra", "том 2", "第2巻")
    numbers.forEachIndexed { index, value ->
        out.case("comicVolumeNumber", "number-$index", obj("issueNumber" to value)) { comicVolumeNumber(value) }
        out.case("comicVolumeLabel", "label-$index", obj("volumeNumber" to value.orEmpty())) { comicVolumeLabel(value.orEmpty()) }
    }
    val titles = listOf("", " ", "Chapter v1", " Issue #vol. 2 ", "CHAPTER Volume 12", "Issue v1.5", "Chapter 1", "Chapter v1 extra",
        "A beginning", "Глава v2", "第2巻", "Chapter\nv3", "Issue # v0", "chapterv1")
    titles.forEachIndexed { index, value ->
        out.case("isGeneratedComicVolumeTitle", "title-$index", obj("title" to value)) { isGeneratedComicVolumeTitle(value) }
    }
    val metadata = comicMetadataSamples() + numbers.mapIndexed { index, value ->
        ComicMetadata(issueNumber = value, issueTitle = titles[index])
    }
    metadata.forEachIndexed { index, value ->
        out.case("ComicMetadata.volumeNumber", "metadata-$index", obj("metadata" to value)) { value.volumeNumber() }
        out.case("ComicMetadata.ownIssueTitle", "metadata-$index", obj("metadata" to value)) { value.ownIssueTitle() }
    }
}

private fun hashCases(out: FixtureCases) {
    val texts = TITLES + listOf("https://books.example/api/pages/12", "a\tb\nc\rd\b\u000c\u0000\u001f", "\"quoted\" \\ slash")
    texts.forEachIndexed { index, value ->
        val bytes = value.toByteArray(Charsets.UTF_8)
        out.case("String.sha256Hex", "utf8-$index", obj("text" to value)) { value.sha256Hex() }
        out.case("ByteArray.sha256", "utf8-$index", obj("bytes" to bytes)) { bytes.sha256() }
        out.case("ByteArray.toLowerHex", "utf8-$index", obj("bytes" to bytes)) { bytes.toLowerHex() }
    }
    val bytes = byteArrayOf(0, 1, 15, 16, 127, -128, -1)
    out.case("ByteArray.sha256", "binary", obj("bytes" to bytes)) { bytes.sha256() }
    out.case("ByteArray.toLowerHex", "binary", obj("bytes" to bytes)) { bytes.toLowerHex() }
}

private fun metadataCases(out: FixtureCases) {
    bookMetadataSamples().forEachIndexed { index, value ->
        out.case("BookMetadata.primaryAuthor", "book-$index", obj("metadata" to value)) { value.primaryAuthor() }
        out.case("BookMetadata.normalizedAuthors", "book-$index", obj("metadata" to value)) { value.normalizedAuthors() }
    }
    itemSamples().forEachIndexed { index, item ->
        out.case("ReadableItem.facetMetadata", "item-$index", obj("item" to item)) { item.facetMetadata() }
    }
    catalogLists().forEachIndexed { index, items ->
        out.case("Iterable.aggregateFacetMetadata", "catalog-$index", obj("items" to items)) { items.aggregateFacetMetadata() }
    }
}

private fun domainCases(out: FixtureCases) {
    val operations: Map<String, (ReadableItem) -> Any?> = linkedMapOf(
        "libraryPrimaryText" to { it.libraryPrimaryText() }, "librarySecondaryText" to { it.librarySecondaryText() },
        "libraryDisplayLabel" to { it.libraryDisplayLabel() }, "isSeriesContainer" to { it.isSeriesContainer() },
        "supportsManualReadStatusAction" to { it.supportsManualReadStatusAction() },
        "seriesGroupKey" to { it.seriesGroupKey() },
        "comicSeriesPreferenceKey" to { it.comicSeriesPreferenceKey() }, "kavitaCatalogSeriesKey" to { it.kavitaCatalogSeriesKey() },
    )
    itemSamples().forEachIndexed { index, item ->
        operations.forEach { (name, operation) ->
            out.case("ReadableItem.$name", "item-$index", obj("item" to item)) { operation(item) }
        }
        val key = if (index % 2 == 0) "${item.libraryId}::series:1" else "missing"
        val input = obj("item" to item, "seriesKey" to key)
        out.case("ReadableItem.belongsToSeries", "item-$index", input) { item.belongsToSeries(key) }
    }
    domainIdCases(out)
    catalogLists().forEachIndexed { index, items ->
        val key = "lib:comics::series:$index"
        SourceType.entries.forEach { source ->
            val input = obj("sourceType" to source, "seriesKey" to key, "issues" to items)
            out.case("buildSeriesContainer", "${source.name}-issues-$index", input) { buildSeriesContainer(source, key, items) }
        }
    }
}

private fun domainIdCases(out: FixtureCases) {
    val ids = listOf("", "12", "001", "日本::2")
    SourceType.entries.forEach { source ->
        ids.forEachIndexed { index, id ->
            val input = obj("sourceType" to source, "remoteId" to id)
            out.case("SourceType.remoteLibraryId", "${source.name}-$index", input) { source.remoteLibraryId(id) }
            out.case("SourceType.remoteItemId", "${source.name}-$index", input) { source.remoteItemId(id) }
        }
    }
    val itemIds = SourceType.entries.map { "${it.name.lowercase()}:item:12" } +
        listOf("", " ", "kavita:item:", "KAVITA:item:1", "kavita:series:1", "grimmory:item:日本", "local:item:1", "stump:item:1:2")
    itemIds.forEachIndexed { index, id ->
        out.case("remoteItemSourceType", "id-$index", obj("itemId" to id)) { remoteItemSourceType(id) }
    }
    (TITLES + listOf("lib::1", "lib:東京::2")).forEachIndexed { index, key ->
        SourceType.entries.forEach { source ->
            out.case("seriesContainerId", "${source.name}-key-$index", obj("sourceType" to source, "seriesKey" to key)) {
                seriesContainerId(source, key)
            }
        }
    }
}

private fun alphabetCases(out: FixtureCases) {
    val buckets = listOf(null, "", " ", "1", "#", "a", "A", "b", "Я", "я", "東", "9").mapIndexed { index, text ->
        LibraryAlphabetBucket(text, if (index == 2) 0 else index + 1)
    }
    val inputs = listOf(emptyList(), buckets, buckets.reversed(), buckets + buckets.first()) + buckets.map { listOf(it) }
    inputs.forEachIndexed { index, value ->
        out.case("assembleLibraryAlphabetSections", "buckets-$index", obj("buckets" to value)) {
            assembleLibraryAlphabetSections(value)
        }
    }
}

private fun browseItem(): ReadableItem = catalog()[2].copy(
    bookMetadata = BookMetadata(
        authors = listOf("Frank Herbert", "Лев Толстой"), seriesName = "Dune", publishers = listOf("Ace"),
        genres = listOf("Science Fiction"), tags = listOf("Tokyo", "1930s", "Espionage"), languages = listOf("en", "ja"),
        moods = listOf("tense"), shelves = listOf("Favorites"),
    ),
    comicMetadata = ComicMetadata(
        writers = listOf("frank herbert", "藤本タツキ"), series = "東京", locations = listOf("Tokyo", "Moscow"),
    ),
)

private fun browseCases(out: FixtureCases) {
    LibraryBrowseRow.entries.forEachIndexed { index, row ->
        sortingSamples().forEachIndexed { sortingIndex, sorting ->
            val item = browseItem()
            val status = LibraryReadingStatus.entries.getOrNull(index % 4)
            out.case("ReadableItem.libraryBrowseValues", "${row.name}-$sortingIndex",
                obj("item" to item, "row" to row, "sorting" to sorting, "readingStatus" to status)) {
                item.libraryBrowseValues(row, sorting, status)
            }
        }
    }
    LibraryBrowseRow.entries.forEach { row ->
        val item = catalog()[0].copy(bookMetadata = null, comicMetadata = null)
        out.case("ReadableItem.libraryBrowseValues", "${row.name}-empty",
            obj("item" to item, "row" to row, "sorting" to LibraryTagSorting(), "readingStatus" to null)) {
            item.libraryBrowseValues(row, LibraryTagSorting(), null)
        }
    }
    LibraryReadingStatus.entries.forEach { status ->
        out.case("LibraryReadingStatus.libraryBrowseLabel", status.name, obj("status" to status)) { status.libraryBrowseLabel }
    }
}

private fun panelCases(out: FixtureCases) {
    LibraryFilterPanel.entries.forEach { panel ->
        out.case("LibraryFilterPanel.group", panel.name, obj("panel" to panel)) { panel.group }
    }
    SourceType.entries.forEach { source ->
        val input = obj("sourceType" to source)
        out.case("availableLibraryFilterPanels", source.name, input) { availableLibraryFilterPanels(source) }
        out.case("defaultVisibleLibraryFilterPanels", source.name, input) { defaultVisibleLibraryFilterPanels(source) }
        val preferences = listOf(null, emptyList(), LibraryFilterPanel.entries.reversed(),
            listOf(LibraryFilterPanel.Mood), listOf(LibraryFilterPanel.Pages, LibraryFilterPanel.Format, LibraryFilterPanel.Pages))
        preferences.forEachIndexed { index, panels ->
            out.case("resolveLibraryFilterPanels", "${source.name}-$index", obj("sourceType" to source, "preferredPanels" to panels)) {
                resolveLibraryFilterPanels(source, panels)
            }
        }
    }
}

private fun countryCases(out: FixtureCases) {
    TAG_NAMES.forEachIndexed { index, name ->
        out.case("libraryPlaceCountry", "place-$index", obj("name" to name)) { libraryPlaceCountry(name) }
    }
}

private fun tagKindCases(out: FixtureCases) {
    TAG_NAMES.forEachIndexed { index, tag ->
        out.case("libraryTagGuess", "tag-$index", obj("tag" to tag)) { libraryTagGuess(tag) }
        out.case("libraryPlaceRegionGuess", "tag-$index", obj("name" to tag)) { libraryPlaceRegionGuess(tag) }
        out.case("libraryEraSlot", "tag-$index", obj("tag" to tag)) { libraryEraSlot(tag) }
        out.case("libraryEraPile", "tag-$index", obj("label" to tag)) { libraryEraPile(tag) }
    }
}

private fun rootFacetCases(out: FixtureCases) {
    itemSamples().forEachIndexed { index, item ->
        out.case("ReadableItem.libraryRootFacetEntries", "item-$index", obj("item" to item)) { item.libraryRootFacetEntries() }
    }
}

private fun yearCases(out: FixtureCases) {
    val dates = listOf(null, "", " ", "0001-01-01", "0999", "1000", "9999-12-31", "10000", "1965-08-01", " 2021-05-04 ",
        "2026-11-05T13:42:00+03:00", "2026-11-05T10:42:00.1234567Z", "202", "abcd", "-001", "2021garbage")
    dates.forEachIndexed { index, date ->
        out.case("publishedYearOf", "date-$index", obj("date" to date)) { publishedYearOf(date) }
    }
    listOf(Int.MIN_VALUE, -1, 0, 1, 999, 1000, 1869, 1965, 2026, 9999, 10000, Int.MAX_VALUE).forEach { year ->
        out.case("isPlausiblePublishedYear", "year-$year", obj("year" to year)) { isPlausiblePublishedYear(year) }
    }
}

private fun formatCases(out: FixtureCases) {
    FormatType.entries.forEach { format ->
        out.case("FormatType.isBookReaderFormat", format.name, obj("format" to format)) { format.isBookReaderFormat() }
        out.case("FormatType.isComicReaderFormat", format.name, obj("format" to format)) { format.isComicReaderFormat() }
    }
    out.case("BookReaderFormats", "constant", obj()) { BookReaderFormats }
    out.case("ComicReaderFormats", "constant", obj()) { ComicReaderFormats }
    out.case("AppReadableFormats", "constant", obj()) { AppReadableFormats }
    val types = listOf(null, "", " ", "EPUB", "pdf", ".CbZ", " CBR ", "zip", "RAR", "..pdf", "mobi", "application/pdf", "epub ")
    types.forEachIndexed { index, type ->
        out.case("String?.toReadableFormatTypeOrNull", "type-$index", obj("text" to type)) { type.toReadableFormatTypeOrNull() }
        val extension = types[(index + 3) % types.size]
        val fileName = listOf(null, "Dune.epub", "東京.CBZ", "book", ".pdf", "archive.tar.zip")[index % 6]
        out.case("readableFormatFromTypeOrExtension", "fallback-$index",
            obj("type" to type, "extension" to extension, "fileName" to fileName)) {
            readableFormatFromTypeOrExtension(type, extension, fileName)
        }
    }
}

private fun timestampCases(out: FixtureCases) {
    val texts = listOf(null, "", " ", "2026-11-05T10:42:00Z", "2026-11-05T10:42:00.1234567Z", "2026-11-05T13:42:00+03:00",
        "2026-11-05T05:42:00-05:00", "2026-11-05T10:42:00", "2026-11-05T10:42:00.123456", " 2026-11-05T10:42:00Z ",
        "2024-02-29T23:59:59.999Z", "2025-02-29T12:00:00Z", "2026-12-31T23:59:59Z", "1970-01-01T00:00:00Z",
        "1969-12-31T23:59:59.999Z", "2026-11-05", "2026-11-05 10:42:00", "not a timestamp", "2026-13-01T00:00:00Z")
    texts.forEachIndexed { index, text ->
        out.case("String?.toServerEpochMillisOrNull", "timestamp-$index", obj("text" to text)) { text.toServerEpochMillisOrNull() }
    }
}

private fun dayCases(out: FixtureCases) {
    val dates = listOf("2026-01-01", "2026-12-31", "2025-12-31", "2027-01-01", "2024-02-29", "2000-02-29",
        "2026-03-01", "2026-11-03", "2026-12-07", "1970-01-01")
    val today = LocalDate.of(2026, 12, 7)
    dates.forEach { text ->
        val day = LocalDate.parse(text)
        out.case("shortDayLabel(LocalDate,LocalDate)", text, obj("day" to day, "today" to today)) { shortDayLabel(day, today) }
        ZONES.forEach { zone ->
            val epoch = Instant.parse("${text}T22:30:00Z").toEpochMilli()
            out.case("shortDayLabel(Long,Long,ZoneId)", "$text-$zone",
                obj("epochMillis" to epoch, "nowEpochMillis" to FIXED_NOW, "zone" to zone)) {
                shortDayLabel(epoch, FIXED_NOW, ZoneId.of(zone))
            }
        }
    }
}

private fun sourceCases(out: FixtureCases) {
    SourceType.entries.forEach { source ->
        out.case("SourceType.displayName", source.name, obj("sourceType" to source)) { source.displayName() }
    }
    val items = itemSamples() + listOf(null, -1, 0, 1, 200).map { pages ->
        catalog()[0].copy(sourceType = SourceType.GRIMMORY, format = FormatType.EPUB, pageCount = pages)
    }
    items.forEachIndexed { index, item ->
        out.case("ReadableItem.printedPageCount", "item-$index", obj("item" to item)) { item.printedPageCount() }
    }
}

/** Every scalar fact of each profile; the series policy holds lambdas, so its observable fields are written instead. */
private fun profileCases(out: FixtureCases) {
    SourceType.entries.forEach { source ->
        val profile = source.profile
        out.case("SourceType.profile", source.name, obj("sourceType" to source)) {
            obj(
                "displayName" to profile.displayName,
                "startChoiceLine" to profile.startChoiceLine,
                "defaultServerUrl" to profile.defaultServerUrl,
                "defaultBackupServerUrl" to profile.defaultBackupServerUrl,
                "capabilities" to SourceCapability.entries.filter { it in profile.capabilities },
                "remoteStreamFormats" to FormatType.entries.filter { it in profile.remoteStreamFormats },
                "downloadFormats" to FormatType.entries.filter { it in profile.downloadFormats },
                "supportsManualReadStatus" to profile.supportsManualReadStatus,
                "epubHasPrintedPageCount" to profile.epubHasPrintedPageCount,
                "filterPanels" to profile.filterPanels,
                "localJournalWriteSyncState" to profile.localJournalWriteSyncState,
                "remoteReadingSessionSyncState" to profile.remoteReadingSessionSyncState,
                "libraryGridPagesFromDatabase" to profile.libraryGridPagesFromDatabase,
                "libraryRecomputeOffMain" to profile.libraryRecomputeOffMain,
                "libraryShelvesFromDatabase" to profile.libraryShelvesFromDatabase,
                "newListKind" to profile.newListKind,
                "sharedListsTitle" to profile.sharedListsTitle,
                "sharedListsUsePromotedCount" to profile.sharedListsUsePromotedCount,
                "emptyListsTitle" to profile.emptyListsTitle,
                "seriesGrouping" to profile.seriesGrouping?.let { grouping ->
                    obj(
                        "containerIdPrefix" to grouping.containerIdPrefix,
                        "usesRemoteFileId" to grouping.usesRemoteFileId,
                        "includesLocations" to grouping.includesLocations,
                    )
                },
                "showsSettingsFastSyncAction" to profile.showsSettingsFastSyncAction,
                "serverAssetPathFragments" to profile.serverAssetPathFragments,
                "serverAssetPathPattern" to profile.serverAssetPathPattern,
            )
        }
    }
    out.case("AllLibraryFilterPanels", "all", obj()) { AllLibraryFilterPanels }
}

private fun sourceOrderCases(out: FixtureCases) {
    val k = SourceType.KAVITA
    val g = SourceType.GRIMMORY
    val l = SourceType.LOCAL
    val sources = listOf(emptyList(), SourceType.entries, SourceType.entries.reversed(), listOf(l, g, l, k), listOf(g))
    val orders = listOf(emptyList(), SourceType.entries, listOf(g, l), listOf(l, g, k), listOf(g, g, k))
    sources.forEachIndexed { i, present ->
        orders.forEachIndexed { j, order ->
            out.case("Iterable.inRailOrder", "sources-$i-order-$j", obj("sources" to present, "sourceOrder" to order)) {
                present.inRailOrder(order)
            }
        }
    }
}

private fun seriesRootCases(out: FixtureCases) {
    seriesLists().forEachIndexed { index, items ->
        val input = obj("items" to items)
        SourceType.entries.forEach { grouping ->
            out.case("deriveSeriesGrouping", "${grouping.name}-catalog-$index", obj("sourceType" to grouping, "items" to items)) {
                deriveSeriesGrouping(grouping, items)
            }
        }
        val source = SourceType.entries[index % SourceType.entries.size]
        val sourceItems = items.map { it.copy(sourceType = source) }
        out.case("deriveGridRootsWithMembers", "catalog-$index", obj("sourceType" to source, "sourceItems" to sourceItems)) {
            deriveGridRootsWithMembers(source, sourceItems)
        }
    }
}

private fun seriesLists(): List<List<ReadableItem>> {
    val comic = catalog()[2].copy(sourceType = SourceType.KAVITA, kind = ReadableItemKind.COMIC, remoteFileType = "series:1")
    val issues = listOf(
        comic.copy(id = "issue:2", comicMetadata = ComicMetadata(series = "Saga", tags = listOf("Tokyo"))),
        comic.copy(id = "issue:1", comicMetadata = ComicMetadata(series = "Saga", tags = listOf("War"))),
        comic.copy(id = "issue:3", remoteFileType = "series:2", libraryId = "other"),
    )
    // The same issues on a server without series grouping (Grimmory): never collapsed into a container.
    val grimmory = issues.map { it.copy(sourceType = SourceType.GRIMMORY) }
    return listOf(emptyList(), issues, issues.reversed(), grimmory, grimmory.reversed(), issues.take(1), grimmory.take(1),
        issues + issues.first(), issues + catalog()[3].copy(kind = ReadableItemKind.BOOK), issues + itemSamples()[10],
        grimmory + itemSamples()[11], itemSamples(), issues.map { it.copy(remoteFileType = null) },
        issues.map { it.copy(remoteFileType = "", comicMetadata = null, title = " ") })
}

private fun downloadCases(out: FixtureCases) {
    downloadInputs().forEachIndexed { index, (selected, items) ->
        out.case("resolveRemoteDownloadActionItems", "selection-$index", obj("selectedItem" to selected, "items" to items)) {
            resolveRemoteDownloadActionItems(selected, items)
        }
    }
}

private fun downloadScopeCases(out: FixtureCases) {
    downloadInputs().forEachIndexed { index, (selected, items) ->
        out.case("trackedRemoteDownloadItemIds", "selection-$index", obj("selectedItem" to selected, "items" to items)) {
            trackedRemoteDownloadItemIds(selected, items)
        }
    }
}

private fun downloadInputs(): List<Pair<ReadableItem, List<ReadableItem>>> {
    val issues = seriesLists()[1]
    val grimmory = seriesLists()[3]
    return itemSamples().map { it to catalog() } + listOf(
        buildSeriesContainer(SourceType.KAVITA, "lib:comics::series:1", issues) to issues,
        buildSeriesContainer(SourceType.KAVITA, "missing", issues) to issues,
        issues.first() to (issues + issues.first()),
        grimmory.first() to (grimmory + issues),
        // A container only collects issues of its own server (step 4b): both servers' issues share the key.
        buildSeriesContainer(SourceType.KAVITA, "lib:comics::series:1", issues) to (issues + grimmory),
        buildSeriesContainer(SourceType.KAVITA, "lib:comics::series:1", issues) to (grimmory + issues),
    )
}

private fun pageCases(out: FixtureCases) {
    val counts = listOf(-1, 0, 1, 9, 10, 19, 20, 49, 50, 74, 75, 99, 100, 149, 150, 749, 750, 999, 1000, Int.MAX_VALUE)
    val ranges = listOf(LibraryPageRange(), LibraryPageRange(10, 100), LibraryPageRange(max = 10, includeUnknown = true),
        LibraryPageRange(min = 100), LibraryPageRange(100, 10), LibraryPageRange(10, 10))
    counts.forEachIndexed { index, count ->
        out.case("libraryPageBarIndex", "pages-$count", obj("pageCount" to count)) { libraryPageBarIndex(count) }
        val range = ranges[index % ranges.size]
        out.case("LibraryPageRange.contains", "range-$index", obj("range" to range, "pageCount" to count)) { count in range }
        out.case("LibraryPageRange.matches", "range-$index", obj("range" to range, "pageCount" to count)) { range.matches(count) }
    }
    ranges.forEachIndexed { index, range ->
        out.case("LibraryPageRange.matches", "null-$index", obj("range" to range, "pageCount" to null)) { range.matches(null) }
    }
    itemSamples().forEachIndexed { index, item ->
        out.case("ReadableItem.libraryPageCount", "item-$index", obj("item" to item)) { item.libraryPageCount() }
    }
    catalogLists().forEachIndexed { index, items ->
        val pageCounts = items.associate { it.id to it.libraryPageCount() }
        val histogram = buildLibraryPageHistogram(items) { pageCounts[it.id] }
        out.case("buildLibraryPageHistogram", "items-$index", obj("items" to items, "pageCountById" to pageCounts)) {
            buildLibraryPageHistogram(items) { pageCounts[it.id] }
        }
        out.case("LibraryPageHistogram.hasKnownLengths", "histogram-$index", obj("histogram" to histogram)) { histogram.hasKnownLengths }
    }
    out.case("LibraryPageStops", "constant", obj()) { LibraryPageStops }
}

private fun searchMatchCases(out: FixtureCases) {
    val descriptions = listOf(
        null, "", "Dr. Smith visits Tokyo. War follows!", "Mr. Jones vs. the world? Tokyo awaits.",
        "В лесу живёт ёжик. Он читает книги.", "東京の物語。 新しい世界。", "War warsaw war. Next!", "First line\nTokyo and war.",
        "A quiet road ".repeat(12) + "Tokyo war " + "continues along the river ".repeat(15),
        "Tokyo " + "a long road ".repeat(30), "Nothing to find here.", "A \"Tokyo\" story\\file\twith control\u0001.",
    )
    val queries = listOf("", " ", "Tokyo", "WAR", "ежик", "東京", "war warsaw", "Tokyo missing", "Tokyo war", "Tokyo", "missing", "Tokyo")
    descriptions.forEachIndexed { index, description ->
        val item = catalog()[2].copy(title = "Dune", description = description, comicMetadata = null, bookMetadata = null)
        out.case("librarySearchSnippet", "description-$index", obj("item" to item, "query" to queries[index])) {
            librarySearchSnippet(item, queries[index])
        }
    }
    val metadata = listOf(
        BookMetadata(tags = listOf("Tokyo War"), genres = listOf("Tokyo")), BookMetadata(genres = listOf("Tokyo")),
        BookMetadata(author = "Tokyo"), BookMetadata(seriesName = "Tokyo"), BookMetadata(tags = listOf("WAR Warsaw")),
    )
    metadata.forEachIndexed { index, book ->
        val item = catalog()[0].copy(title = "Dune", bookMetadata = book, description = "Tokyo war.")
        val query = if (index == 4) "war warsaw" else "Tokyo"
        out.case("librarySearchSnippet", "precedence-$index", obj("item" to item, "query" to query)) { librarySearchSnippet(item, query) }
    }
    suggestionCases(out)
}

private fun suggestionCases(out: FixtureCases) {
    val book = catalog()[2].copy(bookMetadata = BookMetadata(
        tags = listOf("War", "War stories", "Cold-war", "World War", "war"), genres = listOf("War"),
        moods = listOf("War weary"), shelves = listOf("War", "World War"),
    ))
    val items = listOf(book, book.copy(id = "second", bookMetadata = BookMetadata(tags = listOf("World War", "War"))))
    val queries = listOf("", " ", "w", "war", "WAR", "world", "cold", "ar", "missing", "Tokyo", "1930", "東京")
    queries.forEachIndexed { index, query ->
        val sorting = sortingSamples()[index % 2]
        val limit = listOf(-1, 0, 1, 6, 20)[index % 5]
        out.case("librarySearchTagSuggestions", "query-$index",
            obj("items" to items, "query" to query, "sorting" to sorting, "limit" to limit)) {
            librarySearchTagSuggestions(items, query, sorting, limit)
        }
    }
    listOf(-1, 0, 1, 2, 6, 20).forEach { limit ->
        out.case("librarySearchTagSuggestions", "ties-$limit",
            obj("items" to items.reversed(), "query" to "war", "sorting" to LibraryTagSorting(), "limit" to limit)) {
            librarySearchTagSuggestions(items.reversed(), "war", LibraryTagSorting(), limit)
        }
    }
}

private fun tagSortingCases(out: FixtureCases) {
    TAG_NAMES.forEachIndexed { index, name ->
        out.case("libraryTagKey", "tag-$index", obj("name" to name)) { libraryTagKey(name) }
        val sorting = sortingSamples()[1]
        val field = LibraryTagField.entries[index % 2]
        val input = obj("sorting" to sorting, "name" to name)
        out.case("LibraryTagSorting.kindOf", "tag-$index", input) { sorting.kindOf(name) }
        out.case("LibraryTagSorting.regionOfTag", "tag-$index", input) { sorting.regionOfTag(name) }
        out.case("LibraryTagSorting.regionOfLocation", "tag-$index", input) { sorting.regionOfLocation(name) }
        out.case("LibraryTagSorting.choiceOf", "tag-$index", obj("sorting" to sorting, "field" to field, "name" to name)) {
            sorting.choiceOf(field, name)
        }
    }
    listOf("Tokyo", "1930s", "Espionage", "Gotham").forEach { name ->
        val sorting = sortingSamples()[1]
        val field = if (name == "Gotham") LibraryTagField.LOCATION else LibraryTagField.TAG
        out.case("LibraryTagSorting.choiceOf", "known-$name", obj("sorting" to sorting, "field" to field, "name" to name)) {
            sorting.choiceOf(field, name)
        }
    }
    tagChangeCases(out)
    tagEntryCases(out)
    catalogLists().forEachIndexed { index, items ->
        val sorting = sortingSamples()[index % 2]
        out.case("libraryTagEntries", "catalog-$index", obj("items" to items, "sorting" to sorting)) { libraryTagEntries(items, sorting) }
    }
}

private fun tagChangeCases(out: FixtureCases) {
    val changes = listOf(
        emptyList(), listOf(LibraryTagSortChange(LibraryTagField.TAG, " Tokyo ", LibraryTagChoice(LibraryTagKind.PLACE))),
        listOf(LibraryTagSortChange(LibraryTagField.TAG, "TOKYO", LibraryTagChoice(LibraryTagKind.THEME, LibraryPlaceRegion.ASIA))),
        listOf(LibraryTagSortChange(LibraryTagField.LOCATION, " Tokyo ", LibraryTagChoice(LibraryTagKind.THEME))),
        listOf(LibraryTagSortChange(LibraryTagField.TAG, "1930s", LibraryTagChoice(LibraryTagKind.ERA, LibraryPlaceRegion.EUROPE))),
        listOf(
            LibraryTagSortChange(LibraryTagField.TAG, "tokyo", LibraryTagChoice(LibraryTagKind.ERA)),
            LibraryTagSortChange(LibraryTagField.TAG, "TOKYO", LibraryTagChoice(LibraryTagKind.PLACE, LibraryPlaceRegion.ASIA)),
            LibraryTagSortChange(LibraryTagField.LOCATION, "Gotham", LibraryTagChoice(LibraryTagKind.PLACE, LibraryPlaceRegion.MADE_UP)),
        ),
    )
    sortingSamples().forEachIndexed { sortingIndex, sorting ->
        changes.forEachIndexed { index, edits ->
            out.case("LibraryTagSorting.with", "changes-$sortingIndex-$index", obj("sorting" to sorting, "changes" to edits)) {
                sorting.with(edits)
            }
            val updated = sorting.with(edits)
            out.case("LibraryTagSorting.hasPlacesOrTimes", "sorting-$sortingIndex-$index", obj("sorting" to updated)) {
                updated.hasPlacesOrTimes
            }
        }
    }
}

private fun tagEntryCases(out: FixtureCases) {
    val choices = listOf(null, LibraryTagChoice(LibraryTagKind.THEME), LibraryTagChoice(LibraryTagKind.ERA),
        LibraryTagChoice(LibraryTagKind.PLACE), LibraryTagChoice(LibraryTagKind.PLACE, LibraryPlaceRegion.ASIA))
    LibraryTagField.entries.forEach { field ->
        choices.forEachIndexed { index, choice ->
            listOf(null, LibraryTagChoice(LibraryTagKind.PLACE, LibraryPlaceRegion.EUROPE)).forEachIndexed { guessIndex, guess ->
                val entry = LibraryTagEntry(field, "Tokyo", index, choice, guess)
                val input = obj("entry" to entry)
                val name = "${field.name}-$index-$guessIndex"
                out.case("LibraryTagEntry.isNew", name, input) { entry.isNew }
                out.case("LibraryTagEntry.shownAs", name, input) { entry.shownAs }
                out.case("LibraryTagEntry.proposed", name, input) { entry.proposed }
                out.case("LibraryTagEntry.acceptChange", name, input) { entry.acceptChange() }
            }
        }
    }
}

private fun filterStates(): List<LibraryFilterState> = listOf(
    LibraryFilterState(), LibraryFilterState(formats = linkedSetOf(FormatType.PDF, FormatType.CBZ)),
    LibraryFilterState(libraries = setOf("lib:comics")), LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
    LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED)), LibraryFilterState(pages = LibraryPageRange(100, 300)),
    LibraryFilterState(pages = LibraryPageRange(includeUnknown = true)), LibraryFilterState(authors = setOf("Frank Herbert")),
    LibraryFilterState(series = setOf("Saga")), LibraryFilterState(publishers = setOf("Vintage")),
    LibraryFilterState(genres = setOf("Adventure")), LibraryFilterState(tags = setOf("Tokyo")),
    LibraryFilterState(languages = setOf("ja")), LibraryFilterState(places = setOf("Japan")),
    LibraryFilterState(times = setOf("1800s")), LibraryFilterState(moods = setOf("tense")),
    LibraryFilterState(tags = setOf("tokyo")), LibraryFilterState(formats = setOf(FormatType.EPUB), authors = setOf("missing")),
    LibraryFilterState(fileLocations = setOf(LibraryFileLocation.SERVER), pages = LibraryPageRange(max = 100, includeUnknown = true)),
    LibraryFilterState(
        formats = setOf(FormatType.CBZ), libraries = setOf("lib:comics"), fileLocations = setOf(LibraryFileLocation.LOCAL),
        readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS), pages = LibraryPageRange(min = 20), authors = setOf("Frank Herbert"),
        series = setOf("Dune"), publishers = setOf("Vintage"), genres = setOf("Adventure"), tags = setOf("Tokyo"),
        languages = setOf("en"), places = setOf("Japan"), times = setOf("1930s"), moods = setOf("tense"),
    ),
)

private class FilterEnvironment(val items: List<ReadableItem>, index: Int) {
    val downloaded = items.filterIndexed { position, _ -> position % 2 == 0 }.mapTo(linkedSetOf()) { it.id }
    val statuses = items.mapIndexed { position, item -> item.id to LibraryReadingStatus.entries.getOrNull(position % 4) }.toMap()
    val pages = items.associate { it.id to if (index % 2 == 0) it.libraryPageCount() else it.pageCount }
    val sorting = sortingSamples()[index % 2]

    fun input(filters: LibraryFilterState): JsonObject = obj(
        "items" to items, "filters" to filters, "downloadedRemoteItemIds" to downloaded,
        "readingStatusById" to statuses, "pageCountById" to pages, "sorting" to sorting,
    )

    fun contextual(filters: LibraryFilterState): LibraryFilterFacets = buildContextualLibraryFilterFacets(
        items, filters, downloaded, { statuses[it.id] }, { pages[it.id] }, sorting::kindOf,
    )

    fun tagged(filters: LibraryFilterState): LibraryFilterFacets = buildLibraryTagFilterFacets(
        items, filters, sorting::kindOf, downloaded, { statuses[it.id] }, { pages[it.id] },
    )
}

private fun filterCases(out: FixtureCases) {
    filterStates().forEachIndexed { index, filters ->
        val environment = FilterEnvironment(if (index == 0) emptyList() else catalog(), index)
        val input = environment.input(filters)
        out.case("LibraryFilterState.isEmpty", "state-$index", obj("filters" to filters)) { filters.isEmpty }
        out.case("applyLibraryFilters", "filters-$index", input) {
            applyLibraryFilters(environment.items, filters, environment.downloaded,
                { environment.statuses[it.id] }, { environment.pages[it.id] })
        }
        out.case("buildContextualLibraryFilterFacets", "filters-$index", input) { environment.contextual(filters) }
        out.case("buildLibraryTagFilterFacets", "filters-$index", input) { environment.tagged(filters) }
        val base = buildLibraryFilterFacets(environment.items, environment.downloaded)
        val tagged = environment.tagged(filters)
        out.case("buildLibraryFilterFacets", "catalog-$index",
            obj("items" to environment.items, "downloadedRemoteItemIds" to environment.downloaded)) {
            buildLibraryFilterFacets(environment.items, environment.downloaded)
        }
        out.case("LibraryFilterFacets.withTagFacets", "merge-$index", obj("facets" to base, "tagged" to tagged)) {
            base.withTagFacets(tagged)
        }
        out.case("LibraryFilterFacets.isEmpty", "facets-$index", obj("facets" to tagged)) { tagged.isEmpty }
        val visible = LibraryFilterPanel.entries.filterIndexed { position, _ -> position % 3 == index % 3 }
        out.case("LibraryFilterState.visibleInPanels", "panels-$index", obj("filters" to filters, "visiblePanels" to visible)) {
            filters.visibleInPanels(visible)
        }
    }
    filterChipCases(out)
    filterSearchCases(out)
    sortCases(out)
    filterMetadataCases(out)
}

private fun filterChipCases(out: FixtureCases) {
    val chips = LibraryBrowseRow.entries.map { LibraryBrowseChip(it, "Tokyo") } +
        LibraryReadingStatus.entries.map { LibraryBrowseChip(LibraryBrowseRow.READING, it.libraryBrowseLabel) } +
        listOf(LibraryBrowseChip(LibraryBrowseRow.READING, "finished"), LibraryBrowseChip(LibraryBrowseRow.SET_IN, ""))
    chips.forEachIndexed { index, chip ->
        val filters = filterStates().last()
        out.case("LibraryBrowseChip.filterPanel", "chip-$index", obj("chip" to chip)) { chip.filterPanel }
        out.case("LibraryFilterState.filteringBy", "chip-$index", obj("filters" to filters, "chip" to chip)) { filters.filteringBy(chip) }
    }
}

private fun filterMetadataCases(out: FixtureCases) {
    itemSamples().forEachIndexed { index, item ->
        val metadata = item.facetMetadata()
        val sorting = sortingSamples()[index % 2]
        val input = obj("metadata" to metadata, "sorting" to sorting)
        out.case("ReadableItemFacetMetadata.libraryFilterPlaces", "metadata-$index", input) {
            metadata.libraryFilterPlaces(sorting::kindOf)
        }
        out.case("ReadableItemFacetMetadata.libraryFilterTimes", "metadata-$index", input) { metadata.libraryFilterTimes(sorting::kindOf) }
    }
    val authors = listOf("", " ", "Frank Herbert", " Herbert ", "Лев Толстой", "藤本タツキ", "Anne de Vries", "Ludwig van Beethoven",
        "Ursula K. Le Guin", "Leonardo da Vinci", "  A\tB\nC  ", "Alexandre Dumas", "Charles DE Gaulle", "Mary van der Meer")
    authors.forEachIndexed { index, author ->
        out.case("String.authorFacetKey", "author-$index", obj("text" to author)) { author.authorFacetKey() }
    }
}

private fun filterSearchCases(out: FixtureCases) {
    val queries = listOf("", " ", "Dune", "dun", "vol 2", "война мир", "ежик", "東京", "war", "Tokyo", "Frank", "missing")
    val items = catalog() + listOf(catalog()[2].copy(id = "tie-a"), catalog()[2].copy(id = "tie-z", title = "dune"))
    queries.forEachIndexed { index, query ->
        listOf("default", "idDescending", "preserveInputOrder").forEach { policy ->
            val comparator = if (policy == "idDescending") compareByDescending<ReadableItem> { it.id } else null
            out.case("applyLibrarySearch", "query-$index-$policy",
                obj("items" to items, "query" to query, "tieBreaker" to if (comparator == null) null else "idDescending",
                    "preserveInputOrder" to (policy == "preserveInputOrder"))) {
                applyLibrarySearch(items, query, comparator, policy == "preserveInputOrder")
            }
        }
    }
}

private fun sortCases(out: FixtureCases) {
    LibrarySortMode.entries.forEach { mode ->
        listOf(catalog(), catalog().reversed(), catalogLists().last(), emptyList()).forEachIndexed { index, items ->
            val lastRead = items.take(6).associate { it.id to FIXED_NOW }
            val pages = items.associate { it.id to it.libraryPageCount() }
            // One list both ways is enough: the other lists only vary the input.
            listOf(false, true).take(if (index == 0) 2 else 1).forEach { reversed ->
                val input = obj(
                    "items" to items, "sortMode" to mode, "lastReadAtEpochMillisByItemId" to lastRead,
                    "pageCountById" to pages, "reversed" to reversed,
                )
                out.case("applyLibrarySort", "${mode.name}-$index" + if (reversed) "-reversed" else "", input) {
                    applyLibrarySort(items, mode, lastRead, pageCountOf = { pages[it.id] }, reversed = reversed)
                }
            }
        }
        listOf(catalog()[0], catalog()[2], catalog()[5], catalog()[7], catalog()[9]).forEachIndexed { index, item ->
            val input = obj("item" to item, "sortMode" to mode)
            out.case("ReadableItem.libraryAlphabetKey", "${mode.name}-$index", input) { item.libraryAlphabetKey(mode) }
            out.case("ReadableItem.librarySortIndexKey", "${mode.name}-$index", input) { item.librarySortIndexKey(mode) }
        }
    }
}

private fun facetCountCases(out: FixtureCases) {
    val counts = filterStates().mapIndexed { index, state -> FilterEnvironment(catalog(), index).contextual(state).counts }
    (listOf(LibraryFilterFacetCounts()) + counts).forEachIndexed { index, value ->
        out.case("LibraryFilterFacetCounts.isEmpty", "counts-$index", obj("counts" to value)) { value.isEmpty }
    }
    LibraryFilterPanel.entries.forEachIndexed { index, panel ->
        listOf("Tokyo", "MISSING").forEach { value ->
            val count = populatedFacetCounts(index)
            out.case("LibraryFilterFacetCounts.countOf", "${panel.name}-$value",
                obj("counts" to count, "panel" to panel, "value" to value)) {
                count.countOf(panel, value)
            }
        }
    }
}

/** The heading's menu: filters to view and back. Kavita offers every view, a local library the fewest. */
private fun viewCases(out: FixtureCases) {
    val states = viewFilterStates()
    val views = listOf(
        LibraryView.All, LibraryView.InProgress, LibraryView.NotStarted, LibraryView.OnThisDevice, LibraryView.Library("lib:books"),
    )
    views.forEach { view -> out.case("LibraryView.filterPanel", view.toString(), obj("view" to view)) { view.filterPanel } }
    SourceType.entries.forEach { source ->
        listOf(emptyList(), listOf("lib:books"), listOf("lib:books", "lib:comics")).forEach { ids ->
            out.case("libraryViews", "${source.name}-${ids.size}", obj("source" to source, "libraryIds" to ids)) {
                libraryViews(source, ids)
            }
        }
        states.forEachIndexed { index, filters ->
            out.case("LibraryFilterState.libraryView", "${source.name}-$index", obj("filters" to filters, "source" to source)) {
                filters.libraryView(source)
            }
        }
    }
    listOf(SourceType.LOCAL, SourceType.KAVITA).forEach { source ->
        states.forEachIndexed { index, filters ->
            libraryViews(source, listOf("lib:books", "lib:comics")).forEach { view ->
                out.case("LibraryFilterState.withView", "${source.name}-$index-$view",
                    obj("filters" to filters, "view" to view, "source" to source)) { filters.withView(view, source) }
            }
        }
    }
    val environment = FilterEnvironment(catalog(), 0)
    out.case("countLibraryViews", "catalog", obj("items" to environment.items,
        "downloadedRemoteItemIds" to environment.downloaded, "readingStatusById" to environment.statuses)) {
        countLibraryViews(environment.items, environment.downloaded) { environment.statuses[it.id] }
    }
}

private fun viewFilterStates(): List<LibraryFilterState> = listOf(
    LibraryFilterState(),
    LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS)),
    LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.FINISHED), genres = setOf("Adventure")),
    LibraryFilterState(readingStatuses = linkedSetOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.IN_PROGRESS)),
    LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL), authors = setOf("Frank Herbert")),
    LibraryFilterState(fileLocations = setOf(LibraryFileLocation.SERVER)),
    LibraryFilterState(libraries = setOf("lib:comics")),
    LibraryFilterState(libraries = linkedSetOf("lib:books", "lib:comics")),
    LibraryFilterState(
        readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED), fileLocations = setOf(LibraryFileLocation.LOCAL),
        libraries = setOf("lib:comics"), pages = LibraryPageRange(min = 100),
    ),
)

private fun ruleSamples(): List<ListRule> {
    val byField = ListRuleField.entries.map { field ->
        when (field.values) {
            ListRuleValues.Names -> ListRule(field, ListRuleOperator.AnyOf, listOf("Tokyo", "Dune", "EPUB", "GRIMMORY", "lib:comics"))
            ListRuleValues.ReadingStatus -> ListRule(field, ListRuleOperator.AnyOf, listOf("FINISHED", "IN_PROGRESS"))
            ListRuleValues.Number -> ListRule(field, ListRuleOperator.Between, low = 20, high = 300)
            ListRuleValues.Year -> ListRule(field, ListRuleOperator.Between, low = 1965, high = 2021)
            ListRuleValues.Time -> ListRule(field, ListRuleOperator.InLast, low = 1, unit = ListRuleTimeUnit.Days)
            ListRuleValues.YesNo -> ListRule(field, ListRuleOperator.Is)
        }
    }
    return byField + listOf(
        ListRule(ListRuleField.Tag, ListRuleOperator.AnyOf),
        ListRule(ListRuleField.Tag, ListRuleOperator.AllOf, listOf(" TOKYO ", "1930s")),
        ListRule(ListRuleField.Tag, ListRuleOperator.AllOf),
        ListRule(ListRuleField.Tag, ListRuleOperator.NoneOf, listOf("missing")),
        ListRule(ListRuleField.Tag, ListRuleOperator.NoneOf),
        ListRule(ListRuleField.Pages, ListRuleOperator.Under, high = 100),
        ListRule(ListRuleField.Pages, ListRuleOperator.Over, low = 100),
        ListRule(ListRuleField.Pages, ListRuleOperator.Between, low = 100, high = 100),
        ListRule(ListRuleField.Pages, ListRuleOperator.Between, low = 300, high = 20),
        ListRule(ListRuleField.Pages, ListRuleOperator.Under),
        ListRule(ListRuleField.Published, ListRuleOperator.Under, high = 2021),
        ListRule(ListRuleField.Published, ListRuleOperator.Over, low = 1965),
        ListRule(ListRuleField.LastRead, ListRuleOperator.NotInLast, low = 2, unit = ListRuleTimeUnit.Weeks),
        ListRule(ListRuleField.Added, ListRuleOperator.InLast, low = 0, unit = ListRuleTimeUnit.Months),
        ListRule(ListRuleField.LastRead, ListRuleOperator.InLast, low = -1, unit = ListRuleTimeUnit.Days),
        ListRule(ListRuleField.LastRead, ListRuleOperator.InLast, low = 1),
        ListRule(ListRuleField.Downloaded, ListRuleOperator.IsNot),
        ListRule(ListRuleField.Tag, ListRuleOperator.AnyOf, listOf("Москва, Россия", "東京|日本", "a+b%", "line\nnext")),
        ListRule(ListRuleField.Author, ListRuleOperator.AllOf, listOf("Фёдор Достоевский", "федор достоевский")),
        ListRule(ListRuleField.Pages, ListRuleOperator.Between),
    )
}

private fun ruleSets(): List<ListRules> {
    val rules = ruleSamples()
    return listOf(
        ListRules(), ListRules(matchAll = false), ListRules(groups = listOf(ListRuleGroup())),
        ListRules(rules = rules.take(4)), ListRules(matchAll = false, rules = rules.take(4)),
        ListRules(groups = listOf(ListRuleGroup(true, rules.take(3)), ListRuleGroup(false, rules.takeLast(3)))),
        ListRules(rules = rules.takeLast(2), groups = listOf(ListRuleGroup(false, rules.take(2)))),
        ListRules(rules = listOf(ListRule(ListRuleField.Library, ListRuleOperator.AnyOf, listOf("lib:comics")))),
        ListRules(rules = listOf(ListRule(ListRuleField.Source, ListRuleOperator.AnyOf, listOf("LOCAL")))),
        ListRules(groups = listOf(ListRuleGroup(rules = listOf(ListRule(ListRuleField.Downloaded, ListRuleOperator.Is))))),
        ListRules(rules = listOf(rules[0], rules[0])), ListRules(rules = rules),
    )
}

private fun listRuleCases(out: FixtureCases) {
    ruleSamples().forEachIndexed { index, rule ->
        val input = obj("rule" to rule, "valueLabelPolicy" to "field.valueLabel")
        out.case("ListRule.isComplete", "rule-$index", obj("rule" to rule)) { rule.isComplete }
        out.case("ListRule.summary", "rule-$index", input) { rule.summary() }
        out.case("ListRule.pill", "rule-$index", input) { rule.pill() }
        val item = catalog()[index % catalog().size]
        val status = LibraryReadingStatus.entries[index % 3]
        val lastRead = listOf(null, 0L, FIXED_NOW, FIXED_NOW - 86400000L, FIXED_NOW - 86400001L)[index % 5]
        val downloaded = index % 2 == 0
        val context = ListRuleContext(FIXED_NOW, { status }, { lastRead }, { downloaded })
        out.case("ListRule.matches", "rule-$index", obj("rule" to rule, "item" to item, "nowEpochMillis" to FIXED_NOW,
            "readingStatus" to status, "lastReadAtEpochMillis" to lastRead, "isDownloaded" to downloaded)) {
            rule.matches(item, context)
        }
    }
    ruleFieldCases(out)
    ruleSetCases(out)
    decodeRuleCases(out)
    filterRuleCases(out)
}

private fun ruleFieldCases(out: FixtureCases) {
    ListRuleField.entries.forEachIndexed { index, field ->
        val item = catalog()[index % catalog().size]
        val metadata = item.facetMetadata()
        out.case("ListRuleField.namesOf", field.name, obj("field" to field, "item" to item, "facets" to metadata)) {
            field.namesOf(item, metadata)
        }
        out.case("ListRuleField.operators", field.name, obj("field" to field)) { field.operators() }
        listOf("FINISHED", "unknown").forEach { value ->
            out.case("ListRuleField.valueLabel", "${field.name}-$value", obj("field" to field, "value" to value)) {
                field.valueLabel(value)
            }
        }
    }
    ListRuleOperator.entries.forEach { operator ->
        listOf(ListRuleField.Pages, ListRuleField.Published).forEach { field ->
            out.case("ListRuleOperator.label", "${operator.name}-${field.name}", obj("operator" to operator, "field" to field)) {
                operator.label(field)
            }
        }
    }
    listOf("NOT_STARTED", "IN_PROGRESS", "KAVITA", "GRIMMORY", "STUMP", "LOCAL").forEachIndexed { index, value ->
        val field = if (index < 2) ListRuleField.Status else ListRuleField.Source
        out.case("ListRuleField.valueLabel", "enum-$value", obj("field" to field, "value" to value)) { field.valueLabel(value) }
    }
    val rule = ListRule(ListRuleField.Tag, ListRuleOperator.AnyOf, listOf("Tokyo", "Moscow", "東京"))
    val labels = linkedMapOf("Tokyo" to "東京", "Moscow" to "Москва", "東京" to "Japan")
    val input = obj("rule" to rule, "valueLabelPolicy" to "mapOrIdentity", "valueLabels" to labels)
    out.case("ListRule.summary", "custom-labels", input) { rule.summary { labels[it] ?: it } }
    out.case("ListRule.pill", "custom-labels", input) { rule.pill { labels[it] ?: it } }
}

private fun ruleSetCases(out: FixtureCases) {
    ruleSets().forEachIndexed { index, rules ->
        val input = obj("rules" to rules)
        out.case("ListRules.isEmpty", "rules-$index", input) { rules.isEmpty }
        out.case("ListRules.allRules", "rules-$index", input) { rules.allRules }
        out.case("ListRules.fitsMagicShelf", "rules-$index", input) { rules.fitsMagicShelf }
        out.case("ListRules.encode", "rules-$index", input) { rules.encode() }
        val item = catalog()[index % catalog().size]
        val status = LibraryReadingStatus.entries[index % 3]
        val lastRead = if (index % 2 == 0) FIXED_NOW - 86400000L else null
        val downloaded = index % 2 == 0
        val context = ListRuleContext(FIXED_NOW, { status }, { lastRead }, { downloaded })
        out.case("ListRules.matches", "rules-$index", obj("rules" to rules, "item" to item, "nowEpochMillis" to FIXED_NOW,
            "readingStatus" to status, "lastReadAtEpochMillis" to lastRead, "isDownloaded" to downloaded)) { rules.matches(item, context) }
    }
}

private fun decodeRuleCases(out: FixtureCases) {
    val texts = ruleSets().map { it.encode() } + listOf(
        null, "", " ", "formats=EPUB", "rules=1\nmatch=any", "rules=999\nmatch=unexpected\nunknown=value",
        "rules=2\nrule=Tag|AnyOf|Tokyo||", "rules=2\nrule=Unknown|AnyOf|Tokyo|||",
        "rules=2\nrule=Tag|Unknown|Tokyo|||", "rules=2\nrule=Tag|AnyOf|bad%|||",
        "rules=2\nrule=Tag|AnyOf|%E6%9D%B1%E4%BA%AC,War+stories|||",
        "rules=2\nrule=Pages|Between||oops|100|Unknown", "rules=2\ngroup=all\nrule=Tag|AnyOf|Tokyo|||",
        "rules=2\nend\ngroup=any\nend", "\nrules=2\r\nmatch=any\r\nrule=Source|AnyOf|LOCAL|||\r\n",
    )
    texts.forEachIndexed { index, text ->
        out.case("decodeListRules", "text-$index", obj("text" to text)) { decodeListRules(text) }
    }
}

private fun filterRuleCases(out: FixtureCases) {
    val items = catalog()
    filterStates().forEachIndexed { index, filters ->
        val source = SourceType.entries[index % SourceType.entries.size]
        val placeTags = filters.places.associateWith { libraryPlaceTags(it, items) }
        val timeTags = filters.times.associateWith { libraryTimeTags(it, items) }
        out.case("LibraryFilterState.toListRules", "filters-$index",
            obj("filters" to filters, "sourceType" to source, "placeTags" to placeTags, "timeTags" to timeTags)) {
            filters.toListRules(source, { placeTags[it].orEmpty() }, { timeTags[it].orEmpty() })
        }
    }
    TAG_NAMES.forEachIndexed { index, value ->
        out.case("libraryPlaceTags", "place-$index", obj("place" to value, "items" to items)) { libraryPlaceTags(value, items) }
        out.case("libraryTimeTags", "time-$index", obj("time" to value, "items" to items)) { libraryTimeTags(value, items) }
    }
}

private fun journalEvent(index: Int): JournalReadingEvent {
    val item = catalog()[index % catalog().size]
    return JournalReadingEvent(
        id = "event:$index", itemId = item.id, sourceType = item.sourceType, libraryId = item.libraryId, itemTitle = item.title,
        coverUrl = item.coverUrl, itemKind = item.kind, format = item.format,
        eventType = JournalReadingEventType.entries[index % JournalReadingEventType.entries.size],
        fromPercent = listOf(null, 0.0, 0.25)[index % 3], toPercent = listOf(null, 0.0, 0.3333, 1.0, 1.2)[index % 5],
        fromPage = null, toPage = listOf(null, 0, 1, 24)[index % 4], pageCount = item.pageCount,
        occurredAtEpochMillis = FIXED_NOW - (index % 4) * 86400000L + (index % 3) * 3600000L,
        remoteEventId = "remote:$index", remoteUpdatedAtEpochMillis = FIXED_NOW, syncState = SyncState.entries[index % 5],
    )
}

private fun journalSession(index: Int): JournalReadingSession {
    val item = catalog()[index % catalog().size]
    return JournalReadingSession(
        id = "session:$index", itemId = item.id, sourceType = item.sourceType, libraryId = item.libraryId, itemTitle = item.title,
        coverUrl = item.coverUrl, itemKind = item.kind, format = item.format, mediaType = item.journalMediaType(),
        startedAtEpochMillis = FIXED_NOW - 600000L, endedAtEpochMillis = FIXED_NOW + index % 3,
        durationMillis = listOf(-1L, 0L, 299999L, 300000L, 600000L)[index % 5],
        fromPercent = listOf(null, 0.0, 0.5)[index % 3], toPercent = listOf(null, 0.0, 0.02, 0.75)[index % 4],
        fromPage = null, toPage = index, pageCount = item.pageCount, remoteSessionId = "remote:$index",
        remoteUpdatedAtEpochMillis = FIXED_NOW, syncState = SyncState.entries[index % 5],
    )
}

private fun journalEntry(index: Int): ItemJournalEntry = catalog()[index % catalog().size].toJournalEntry(
    rating = listOf(null, -1, 0, 1, 5, 10, 11)[index % 7], reviewText = TITLES[index % TITLES.size],
    reviewedAtEpochMillis = if (index % 2 == 0) FIXED_NOW else null, updatedAtEpochMillis = FIXED_NOW + index,
)

private fun journalRef(index: Int): JournalItemRef {
    val item = catalog()[index % catalog().size]
    return JournalItemRef(
        itemId = item.id, sourceType = item.sourceType, libraryId = item.libraryId, itemTitle = item.title,
        itemPrimaryText = listOf(null, "", " ", "Saga", item.title)[index % 5],
        itemSecondaryText = listOf(null, "", " ", "Saga", "Volume 2", item.title)[index % 6],
        coverUrl = item.coverUrl, itemKind = item.kind, format = item.format,
    )
}

private fun finishedEventCases(out: FixtureCases) {
    itemSamples().forEachIndexed { index, item ->
        val source = item.sourceType.name.lowercase()
        val percent = listOf(-0.2, 0.0, 0.5, 1.0, 1.2)[index % 5]
        val page = listOf(null, -1, 0, 1, 100)[index % 5]
        out.case("ReadableItem.finishedProgressJournalEvent", "item-$index", obj("item" to item, "sourceKey" to source,
            "occurredAtEpochMillis" to FIXED_NOW, "toPercent" to percent, "toPage" to page)) {
            item.finishedProgressJournalEvent(source, FIXED_NOW, percent, page)
        }
    }
}

private fun journalCases(out: FixtureCases) {
    itemSamples().forEachIndexed { index, item ->
        out.case("classifyJournalMedia", "item-$index",
            obj("sourceType" to item.sourceType, "itemKind" to item.kind, "format" to item.format)) {
            classifyJournalMedia(item.sourceType, item.kind, item.format)
        }
        out.case("ReadableItem.journalMediaType", "item-$index", obj("item" to item)) { item.journalMediaType() }
    }
    journalConversionCases(out)
    journalSummaryCases(out)
    journalSnapshotCases(out)
    periodCases(out)
}

private fun journalConversionCases(out: FixtureCases) {
    (0 until 14).forEach { index ->
        val item = catalog()[index % catalog().size]
        val ref = journalRef(index)
        val rating = listOf(null, -1, 0, 1, 5, 10, 11)[index % 7]
        val review = TITLES[index % TITLES.size]
        val reviewedAt = if (index % 2 == 0) FIXED_NOW else null
        val itemInput = obj("item" to item, "rating" to rating, "reviewText" to review,
            "reviewedAtEpochMillis" to reviewedAt, "updatedAtEpochMillis" to FIXED_NOW)
        val refInput = obj("item" to ref, "rating" to rating, "reviewText" to review,
            "reviewedAtEpochMillis" to reviewedAt, "updatedAtEpochMillis" to FIXED_NOW)
        out.case("ReadableItem.toJournalEntry", "item-$index", itemInput) { item.toJournalEntry(rating, review, reviewedAt, FIXED_NOW) }
        out.case("JournalItemRef.toJournalEntry", "ref-$index", refInput) { ref.toJournalEntry(rating, review, reviewedAt, FIXED_NOW) }
        val event = journalEvent(index)
        val session = journalSession(index)
        val entry = journalEntry(index)
        out.case("JournalReadingEvent.toItemRef", "event-$index", obj("event" to event)) { event.toItemRef() }
        out.case("JournalReadingSession.toItemRef", "session-$index", obj("session" to session)) { session.toItemRef() }
        out.case("ItemJournalEntry.toItemRef", "entry-$index", obj("entry" to entry)) { entry.toItemRef() }
        out.case("JournalItemRef.displayTitle", "ref-$index", obj("item" to ref)) { ref.displayTitle }
        out.case("JournalItemRef.displaySubtitle", "ref-$index", obj("item" to ref)) { ref.displaySubtitle }
        val row = JournalFacetRow("Tokyo", List(index) { "item:${it % 3}" })
        out.case("JournalFacetRow.count", "row-$index", obj("row" to row)) { row.count }
    }
}

private fun journalSummaries(): List<JournalItemSummary> {
    val ref = journalRef(2)
    val start = journalEvent(0).copy(itemId = ref.itemId, occurredAtEpochMillis = FIXED_NOW - 86400000L)
    val finish = journalEvent(2).copy(itemId = ref.itemId, occurredAtEpochMillis = FIXED_NOW)
    val continued = journalEvent(1).copy(itemId = ref.itemId, occurredAtEpochMillis = FIXED_NOW - 3600000L)
    val eventLists = listOf(
        emptyList(), listOf(start), listOf(finish), listOf(continued), listOf(finish, start, continued),
        listOf(finish, finish.copy(id = "earlier-finish", occurredAtEpochMillis = FIXED_NOW - 86400000L)),
        listOf(continued, continued.copy(id = "same-day", occurredAtEpochMillis = FIXED_NOW - 7200000L)),
        listOf(continued, continued.copy(id = "next-day", occurredAtEpochMillis = FIXED_NOW + 3600000L)),
        listOf(start, start.copy(id = "earlier-start", occurredAtEpochMillis = FIXED_NOW - 172800000L)),
        listOf(continued.copy(toPage = null, toPercent = 0.3333)),
        listOf(continued.copy(toPage = 20, pageCount = null, toPercent = 0.5)),
        listOf(continued.copy(toPage = null, toPercent = null)),
    )
    return eventLists.mapIndexed { index, events ->
        val sessions = if (index % 3 == 0) emptyList() else listOf(
            journalSession(index).copy(itemId = ref.itemId), journalSession(index + 1).copy(itemId = ref.itemId),
            journalSession(index).copy(id = "tied-session", itemId = ref.itemId),
        )
        JournalItemSummary(ref, events, sessions, entry = if (index % 2 == 0) null else journalEntry(index))
    }
}

private fun journalSummaryCases(out: FixtureCases) {
    val properties: Map<String, (JournalItemSummary) -> Any?> = linkedMapOf(
        "startedAtEpochMillis" to { it.startedAtEpochMillis }, "finishedAtEpochMillis" to { it.finishedAtEpochMillis },
        "lastActivityAtEpochMillis" to { it.lastActivityAtEpochMillis }, "continuedDatesEpochMillis" to { it.continuedDatesEpochMillis },
        "isFinished" to { it.isFinished }, "totalReadingTimeMillis" to { it.totalReadingTimeMillis },
        "sessionCount" to { it.sessionCount }, "latestSession" to { it.latestSession }, "latestProgressLabel" to { it.latestProgressLabel },
    )
    ZONES.forEach { zone ->
        inDefaultZone(zone) {
            journalSummaries().forEachIndexed { index, summary ->
                properties.forEach { (property, read) ->
                    out.case("JournalItemSummary.$property", "summary-$index-$zone", obj("summary" to summary, "zone" to zone)) {
                        read(summary)
                    }
                }
                val start = FIXED_NOW - 86400000L
                val end = if (index % 2 == 0) FIXED_NOW else FIXED_NOW + 1
                out.case("JournalItemSummary.finishedAtWithin", "summary-$index-$zone",
                    obj("summary" to summary, "startEpochMillis" to start, "endEpochMillis" to end, "zone" to zone)) {
                    summary.finishedAtWithin(start, end)
                }
            }
        }
    }
}

private fun journalSnapshotCases(out: FixtureCases) {
    (0 until 12).forEach { index ->
        val entries = (0 until index).map(::journalEntry)
        val snapshot = JournalSnapshot(entries = entries + entries.take(1).map { it.copy(reviewText = "last wins") })
        out.case("JournalSnapshot.entryByItemId", "snapshot-$index", obj("snapshot" to snapshot)) { snapshot.entryByItemId }
    }
}

private fun periodCases(out: FixtureCases) {
    val dates = listOf("2026-12-07T00:00:00Z", "2026-12-31T22:30:00Z", "2026-01-31T23:59:59Z", "2024-02-29T12:00:00Z",
        "2026-04-30T21:00:00Z", "2025-12-31T23:59:59Z", "2000-02-29T00:00:00Z")
    ZONES.forEach { zone ->
        inDefaultZone(zone) {
            JournalPeriod.entries.forEach { period ->
                dates.forEachIndexed { index, date ->
                    val now = Instant.parse(date).toEpochMilli()
                    out.case("periodBounds", "${period.name}-$index-$zone",
                        obj("period" to period, "nowEpochMillis" to now, "zone" to zone)) {
                        periodBounds(period, now)
                    }
                }
            }
        }
    }
}

private fun inDefaultZone(zone: String, block: () -> Unit) {
    val previous = TimeZone.getDefault()
    try {
        TimeZone.setDefault(TimeZone.getTimeZone(zone))
        block()
    } finally {
        TimeZone.setDefault(previous)
    }
}

private fun paceCases(out: FixtureCases) {
    val session = journalSession(4).copy(itemId = "book", durationMillis = 300000L, fromPercent = 0.0, toPercent = 0.02)
    val sessions = listOf(
        emptyList(), listOf(session), listOf(session.copy(durationMillis = 299999L)), listOf(session.copy(toPercent = 0.019)),
        listOf(session.copy(toPercent = 0.5)), listOf(session.copy(fromPercent = null)), listOf(session.copy(toPercent = null)),
        listOf(session.copy(fromPercent = 0.5, toPercent = 0.2)), listOf(session.copy(fromPercent = 0.2, toPercent = 0.2)),
        listOf(session.copy(durationMillis = 0)), listOf(session.copy(durationMillis = -1)), listOf(session.copy(itemId = "other")),
        listOf(session, session.copy(id = "second", fromPercent = 0.02, toPercent = 0.04)),
        listOf(session.copy(durationMillis = 150000L, toPercent = 0.01),
            session.copy(id = "second", durationMillis = 150000L, toPercent = 0.01)),
        listOf(session, session.copy(itemId = "other"), session.copy(durationMillis = -1)),
    )
    sessions.forEachIndexed { index, values ->
        val snapshot = JournalSnapshot(sessions = values)
        out.case("JournalSnapshot.readingTimeLeftMillis", "sessions-$index",
            obj("snapshot" to snapshot, "itemId" to "book", "fraction" to 0.5f)) { snapshot.readingTimeLeftMillis("book", 0.5f) }
    }
    listOf(-1f, 0f, 0.1f, 0.333f, 0.5f, 0.99f, 1f, 1.2f).forEachIndexed { index, fraction ->
        val snapshot = JournalSnapshot(sessions = listOf(session))
        out.case("JournalSnapshot.readingTimeLeftMillis", "fraction-$index",
            obj("snapshot" to snapshot, "itemId" to "book", "fraction" to fraction)) { snapshot.readingTimeLeftMillis("book", fraction) }
    }
}

private fun populatedFacetCounts(seed: Int): LibraryFilterFacetCounts = LibraryFilterFacetCounts(
    libraries = linkedMapOf("tokyo" to seed + 1), authors = linkedMapOf("tokyo" to seed + 2),
    series = linkedMapOf("tokyo" to seed + 3), publishers = linkedMapOf("tokyo" to seed + 4),
    genres = linkedMapOf("tokyo" to seed + 5), tags = linkedMapOf("tokyo" to seed + 6),
    languages = linkedMapOf("tokyo" to seed + 7), places = linkedMapOf("tokyo" to seed + 8),
    times = linkedMapOf("tokyo" to seed + 9), moods = linkedMapOf("tokyo" to seed + 10),
)
