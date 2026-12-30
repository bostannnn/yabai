package com.example.unifiedreader.feature.journal

/** What the ratings panel says: the ratings of what was read, and what was finished and waits for one. */
internal data class JournalRatingsModel(
    /** How many titles have a half star, one, one and a half ... five stars. */
    val halves: List<Int>,
    val average: Double,
    /** The one rated title, when there is exactly one. */
    val only: JournalItemSummary?,
    val waiting: List<JournalItemSummary>,
) {
    val count = halves.sum()
}

/** Null when nothing is rated and nothing waits, so the panel folds away. */
internal fun JournalPeriodOverview.ratings(titles: List<JournalReadItem> = browserTitles(null)): JournalRatingsModel? {
    val rated = titles.map(JournalReadItem::summary)
    val waiting = finishedItemsNeedingRating(this)
    if (rated.isEmpty() && waiting.isEmpty()) return null
    val ratings = rated.mapNotNull { it.entry?.rating?.coerceIn(1, HalfStars) }
    return JournalRatingsModel(
        halves = (1..HalfStars).map { half -> ratings.count { it == half } },
        average = if (ratings.isEmpty()) 0.0 else ratings.average() / 2,
        only = rated.singleOrNull(),
        waiting = waiting,
    )
}

/** "Average 3.8. 4 stars: 2, 5 stars: 1". */
internal fun JournalRatingsModel.spokenCounts(): String = halves
    .mapIndexedNotNull { index, count -> count.takeIf { it > 0 }?.let { "${halfStarLabel(index + 1)} stars: $it" } }
    .joinToString(", ", prefix = "Average ${formatJournalAverage(average)}. ")

/** "0.5", "4", "4.5". */
internal fun halfStarLabel(half: Int): String = if (half % 2 == 0) "${half / 2}" else "${half / 2}.5"

internal const val HalfStars = 10
