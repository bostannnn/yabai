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
import kotlin.math.roundToLong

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
        val finishedOncePerRead = events.withFinishesOncePerRead()
        val (monthStart, monthEnd) = periodBounds(JournalPeriod.MONTH, nowEpochMillis())
        val (yearStart, yearEnd) = periodBounds(JournalPeriod.YEAR, nowEpochMillis())
        val monthEvents = finishedOncePerRead.inPeriod(monthStart, monthEnd)
        val yearEvents = finishedOncePerRead.inPeriod(yearStart, yearEnd)
        val monthSessions = sessions.overlappingPeriod(monthStart, monthEnd)
        val yearSessions = sessions.overlappingPeriod(yearStart, yearEnd)
        val monthStats = computeStats(
            events = monthEvents,
            sessions = monthSessions,
            entries = entries.ofItemsReadIn(monthEvents, monthSessions),
            catalogItemsById = catalogItemsById,
            periodStart = monthStart,
            periodEnd = monthEnd,
        )
        val yearStats = computeStats(
            events = yearEvents,
            sessions = yearSessions,
            entries = entries.ofItemsReadIn(yearEvents, yearSessions),
            catalogItemsById = catalogItemsById,
            periodStart = yearStart,
            periodEnd = yearEnd,
        )
        return JournalSnapshot(
            events = finishedOncePerRead.sortedByDescending(JournalReadingEvent::occurredAtEpochMillis),
            sessions = sessions.sortedByDescending(JournalReadingSession::endedAtEpochMillis),
            entries = entries.sortedByDescending(ItemJournalEntry::updatedAtEpochMillis),
            itemSummaries = computeItemSummaries(finishedOncePerRead, sessions, entries, catalogItemsById),
            monthStats = monthStats.withSourceOrder(sourceOrder),
            yearStats = yearStats.withSourceOrder(sourceOrder),
        )
    }
}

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
    }.sortedByDescending(JournalItemSummary::lastActivityAtEpochMillis)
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
): JournalStats {
    val finishedEvents = events
        .filter { event -> event.eventType == JournalReadingEventType.FINISHED }
        .distinctBy(JournalReadingEvent::itemId)
    val readingTimeMillis = sessions.sumOf { session ->
        session.activeDurationWithin(periodStart, periodEnd)
    }
    val readingTimeByMedia = sessions.groupBy(JournalReadingSession::mediaType)
        .mapValues { (_, mediaSessions) ->
            mediaSessions.sumOf { session -> session.activeDurationWithin(periodStart, periodEnd) }
        }
    val pagesReadByMedia = computePagesReadByMedia(events, sessions, periodStart, periodEnd)
    val activeDays = (
        events.map(JournalReadingEvent::localDayKey) +
            sessions.flatMap { session -> session.activeDayKeys(periodStart, periodEnd) }
        ).distinct().size
    val activeDaysByMedia = computeActiveDaysByMedia(events, sessions, periodStart, periodEnd)
    return JournalStats(
        booksFinished = finishedEvents.count { event -> event.mediaType() == JournalMediaType.BOOK },
        comicsFinished = finishedEvents.count { event -> event.mediaType() == JournalMediaType.COMIC },
        pagesRead = pagesReadByMedia.values.sum(),
        bookPagesRead = pagesReadByMedia[JournalMediaType.BOOK] ?: 0,
        comicPagesRead = pagesReadByMedia[JournalMediaType.COMIC] ?: 0,
        readingTimeMillis = readingTimeMillis,
        bookReadingTimeMillis = readingTimeByMedia[JournalMediaType.BOOK] ?: 0L,
        comicReadingTimeMillis = readingTimeByMedia[JournalMediaType.COMIC] ?: 0L,
        activeDays = activeDays,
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
): JournalPeriodOverview {
    val (periodStart, periodEnd) = periodBounds(period, referenceEpochMillis)
    val periodEvents = snapshot.events.inPeriod(periodStart, periodEnd)
    val periodSessions = snapshot.sessions.overlappingPeriod(periodStart, periodEnd)
    val readItemIds = (
        periodEvents.map(JournalReadingEvent::itemId) +
            periodSessions.map(JournalReadingSession::itemId)
        ).toSet()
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
        stats = computeStats(
            events = periodEvents,
            sessions = periodSessions,
            entries = (activeItems + finishedItems).distinctBy { summary -> summary.item.itemId }.mapNotNull(JournalItemSummary::entry),
            catalogItemsById = snapshot.itemSummaries
                .mapNotNull { summary -> summary.catalogItem?.let { item -> item.id to item } }
                .toMap(),
            periodStart = periodStart,
            periodEnd = periodEnd,
        ).withSourceOrder(sourceOrder),
        activityDays = computeActivityDays(
            events = periodEvents,
            sessions = periodSessions,
            periodStart = periodStart,
            periodEnd = periodEnd,
        ),
        finishedItems = finishedItems,
        activeItems = activeItems,
        averageReadingTimeBuckets = computeAverageReadingTimeBuckets(
            sessions = periodSessions,
            period = period,
            periodStart = periodStart,
            periodEnd = periodEnd,
        ),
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
): List<JournalActivityDay> {
    val dayAccumulators = mutableMapOf<Int, JournalActivityDayAccumulator>()
    events.forEach { event ->
        val accumulator = dayAccumulators.getOrPut(event.localDayKey()) { JournalActivityDayAccumulator(event.localDayKey()) }
        accumulator.eventCount += 1
        accumulator.item(event.itemId).events += event
        if (event.eventType == JournalReadingEventType.FINISHED) {
            when (event.mediaType()) {
                JournalMediaType.BOOK -> accumulator.finishedBooks += 1
                JournalMediaType.COMIC -> accumulator.finishedComics += 1
            }
        }
    }
    sessions.forEach { session ->
        val dayPieces = session.activeMillisByDay(periodStart, periodEnd)
        if (dayPieces.isEmpty()) return@forEach
        // A session past midnight shares its pages between its days.
        val pages = session.positivePageDelta()
        dayPieces.forEachIndexed { index, (dayKey, millis) ->
            val accumulator = dayAccumulators.getOrPut(dayKey) { JournalActivityDayAccumulator(dayKey) }
            accumulator.eventCount += 1
            accumulator.readingMillis += millis
            accumulator.item(session.itemId).apply {
                this.sessions += session
                sessionPages += splitSessionPages(pages, dayPieces.size, index)
                sessionMillis += millis
            }
        }
    }
    return dayAccumulators.values
        .map { accumulator ->
            val calendar = accumulator.calendar()
            JournalActivityDay(
                localDayKey = accumulator.localDayKey,
                year = calendar.get(Calendar.YEAR),
                month = calendar.get(Calendar.MONTH),
                dayOfMonth = calendar.get(Calendar.DAY_OF_MONTH),
                pagesRead = accumulator.items.values.sumOf(JournalActivityDayItem::pagesRead),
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
    val items = mutableMapOf<String, JournalActivityDayItem>()

    fun item(itemId: String): JournalActivityDayItem = items.getOrPut(itemId) { JournalActivityDayItem() }

    fun calendar(): Calendar = Calendar.getInstance(Locale.US).apply {
        clear()
        set(Calendar.YEAR, localDayKey / 1000)
        set(Calendar.DAY_OF_YEAR, localDayKey % 1000)
    }
}

/** One book on one day: its events and its share of the sessions that touch the day. */
private class JournalActivityDayItem {
    val events = mutableListOf<JournalReadingEvent>()
    val sessions = mutableListOf<JournalReadingSession>()
    var sessionPages: Int = 0
    var sessionMillis: Long = 0L

    // As [journalItemPages], with the sessions' pages and time cut to this day.
    val pagesRead: Int
        get() {
            val eventPages = events.sumOf(JournalReadingEvent::positivePageDelta)
            val heldEventPages = sessions.firstOrNull()?.let { session ->
                eventPages.coerceAtMost(journalPlausiblePages(session.mediaType, sessionMillis))
            } ?: eventPages
            return maxOf(heldEventPages, sessionPages)
        }
}

private fun splitSessionPages(
    pageDelta: Int,
    dayCount: Int,
    dayIndex: Int,
): Int {
    if (pageDelta <= 0 || dayCount <= 0) return 0
    val base = pageDelta / dayCount
    val remainder = pageDelta % dayCount
    return base + if (dayIndex < remainder) 1 else 0
}

/** Reuse the monthly wall-clock split over the selected year. Only totals are shown here. */
internal fun JournalPeriodOverview.hourlyReading(sessions: List<JournalReadingSession>): List<JournalTimeBucket> =
    if (period == JournalPeriod.MONTH) averageReadingTimeBuckets else computeAverageReadingTimeBuckets(
        sessions.overlappingPeriod(periodStartEpochMillis, periodEndEpochMillis),
        JournalPeriod.MONTH, periodStartEpochMillis, periodEndEpochMillis,
    )

private fun computeAverageReadingTimeBuckets(
    sessions: List<JournalReadingSession>,
    period: JournalPeriod,
    periodStart: Long,
    periodEnd: Long,
): List<JournalTimeBucket> {
    val totals = mutableMapOf<Int, Long>()
    sessions.forEach { session ->
        session.splitIntoBuckets(
            period = period,
            periodStart = periodStart,
            periodEnd = periodEnd,
        ).forEach { (key, duration) ->
            totals[key] = (totals[key] ?: 0L) + duration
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
    private val byId = catalogItems.associateBy(ReadableItem::id)

    // Normalizes up to three titles of every book in the catalog, so it is built only when a journal
    // book isn't found by its id; most are.
    private val byKey by lazy(LazyThreadSafetyMode.NONE) {
        catalogItems
            .flatMap { item -> item.journalCatalogMatchKeys().map { key -> key to item } }
            .groupBy({ (key, _) -> key }, { (_, item) -> item })
    }

    fun find(
        itemId: String,
        events: List<JournalReadingEvent>,
        sessions: List<JournalReadingSession>,
        entry: ItemJournalEntry?,
    ): ReadableItem? {
        byId[itemId]?.let { return it }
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

internal fun List<JournalReadingEvent>.inPeriod(
    startInclusive: Long,
    endExclusive: Long,
): List<JournalReadingEvent> = filter { event ->
    event.occurredAtEpochMillis in startInclusive until endExclusive
}

internal fun List<JournalReadingSession>.overlappingPeriod(
    startInclusive: Long,
    endExclusive: Long,
): List<JournalReadingSession> = filter { session ->
    session.startedAtEpochMillis < endExclusive && session.endedAtEpochMillis > startInclusive
}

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

internal fun JournalReadingEvent.localDayKey(): Int {
    val calendar = Calendar.getInstance(Locale.US).apply {
        timeInMillis = occurredAtEpochMillis
    }
    return calendar.get(Calendar.YEAR) * 1000 + calendar.get(Calendar.DAY_OF_YEAR)
}

private fun computePagesReadByMedia(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession>,
    periodStart: Long?,
    periodEnd: Long?,
): Map<JournalMediaType, Int> {
    val eventsByItem = events.groupBy(JournalReadingEvent::itemId)
    val sessionsByItem = sessions.groupBy(JournalReadingSession::itemId)
    val mediaByItem = events
        .associate { event -> event.itemId to event.mediaType() } +
        sessions.associate { session -> session.itemId to session.mediaType }
    return (eventsByItem.keys + sessionsByItem.keys)
        .groupBy { itemId -> mediaByItem[itemId] ?: JournalMediaType.BOOK }
        .mapValues { (_, itemIds) ->
            itemIds.sumOf { itemId ->
                val itemSessions = sessionsByItem[itemId].orEmpty()
                journalItemPages(
                    events = eventsByItem[itemId].orEmpty(),
                    sessions = itemSessions,
                    sessionMillis = itemSessions.sumOf { session -> session.activeDurationWithin(periodStart, periodEnd) },
                )
            }
        }
}

private fun computeActiveDaysByMedia(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession>,
    periodStart: Long?,
    periodEnd: Long?,
): Map<JournalMediaType, Int> {
    val dayKeysByMedia = mutableMapOf<JournalMediaType, MutableSet<Int>>()
    events.forEach { event ->
        dayKeysByMedia
            .getOrPut(event.mediaType()) { mutableSetOf() }
            .add(event.localDayKey())
    }
    sessions.forEach { session ->
        dayKeysByMedia
            .getOrPut(session.mediaType) { mutableSetOf() }
            .addAll(session.activeDayKeys(periodStart, periodEnd))
    }
    return dayKeysByMedia.mapValues { (_, dayKeys) -> dayKeys.size }
}

internal fun JournalReadingSession.activeDayKeys(
    periodStart: Long?,
    periodEnd: Long?,
): List<Int> {
    val start = maxOf(startedAtEpochMillis, periodStart ?: startedAtEpochMillis)
    val end = minOf(endedAtEpochMillis, periodEnd ?: endedAtEpochMillis)
    if (end <= start) return emptyList()
    val calendar = Calendar.getInstance(Locale.US).apply {
        timeInMillis = start
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }
    val keys = mutableListOf<Int>()
    while (calendar.timeInMillis < end) {
        keys += calendar.get(Calendar.YEAR) * 1000 + calendar.get(Calendar.DAY_OF_YEAR)
        calendar.add(Calendar.DAY_OF_YEAR, 1)
    }
    return keys
}

/** The session's active time between its day boundaries: one (day key, time) per day it touches. */
private fun JournalReadingSession.activeMillisByDay(
    periodStart: Long?,
    periodEnd: Long?,
): List<Pair<Int, Long>> = activeDayKeys(periodStart, periodEnd).map { dayKey ->
    val dayStart = Calendar.getInstance(Locale.US).apply {
        clear()
        set(Calendar.YEAR, dayKey / 1000)
        set(Calendar.DAY_OF_YEAR, dayKey % 1000)
    }
    val start = dayStart.timeInMillis
    dayStart.add(Calendar.DAY_OF_YEAR, 1)
    dayKey to activeDurationWithin(
        maxOf(start, periodStart ?: start),
        minOf(dayStart.timeInMillis, periodEnd ?: dayStart.timeInMillis),
    )
}

internal fun JournalReadingSession.activeDurationWithin(
    startInclusive: Long?,
    endExclusive: Long?,
): Long {
    val activeDuration = durationMillis.coerceAtLeast(0L)
    if (activeDuration <= 0L) return 0L
    if (startInclusive == null || endExclusive == null) return activeDuration
    val wallDuration = (endedAtEpochMillis - startedAtEpochMillis).coerceAtLeast(0L)
    if (wallDuration <= 0L) return 0L
    val clippedWallDuration = (minOf(endedAtEpochMillis, endExclusive) - maxOf(startedAtEpochMillis, startInclusive))
        .coerceAtLeast(0L)
    if (clippedWallDuration <= 0L) return 0L
    return (activeDuration.toDouble() * clippedWallDuration.toDouble() / wallDuration.toDouble()).roundToLong()
}

private fun JournalReadingSession.splitIntoBuckets(
    period: JournalPeriod,
    periodStart: Long,
    periodEnd: Long,
): List<Pair<Int, Long>> {
    var cursor = maxOf(startedAtEpochMillis, periodStart)
    val end = minOf(endedAtEpochMillis, periodEnd)
    if (end <= cursor) return emptyList()
    val result = mutableListOf<Pair<Int, Long>>()
    while (cursor < end) {
        val calendar = Calendar.getInstance(Locale.US).apply { timeInMillis = cursor }
        val key = if (period == JournalPeriod.MONTH) {
            calendar.get(Calendar.HOUR_OF_DAY)
        } else {
            calendar.get(Calendar.MONTH)
        }
        val nextBoundary = Calendar.getInstance(Locale.US).apply {
            timeInMillis = cursor
            if (period == JournalPeriod.MONTH) {
                add(Calendar.HOUR_OF_DAY, 1)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            } else {
                set(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.MONTH, 1)
            }
        }.timeInMillis
        val segmentEnd = minOf(end, nextBoundary)
        val wallDuration = (endedAtEpochMillis - startedAtEpochMillis).coerceAtLeast(0L)
        val activeDuration = durationMillis.coerceAtLeast(0L)
        val segmentWallDuration = segmentEnd - cursor
        val segmentActiveDuration = if (wallDuration > 0L && activeDuration > 0L) {
            (activeDuration.toDouble() * segmentWallDuration.toDouble() / wallDuration.toDouble()).roundToLong()
        } else {
            0L
        }
        result += key to segmentActiveDuration
        cursor = segmentEnd
    }
    return result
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
