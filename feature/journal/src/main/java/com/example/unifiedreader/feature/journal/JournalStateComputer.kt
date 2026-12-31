package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.facetMetadata
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.journal.classifyJournalMedia
import com.example.unifiedreader.journal.journalMediaType
import java.util.Calendar
import java.util.Locale

class JournalStateComputer(
    private val nowEpochMillis: () -> Long = System::currentTimeMillis,
) {
    fun snapshot(
        events: List<JournalReadingEvent>,
        sessions: List<JournalReadingSession> = emptyList(),
        entries: List<ItemJournalEntry>,
        catalogItemsById: Map<String, ReadableItem> = emptyMap(),
        sourceOrder: List<SourceType> = SourceType.entries.toList(),
    ): JournalSnapshot {
        val finishedOncePerRead = JournalPerfLog.measure("normalize", events.size) { events.withFinishesOncePerRead() }
        val reading = countedReading(finishedOncePerRead, sessions)
        val summaries = JournalPerfLog.measure("summaries", catalogItemsById.size) {
            computeItemSummaries(finishedOncePerRead, sessions, entries, catalogItemsById)
        }
        val catalog = summaries.catalogByJournalId()
        val now = nowEpochMillis()
        fun stats(period: JournalPeriod): JournalStats {
            val (start, end) = periodBounds(period, now)
            val selected = reading.between(start, end)
            return selected.stats(entries.ofItemsReadIn(selected.events, selected.sessions), catalog).withSourceOrder(sourceOrder)
        }
        return JournalSnapshot(
            events = finishedOncePerRead.sortedByDescending(JournalReadingEvent::occurredAtEpochMillis),
            sessions = sessions.sortedByDescending(JournalReadingSession::endedAtEpochMillis),
            entries = entries.sortedByDescending(ItemJournalEntry::updatedAtEpochMillis),
            itemSummaries = summaries,
            monthStats = JournalPerfLog.measure("monthStats", reading.sittings.size) { stats(JournalPeriod.MONTH) },
            yearStats = JournalPerfLog.measure("yearStats", reading.sittings.size) { stats(JournalPeriod.YEAR) },
        )
    }
}

private fun List<JournalItemSummary>.catalogByJournalId() =
    mapNotNull { summary -> summary.catalogItem?.let { summary.item.itemId to it } }.toMap()

fun computeItemSummaries(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession> = emptyList(),
    entries: List<ItemJournalEntry>,
    catalogItemsById: Map<String, ReadableItem> = emptyMap(),
): List<JournalItemSummary> {
    val entriesByItemId = entries.associateBy(ItemJournalEntry::itemId)
    val eventGroups = events.groupBy(JournalReadingEvent::itemId)
    val sessionGroups = sessions.groupBy(JournalReadingSession::itemId)
    val itemIds = (eventGroups.keys + sessionGroups.keys + entriesByItemId.keys).toSet()
    val catalogLookup = JournalCatalogItemLookup(catalogItemsById.values)
    return itemIds.mapNotNull { itemId ->
        val itemEvents = eventGroups[itemId].orEmpty()
            .sortedBy(JournalReadingEvent::occurredAtEpochMillis)
        val itemSessions = sessionGroups[itemId].orEmpty()
            .sortedBy(JournalReadingSession::startedAtEpochMillis)
        val entry = entriesByItemId[itemId]
        val catalogItem = catalogLookup.find(
            itemId = itemId,
            events = itemEvents,
            sessions = itemSessions,
            entry = entry,
        )
        val item = summaryItemRef(
            events = itemEvents,
            sessions = itemSessions,
            entry = entry,
            catalogItem = catalogItem,
        ) ?: return@mapNotNull null
        JournalItemSummary(
            item = item,
            events = itemEvents,
            sessions = itemSessions,
            catalogItem = catalogItem,
            entry = entry,
        )
    }.sortedByDescending(JournalItemSummary::lastActivityAtEpochMillis).also { catalogLookup.report() }
}

