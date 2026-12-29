package com.example.unifiedreader.feature.journal

/** One visit to a book. Keep the sessions in start order, including pauses across midnight. */
internal data class JournalSitting(val sessions: List<JournalReadingSession>, private val ending: JournalReadingSession) {
    val item = sessions.last().toItemRef()
    val startedAtEpochMillis = sessions.first().startedAtEpochMillis
    val endedAtEpochMillis = ending.endedAtEpochMillis
    val readingMillis = sessions.sumOf(JournalReadingSession::durationMillis)
    val fromPage = sessions.first().fromPage
    val fromPercent = sessions.first().fromPercent
    val toPage = ending.toPage
    val toPercent = ending.toPercent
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

/** Another book can be opened in a pause. Only the gap to the same book closes a sitting. */
internal fun journalSittings(sessions: List<JournalReadingSession>): List<JournalSitting> {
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
    return groups.map { JournalSitting(it.sessions, it.ending) }
}

/** Group first, then take the whole sitting in the period where it began. */
internal fun List<JournalSitting>.startingIn(overview: JournalPeriodOverview): List<JournalSitting> =
    filter { it.startedAtEpochMillis in overview.periodStartEpochMillis until overview.periodEndEpochMillis }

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
    val total = lengths.sum()
    if (sittings.size < MinimumSittings || total <= 0L) return null
    // The lower median when the running sum reaches exactly half.
    var remaining = total / 2 + total % 2
    val typical = lengths.first { length ->
        remaining -= length
        remaining <= 0L
    }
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
