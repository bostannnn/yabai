package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItem

/** Reconcile the two descriptions of reading once per title and counted date. All other totals are sums. */
internal class JournalDailyPages(reading: JournalCountedReading, catalog: Map<String, ReadableItem>) {
    private val byMedia = mutableMapOf<JournalMediaType, Int>()
    private val byDate = mutableMapOf<Int, Int>()
    private val byTitle = mutableMapOf<String, Int>()

    init {
        val events = reading.pageEvents.groupBy { it.localDayKey() to it.itemId }
        val visits = reading.sittings.groupBy { localDateKey(it.startedAtEpochMillis) to it.item.itemId }
        for (key in events.keys + visits.keys) {
            val (day, id) = key
            val progress = events[key].orEmpty()
            val timed = visits[key].orEmpty()
            val media = timed.firstOrNull()?.sessions?.first()?.mediaType ?: progress.first().mediaType()
            val pages = journalItemPages(progress, timed, catalog[id]?.pageCount)
            byMedia[media] = (byMedia[media] ?: 0) + pages
            byDate[day] = (byDate[day] ?: 0) + pages
            byTitle[id] = (byTitle[id] ?: 0) + pages
        }
    }

    val total get() = byMedia.values.sum()
    fun media(type: JournalMediaType) = byMedia[type] ?: 0
    fun day(key: Int) = byDate[key] ?: 0
    fun title(id: String) = byTitle[id] ?: 0
}

internal fun JournalCountedReading.pagesFor(summary: JournalItemSummary): Int {
    val id = summary.item.itemId
    val catalog = summary.catalogItem?.let { mapOf(id to it) }.orEmpty()
    return JournalDailyPages(this, catalog).title(id)
}

/** Repeated reports of the same range during overlapping sessions are one advance. A later reread still counts. */
internal fun JournalSitting.sessionPages(catalogCount: Int?): Int {
    val ranges = sessions.groupBy { session ->
        if (session.fromPage != null && session.toPage != null) {
            session.fromPage to session.toPage
        } else {
            session.fromPercent to session.toPercent
        }
    }
    return ranges.values.sumOf { same ->
        var end = Long.MIN_VALUE
        var best = 0
        var total = 0
        for (session in same) {
            if (session.startedAtEpochMillis >= end) {
                total += best
                best = 0
            }
            end = maxOf(end, session.endedAtEpochMillis)
            best = maxOf(best, pagesThroughFinish(session, catalogCount))
        }
        total + best
    }
}

/** A finish can supply just the final step. Extend the ending session once, before comparing it with events. */
private fun JournalSitting.pagesThroughFinish(session: JournalReadingSession, catalogCount: Int?): Int {
    val recorded = session.countedPages(catalogCount)
    if (finishMovement == null || session !== ending || session.unresolvedFileLength) return recorded
    val completed = session.copy(toPage = toPage, toPercent = toPercent, pageCount = pageCount)
    return maxOf(recorded, completed.countedPages(catalogCount))
}