private fun summaryItemRef(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession>,
    entry: ItemJournalEntry?,
    catalogItem: ReadableItem?,
): JournalItemRef? {
    val newestEvent = events.maxByOrNull(JournalReadingEvent::occurredAtEpochMillis)
    val newestSession = sessions.maxByOrNull(JournalReadingSession::endedAtEpochMillis)
    val coverUrl = catalogItem?.coverUrl?.takeIf(String::isNotBlank)
        ?: entry?.coverUrl?.takeIf(String::isNotBlank)
        ?: events
            .asReversed()
            .firstOrNull { event -> !event.coverUrl.isNullOrBlank() }
            ?.coverUrl
        ?: sessions
            .asReversed()
            .firstOrNull { session -> !session.coverUrl.isNullOrBlank() }
            ?.coverUrl
    return (entry?.toItemRef() ?: newestEvent?.toItemRef() ?: newestSession?.toItemRef())?.copy(
        // The library's own names: a series and "Volume 1" rather than a file name.
        itemPrimaryText = catalogItem?.libraryPrimaryText()?.takeIf(String::isNotBlank),
        itemSecondaryText = catalogItem?.librarySecondaryText()?.takeIf(String::isNotBlank),
        coverUrl = coverUrl,
    )
}

/**
 * A period's figures. [entries] are the journal entries whose ratings count: those of the books
 * read in the period (see [ofItemsReadIn]).
 */
fun computeStats(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession> = emptyList(),
    entries: List<ItemJournalEntry> = emptyList(),
    catalogItemsById: Map<String, ReadableItem> = emptyMap(),
    periodStart: Long? = null,
    periodEnd: Long? = null,
): JournalStats = countedReading(events, sessions).between(periodStart, periodEnd).stats(entries, catalogItemsById)

private fun JournalCountedReading.stats(
    entries: List<ItemJournalEntry>,
    catalogItemsById: Map<String, ReadableItem>,
    pages: JournalDailyPages = JournalDailyPages(this, catalogItemsById),
): JournalStats {
    val finishedEvents = events
        .filter { event -> event.eventType == JournalReadingEventType.FINISHED }
        .distinctBy(JournalReadingEvent::itemId)
    val readingTimeByMedia = sittings.groupBy { it.sessions.first().mediaType }
        .mapValues { (_, visits) -> visits.sumOf { it.readingMillis } }
    val activeDaysByMedia = activeDaysByMedia()
    return JournalStats(
        booksFinished = finishedEvents.count { event -> event.mediaType() == JournalMediaType.BOOK },
        comicsFinished = finishedEvents.count { event -> event.mediaType() == JournalMediaType.COMIC },
        pagesRead = pages.total,
        bookPagesRead = pages.media(JournalMediaType.BOOK),
        comicPagesRead = pages.media(JournalMediaType.COMIC),
        readingTimeMillis = readingTimeByMedia.values.sum(),
        bookReadingTimeMillis = readingTimeByMedia[JournalMediaType.BOOK] ?: 0L,
        comicReadingTimeMillis = readingTimeByMedia[JournalMediaType.COMIC] ?: 0L,
        activeDays = readingDays().size,
        bookActiveDays = activeDaysByMedia[JournalMediaType.BOOK] ?: 0,
        comicActiveDays = activeDaysByMedia[JournalMediaType.COMIC] ?: 0,
        sourceCounts = events.groupingBy(JournalReadingEvent::sourceType).eachCount().enumOrder(SourceType.entries),
        formatCounts = events.groupingBy(JournalReadingEvent::format).eachCount().enumOrder(FormatType.entries),
        ratingCountsByMediaType = entries
            .mapNotNull { entry ->
                val rating = entry.rating ?: return@mapNotNull null
                val mediaType = entry.mediaType(catalogItemsById[entry.itemId])
                mediaType to rating
            }
            .groupBy({ (mediaType, _) -> mediaType }, { (_, rating) -> rating })
            .mapValues { (_, ratings) -> ratings.groupingBy { it }.eachCount().toSortedMap(compareByDescending { it }) },
    )
}

