package com.example.unifiedreader.feature.journal

/** One visit to a book. Keep the sessions in start order, including pauses across midnight. */
internal class JournalSitting(
    val sessions: List<JournalReadingSession>,
    val ending: JournalReadingSession,
    val completedRead: Boolean,
    val finish: JournalReadingEvent?,
) {
    val item = sessions.last().toItemRef()
    val startedAtEpochMillis = sessions.first().startedAtEpochMillis
    val endedAtEpochMillis = ending.endedAtEpochMillis
    val spans = sessions.clockSpans()
    val readingMillis = spans.sumOf { it.active }
    val fromPage = sessions.first().fromPage
    val fromPercent = sessions.first().fromPercent
    val unresolvedFileLength = sessions.any { it.unresolvedFileLength }
    val pageCount = if (unresolvedFileLength) null else {
        ending.pageCount.orCatalog(finish?.pageCount)
            ?: sessions.firstNotNullOfOrNull { it.pageCount?.takeIf { count -> count > 0 } }
    }
    // A status-only finish closes the read but says nothing about movement beyond the recorded end.
    val finishMovement = finish?.takeIf { it.recordsAdvance() }
    val toPage = finishMovement?.toPage ?: ending.toPage
    val toPercent = finishMovement?.toPercent ?: ending.toPercent
}

private fun JournalReadingEvent.recordsAdvance(): Boolean {
    val first = fromPage
    val last = toPage
    if (first != null && last != null) return last > first
    val from = fromPercent ?: first?.shareOf(pageCount)
    val to = toPercent ?: last?.shareOf(pageCount)
    return from != null && to != null && to > from
}

private class OpenSitting(first: JournalReadingSession) {
    val sessions = mutableListOf(first)
    var ending = first
        private set

    fun add(session: JournalReadingSession) {
        sessions.add(session)
        if (session.endedAtEpochMillis >= ending.endedAtEpochMillis) ending = session
    }
}

/** Finished lists retain the same per-book active time as the Journal when two devices overlap. */
fun journalReadingMillis(sessions: List<JournalReadingSession>): Long =
    journalSittings(sessions).sumOf { it.readingMillis }

/** Another book can be opened in a pause. Only the gap to the same book closes a sitting. */
internal fun journalSittings(
    sessions: List<JournalReadingSession>,
    finish: JournalReadingEvent? = null,
): List<JournalSitting> {
    val groups = mutableListOf<OpenSitting>()
    val latest = mutableMapOf<String, OpenSitting>()
    val valid = sessions.filter { it.durationMillis > 0L && it.endedAtEpochMillis > it.startedAtEpochMillis }
    for (session in valid.sortedBy(JournalReadingSession::startedAtEpochMillis)) {
        val group = latest[session.itemId]
        if (group == null || session.startedAtEpochMillis - group.ending.endedAtEpochMillis >= SittingGap) {
            val next = OpenSitting(session)
            groups.add(next)
            latest[session.itemId] = next
        } else {
            group.add(session)
        }
    }
    return groups.map { group ->
        val closing = finish?.takeIf {
            it.occurredAtEpochMillis in group.sessions.first().startedAtEpochMillis..group.ending.endedAtEpochMillis
        }
        JournalSitting(group.sessions, group.ending, finish != null && group === groups.last(), closing)
    }
}

/** Group first, then take the whole sitting in the period where it began. */
internal fun List<JournalSitting>.startingIn(overview: JournalPeriodOverview): List<JournalSitting> =
    startingIn(overview.periodStartEpochMillis until overview.periodEndEpochMillis)

internal data class JournalSittingGroup(val label: String, val count: Int)

internal class JournalSittingFigures(
    val typicalMillis: Long,
    val groups: List<JournalSittingGroup>,
    val conclusion: String?,
) {
    val typical = journalOverviewDuration(typicalMillis)
    val largest = groups.maxOf(JournalSittingGroup::count)
}

internal fun sittingFigures(sittings: List<JournalSitting>): JournalSittingFigures? {
    val lengths = sittings.map(JournalSitting::readingMillis).sorted()
    if (lengths.size < MinimumSittings) return null
    val typical = lengths[lengths.lastIndex / 2]
    val groups = listOf(
        JournalSittingGroup("Under 15 min", lengths.count { it < QuarterHour }),
        JournalSittingGroup("15–30 min", lengths.count { it in QuarterHour until HalfHour }),
        JournalSittingGroup("30–60 min", lengths.count { it in HalfHour..FullHour }),
        JournalSittingGroup("Over an hour", lengths.count { it > FullHour }),
    )
    return JournalSittingFigures(typical, groups, sittingsConclusion(sittings, typical, groups.first().count))
}

internal const val MinimumSittings = 3
private const val SittingGap = 10 * 60_000L
private const val QuarterHour = FullHour / 4
private const val HalfHour = FullHour / 2
