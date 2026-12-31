package com.example.unifiedreader.feature.journal

/** Scope the input to a source first. Group before selecting any time window, including a single day. */
internal class JournalCountedReading(
    val events: List<JournalReadingEvent>,
    val sittings: List<JournalSitting>,
    val pageEvents: List<JournalReadingEvent>,
    val readsByItem: Map<String, List<JournalRead>>,
) {
    val sessions get() = sittings.flatMap { it.sessions }
    val millis get() = sittings.sumOf { it.readingMillis }
    val lastAt get() = listOfNotNull(
        events.maxOfOrNull(JournalReadingEvent::occurredAtEpochMillis),
        sittings.lastOrNull()?.startedAtEpochMillis,
    ).maxOrNull()

    fun between(start: Long?, end: Long?): JournalCountedReading {
        val bounds = (start ?: Long.MIN_VALUE) until (end ?: Long.MAX_VALUE)
        return JournalCountedReading(
            events.filter { it.occurredAtEpochMillis in bounds },
            sittings.startingIn(bounds),
            pageEvents.filter { it.occurredAtEpochMillis in bounds },
            readsByItem,
        )
    }

    fun readingDays(): Set<Long> = buildSet {
        for (event in events) {
            if (event.isReadingTrace) add(localDate(event.occurredAtEpochMillis).toEpochDay())
        }
        for (visit in sittings) add(localDate(visit.startedAtEpochMillis).toEpochDay())
    }
}

internal val JournalReadingEvent.isReadingTrace get() = eventType != JournalReadingEventType.FINISHED

internal fun List<JournalSitting>.startingIn(bounds: LongRange): List<JournalSitting> =
    filter { it.startedAtEpochMillis in bounds }

internal fun countedReading(
    events: List<JournalReadingEvent>,
    sessions: List<JournalReadingSession>,
): JournalCountedReading {
    val start = JournalPerfLog.start()
    val byBook = events.groupBy { it.itemId }
    val timed = sessions.groupBy { it.itemId }
    val reads = (byBook.keys + timed.keys).associateWith { bookReads(byBook[it].orEmpty(), timed[it].orEmpty()) }
    return countedReads(reads).also {
        JournalPerfLog.line {
            "counted events=${events.size} sessions=${sessions.size} sittings=${it.sittings.size} ms=${JournalPerfLog.elapsed(start)}"
        }
    }
}

internal fun JournalItemSummary.countedIn(history: JournalCountedReading?): JournalCountedReading {
    val reads = history?.readsByItem?.get(item.itemId) ?: reads()
    return countedReads(mapOf(item.itemId to reads))
}

private fun countedReads(reads: Map<String, List<JournalRead>>): JournalCountedReading {
    val all = reads.values.flatten()
    val visits = all.flatMap { it.visits }.sortedBy { it.startedAtEpochMillis }
    val dated = mutableListOf<JournalReadingEvent>()
    val progress = mutableListOf<JournalReadingEvent>()
    for (read in all) {
        dated.addAll(read.countedTraces)
        progress.addAll(read.countedTraces)
        val finish = read.finish ?: continue
        dated.add(finish)
        progress.add(read.closing?.let { finish.countedWith(it) } ?: finish)
    }
    return JournalCountedReading(dated, visits, progress, reads)
}

/** A read's sittings are disjoint and sorted. At most one can contain this observation. */
internal fun List<JournalSitting>.visitAt(at: Long): JournalSitting? {
    val index = binarySearchBy(at) { it.startedAtEpochMillis }
    val candidate = getOrNull(if (index >= 0) index else -index - 2)
    return candidate?.takeIf { at <= it.endedAtEpochMillis }
}

internal fun JournalReadingEvent.countedWith(visit: JournalSitting): JournalReadingEvent =
    if (localDateKey(visit.startedAtEpochMillis) == localDayKey()) this else copy(occurredAtEpochMillis = visit.startedAtEpochMillis)