fun computePeriodOverview(
    snapshot: JournalSnapshot,
    period: JournalPeriod,
    referenceEpochMillis: Long,
    sourceOrder: List<SourceType> = SourceType.entries.toList(),
): JournalPeriodOverview = countedReading(snapshot.events, snapshot.sessions)
    .overview(snapshot, period, referenceEpochMillis, sourceOrder)

internal fun JournalCountedReading.overview(
    snapshot: JournalSnapshot,
    period: JournalPeriod,
    referenceEpochMillis: Long,
    sourceOrder: List<SourceType>,
): JournalPeriodOverview {
    val (periodStart, periodEnd) = periodBounds(period, referenceEpochMillis)
    val selected = between(periodStart, periodEnd)
    val catalog = snapshot.itemSummaries.catalogByJournalId()
    val pages = JournalDailyPages(selected, catalog)
    val readItemIds = selected.events.mapTo(mutableSetOf()) { it.itemId }
    selected.sittings.mapTo(readItemIds) { it.item.itemId }
    val finishedItems = snapshot.itemSummaries
        .mapNotNull { summary -> summary.finishedAtWithin(periodStart, periodEnd)?.let { finishedAt -> summary to finishedAt } }
        .sortedByDescending { (_, finishedAt) -> finishedAt }
        .map { (summary, _) -> summary }
    val activeItems = snapshot.itemSummaries
        .filter { summary -> summary.item.itemId in readItemIds }
        .sortedByDescending(JournalItemSummary::lastActivityAtEpochMillis)
    return JournalPeriodOverview(
        period = period,
        periodStartEpochMillis = periodStart,
        periodEndEpochMillis = periodEnd,
        stats = selected.stats(
            entries = (activeItems + finishedItems).distinctBy { it.item.itemId }.mapNotNull(JournalItemSummary::entry),
            catalogItemsById = catalog,
            pages = pages,
        ).withSourceOrder(sourceOrder),
        activityDays = selected.activityDays(pages),
        finishedItems = finishedItems,
        activeItems = activeItems,
        averageReadingTimeBuckets = computeAverageReadingTimeBuckets(selected.sittings, period, periodStart),
        topFacets = computeTopFacetSections(
            finishedItems = finishedItems,
        ),
    )
}

fun JournalSnapshot.firstJournalAtEpochMillis(): Long? = listOfNotNull(
    events.minOfOrNull(JournalReadingEvent::occurredAtEpochMillis),
    sessions.minOfOrNull(JournalReadingSession::startedAtEpochMillis),
    entries.minOfOrNull(ItemJournalEntry::updatedAtEpochMillis),
).minOrNull()

fun computeActivityDays(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession> = emptyList(),
    periodStart: Long? = null,
    periodEnd: Long? = null,
    catalogItemsById: Map<String, ReadableItem> = emptyMap(),
): List<JournalActivityDay> = countedReading(events, sessions).between(periodStart, periodEnd)
    .let { it.activityDays(JournalDailyPages(it, catalogItemsById)) }

private fun JournalCountedReading.activityDays(pages: JournalDailyPages): List<JournalActivityDay> {
    val dayAccumulators = mutableMapOf<Int, JournalActivityDayAccumulator>()
    events.forEach { event ->
        val accumulator = dayAccumulators.getOrPut(event.localDayKey()) { JournalActivityDayAccumulator(event.localDayKey()) }
        accumulator.eventCount += 1
        if (event.eventType == JournalReadingEventType.FINISHED) {
            when (event.mediaType()) {
                JournalMediaType.BOOK -> accumulator.finishedBooks += 1
                JournalMediaType.COMIC -> accumulator.finishedComics += 1
            }
        }
    }
    for (visit in sittings) {
        val key = localDateKey(visit.startedAtEpochMillis)
        val day = dayAccumulators.getOrPut(key) { JournalActivityDayAccumulator(key) }
        day.eventCount += visit.sessions.size
        day.readingMillis += visit.readingMillis
    }
    return dayAccumulators.values
        .map { accumulator ->
            val calendar = accumulator.calendar()
            JournalActivityDay(
                localDayKey = accumulator.localDayKey,
                year = calendar.get(Calendar.YEAR),
                month = calendar.get(Calendar.MONTH),
                dayOfMonth = calendar.get(Calendar.DAY_OF_MONTH),
                pagesRead = pages.day(accumulator.localDayKey),
                eventCount = accumulator.eventCount,
                finishedBooks = accumulator.finishedBooks,
                finishedComics = accumulator.finishedComics,
                readingMillis = accumulator.readingMillis,
            )
        }
        .sortedWith(compareBy<JournalActivityDay> { it.year }.thenBy { it.month }.thenBy { it.dayOfMonth })
}

