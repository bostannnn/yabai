package com.example.unifiedreader.feature.journal

/** The sheet retains just the key. Its header, rows and measured height share a single refreshed value. */
internal class JournalDaySheet(val day: JournalActivityDay, val entries: List<JournalDayEntry>) {
    val title = "${day.dayOfMonth} ${longMonthName(day.month)} ${day.year}"
}

internal fun JournalSheetPage.Day.resolve(
    overview: JournalPeriodOverview,
    history: JournalCountedReading? = null,
): JournalDaySheet? {
    val day = overview.activityDays.firstOrNull { it.localDayKey == key } ?: return null
    return JournalDaySheet(day, overview.dayEntries(day, history))
}
