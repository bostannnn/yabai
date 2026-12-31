package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItemKind

/** At most one untimed position per book and date, newest observation wins. */
internal fun untimedTraces(
    sittings: List<JournalSitting>,
    events: List<JournalReadingEvent>,
): Map<Int, List<JournalReadingEvent>> {
    val timed = sittings.mapTo(hashSetOf()) { localDateKey(it.startedAtEpochMillis) to it.item.itemId }
    val latest = mutableMapOf<Pair<Int, String>, JournalReadingEvent>()
    for (event in events) {
        if (!event.isReadingTrace) continue
        val key = event.localDayKey() to event.itemId
        if (key !in timed && event.occurredAtEpochMillis > (latest[key]?.occurredAtEpochMillis ?: Long.MIN_VALUE)) {
            latest[key] = event
        }
    }
    return latest.values.sortedByDescending { it.occurredAtEpochMillis }.groupBy { it.localDayKey() }
}

internal fun JournalReadingEvent.traceLine(catalogCount: Int?): String {
    val count = pageCount.orCatalog(catalogCount)
    val page = toPage ?: toPercent.pageAt(count)
    val place = toPercent ?: toPage?.shareOf(count)
    val percent = place?.takeIf { it.isFinite() }?.let { journalPlacePercent(it) }
    return when {
        itemKind == ReadableItemKind.COMIC && page != null -> "Reached page $page"
        percent != null -> "Reached $percent%"
        else -> "Read, no time recorded"
    }
}

internal fun List<JournalDaysRow>.dayIndices(): Map<Int, Int> = buildMap {
    this@dayIndices.forEachIndexed { index, row -> if (row is JournalDaysRow.Day) put(row.day.localDayKey, index) }
}

internal fun Map<Int, Int>.selectDay(
    day: JournalActivityDay,
    open: (JournalActivityDay) -> Unit = {},
    scroll: (Int) -> Unit,
) {
    get(day.localDayKey)?.let(scroll) ?: open(day)
}

internal fun JournalDaysRow.Trace.openLog(open: (JournalSheetPage) -> Unit) {
    open(JournalSheetPage.ReadingLog(summary.item.itemId))
}