private class JournalActivityDayAccumulator(
    val localDayKey: Int,
) {
    var eventCount: Int = 0
    var finishedBooks: Int = 0
    var finishedComics: Int = 0
    var readingMillis: Long = 0L
    fun calendar(): Calendar = Calendar.getInstance(Locale.US).apply {
        clear()
        set(Calendar.YEAR, localDayKey / 1000)
        set(Calendar.DAY_OF_YEAR, localDayKey % 1000)
    }
}

internal fun JournalPeriodOverview.hourlyReading(sessions: List<JournalReadingSession>): List<JournalTimeBucket> =
    hoursFrom(journalSittings(sessions))

internal fun JournalPeriodOverview.hoursFrom(sittings: List<JournalSitting>): List<JournalTimeBucket> =
    if (period == JournalPeriod.MONTH) averageReadingTimeBuckets else computeAverageReadingTimeBuckets(
        sittings.startingIn(this), JournalPeriod.MONTH, periodStartEpochMillis,
    )

private fun computeAverageReadingTimeBuckets(
    sittings: List<JournalSitting>,
    period: JournalPeriod,
    periodStart: Long,
): List<JournalTimeBucket> {
    val totals = mutableMapOf<Int, Long>()
    if (period == JournalPeriod.MONTH) {
        sittings.forEachReadingHour { _, hour, millis -> totals[hour] = (totals[hour] ?: 0L) + millis }
    } else {
        for (visit in sittings) {
            val month = localDate(visit.startedAtEpochMillis).monthValue - 1
            totals[month] = (totals[month] ?: 0L) + visit.readingMillis
        }
    }
    return when (period) {
        JournalPeriod.MONTH -> (0..23).map { hour ->
            JournalTimeBucket(
                key = hour,
                label = hour.toString().padStart(2, '0'),
                totalMillis = totals[hour] ?: 0L,
                averageMillis = (totals[hour] ?: 0L) / daysInPeriod(periodStart).coerceAtLeast(1),
            )
        }
        JournalPeriod.YEAR -> (0..11).map { month ->
            JournalTimeBucket(
                key = month,
                label = DateFormatSymbolsHolder.monthShortNames[month],
                totalMillis = totals[month] ?: 0L,
                averageMillis = (totals[month] ?: 0L) / daysInMonthBucket(periodStart, month).coerceAtLeast(1),
            )
        }
    }
}

private fun computeTopFacetSections(
    finishedItems: List<JournalItemSummary>,
): List<JournalFacetSection> {
    return listOf(
        JournalFacetSection(
            title = "Book genres",
            mediaType = JournalMediaType.BOOK,
            facetType = JournalFacetType.GENRE,
            rows = finishedItems.topFacetRows(JournalMediaType.BOOK) { item -> item.facetMetadata().genres },
        ),
        JournalFacetSection(
            title = "Book authors",
            mediaType = JournalMediaType.BOOK,
            facetType = JournalFacetType.AUTHOR,
            rows = finishedItems.topFacetRows(JournalMediaType.BOOK) { item -> item.facetMetadata().authors },
        ),
        JournalFacetSection(
            title = "Comic genres",
            mediaType = JournalMediaType.COMIC,
            facetType = JournalFacetType.GENRE,
            rows = finishedItems.topFacetRows(JournalMediaType.COMIC) { item -> item.facetMetadata().genres },
        ),
        JournalFacetSection(
            title = "Comic tags",
            mediaType = JournalMediaType.COMIC,
            facetType = JournalFacetType.TAG,
            rows = finishedItems.topFacetRows(JournalMediaType.COMIC) { item -> item.facetMetadata().tags },
        ),
        JournalFacetSection(
            title = "Comic writers",
            mediaType = JournalMediaType.COMIC,
            facetType = JournalFacetType.WRITER,
            rows = finishedItems.topFacetRows(JournalMediaType.COMIC) { item -> item.facetMetadata().writers },
        ),
        JournalFacetSection(
            title = "Comic pencillers",
            mediaType = JournalMediaType.COMIC,
            facetType = JournalFacetType.PENCILLER,
            rows = finishedItems.topFacetRows(JournalMediaType.COMIC) { item -> item.facetMetadata().pencillers },
        ),
    )
}

private fun List<JournalItemSummary>.topFacetRows(
    mediaType: JournalMediaType,
    values: (ReadableItem) -> List<String>,
): List<JournalFacetRow> = filter { summary ->
    (summary.catalogItem?.journalMediaType() ?: summary.item.mediaType()) == mediaType
}.flatMap { summary ->
    val item = summary.catalogItem
    val labels = if (item == null) emptyList() else values(item)
    labels.map { label ->
        label to summary.item.itemId
    }
}.groupBy({ (label, _) -> label }, { (_, itemId) -> itemId })
    .map { (label, itemIds) ->
        JournalFacetRow(
            label = label,
            itemIds = itemIds.distinct().sorted(),
        )
    }
    .sortedWith(compareByDescending<JournalFacetRow> { it.count }.thenBy { it.label })

private class JournalCatalogItemLookup(
    catalogItems: Collection<ReadableItem>,
) {
    private val start = JournalPerfLog.start()
    private val byId = catalogItems.associateBy(ReadableItem::id)
    private val built = JournalPerfLog.start()
    private var unmatched = 0
    private var fallbackMs: Double? = null

    fun report() = JournalPerfLog.line {
        "lookup rows=${byId.size} buildMs=${JournalPerfLog.millis(built - start)} unmatched=$unmatched " +
            "fallback=${fallbackMs != null} fallbackMs=${fallbackMs ?: 0.0}"
    }

    // Normalizes up to three titles of every book in the catalog, so it is built only when a journal
    // book isn't found by its id; most are.
    private val byKey by lazy(LazyThreadSafetyMode.NONE) {
        val begin = JournalPerfLog.start()
        catalogItems
            .flatMap { item -> item.journalCatalogMatchKeys().map { key -> key to item } }
            .groupBy({ (key, _) -> key }, { (_, item) -> item })
            .also { if (JournalPerfLog.ENABLED) fallbackMs = JournalPerfLog.elapsed(begin) }
    }

    fun find(
        itemId: String,
        events: List<JournalReadingEvent>,
        sessions: List<JournalReadingSession>,
        entry: ItemJournalEntry?,
    ): ReadableItem? {
        byId[itemId]?.let { return it }
        if (JournalPerfLog.ENABLED) unmatched++
        val keys = buildList {
            events.asReversed().forEach { event -> addAll(event.journalCatalogMatchKeys()) }
            sessions.asReversed().forEach { session -> addAll(session.journalCatalogMatchKeys()) }
            entry?.let { journalEntry -> addAll(journalEntry.journalCatalogMatchKeys()) }
        }
        keys.forEach { key ->
            byKey[key]?.singleOrNull()?.let { return it }
        }
        return null
    }
}

private fun ReadableItem.journalCatalogMatchKeys(): List<JournalCatalogMatchKey> = listOfNotNull(
    title,
    libraryDisplayLabel(),
    libraryPrimaryText(),
).distinctBy(String::normalizedJournalCatalogText)
    .flatMap { title ->
        listOf(
            JournalCatalogMatchKey(
                sourceType = sourceType,
                libraryId = libraryId,
                title = title.normalizedJournalCatalogText(),
                format = format,
            ),
            JournalCatalogMatchKey(
                sourceType = sourceType,
                libraryId = null,
                title = title.normalizedJournalCatalogText(),
                format = format,
            ),
        )
    }

private fun JournalReadingEvent.journalCatalogMatchKeys(): List<JournalCatalogMatchKey> =
    journalCatalogMatchKeys(sourceType, libraryId, itemTitle, format)

private fun JournalReadingSession.journalCatalogMatchKeys(): List<JournalCatalogMatchKey> =
    journalCatalogMatchKeys(sourceType, libraryId, itemTitle, format)

private fun ItemJournalEntry.journalCatalogMatchKeys(): List<JournalCatalogMatchKey> =
    journalCatalogMatchKeys(sourceType, libraryId, itemTitle, format)

private fun journalCatalogMatchKeys(
    sourceType: SourceType,
    libraryId: String,
    title: String,
    format: FormatType,
): List<JournalCatalogMatchKey> = listOf(
    JournalCatalogMatchKey(
        sourceType = sourceType,
        libraryId = libraryId,
        title = title.normalizedJournalCatalogText(),
        format = format,
    ),
    JournalCatalogMatchKey(
        sourceType = sourceType,
        libraryId = null,
        title = title.normalizedJournalCatalogText(),
        format = format,
    ),
)

private data class JournalCatalogMatchKey(
    val sourceType: SourceType,
    val libraryId: String?,
    val title: String,
    val format: FormatType,
)

private fun String.normalizedJournalCatalogText(): String = trim().lowercase(Locale.ROOT)

/**
 * The entries of the books read in a period, from its [periodEvents] and [periodSessions]. A
 * period's ratings are of what was read in it: an entry's own times change whenever it syncs, so
 * they can't date a rating.
 */
internal fun List<ItemJournalEntry>.ofItemsReadIn(
    periodEvents: List<JournalReadingEvent>,
    periodSessions: List<JournalReadingSession>,
): List<ItemJournalEntry> {
    val readItemIds = (periodEvents.map(JournalReadingEvent::itemId) + periodSessions.map(JournalReadingSession::itemId)).toSet()
    return filter { entry -> entry.itemId in readItemIds }
}

internal fun JournalReadingEvent.localDayKey(): Int = localDateKey(occurredAtEpochMillis)

private fun JournalCountedReading.activeDaysByMedia(): Map<JournalMediaType, Int> {
    val days = mutableMapOf<JournalMediaType, MutableSet<Int>>()
    for (event in events) {
        if (event.isReadingTrace) days.getOrPut(event.mediaType()) { mutableSetOf() }.add(event.localDayKey())
    }
    for (visit in sittings) {
        days.getOrPut(visit.sessions.first().mediaType) { mutableSetOf() }.add(localDateKey(visit.startedAtEpochMillis))
    }
    return days.mapValues { it.value.size }
}

private fun daysInPeriod(periodStart: Long): Int {
    val calendar = Calendar.getInstance(Locale.US).apply { timeInMillis = periodStart }
    return calendar.getActualMaximum(Calendar.DAY_OF_MONTH)
}

private fun daysInMonthBucket(yearStart: Long, month: Int): Int {
    val calendar = Calendar.getInstance(Locale.US).apply {
        timeInMillis = yearStart
        set(Calendar.MONTH, month)
    }
    return calendar.getActualMaximum(Calendar.DAY_OF_MONTH)
}

private fun JournalItemRef.mediaType(): JournalMediaType = classifyJournalMedia(
    sourceType = sourceType,
    itemKind = itemKind,
    format = format,
)

private fun ItemJournalEntry.mediaType(
    catalogItem: ReadableItem?,
): JournalMediaType = classifyJournalMedia(
    sourceType = catalogItem?.sourceType ?: sourceType,
    itemKind = catalogItem?.kind ?: itemKind,
    format = catalogItem?.format ?: format,
)

private object DateFormatSymbolsHolder {
    val monthShortNames: Array<String> = java.text.DateFormatSymbols.getInstance(Locale.US).shortMonths
}

private fun <K> Map<K, Int>.enumOrder(
    entries: List<K>,
): Map<K, Int> = entries.mapNotNull { entry ->
    get(entry)?.let { count -> entry to count }
}.toMap()
