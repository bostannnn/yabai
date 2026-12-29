package com.example.unifiedreader.data.bookorbit

data class BookOrbitHistoryItem(
    val id: Long? = null,
    val bookId: Long? = null,
    val title: String? = null,
    val authors: List<String> = emptyList(),
    val seriesName: String? = null,
    val seriesIndex: String? = null,
    val format: String? = null,
    val pageCount: Int? = null,
    val coverVersion: String? = null,
    val startedOn: String? = null,
    val endedOn: String? = null,
    val outcome: String? = null,
    val readNumber: Int? = null,
    val completedReads: Int? = null,
    val progressPercent: Double? = null,
    val sessions: Int? = null,
    val seconds: Long? = null,
    val sources: List<String> = emptyList(),
    val rating: Double? = null,
    val ratingExact: Double? = null,
    val highlightCount: Int? = null,
    val journalCount: Int? = null,
    val removedAt: String? = null,
) {
    val personalRating: Double? get() = ratingExact ?: rating
}

data class BookOrbitHistoryMonth(
    val month: String? = null,
    val reads: Int? = null,
    val completed: Int? = null,
    val rereads: Int? = null,
    val pages: Int? = null,
    val seconds: Long? = null,
)

data class BookOrbitHistory(
    val items: List<BookOrbitHistoryItem> = emptyList(),
    val offset: Int? = null,
    val limit: Int? = null,
    val total: Int? = null,
    val months: List<BookOrbitHistoryMonth> = emptyList(),
)

data class BookOrbitSitting(
    val key: String? = null,
    val bookId: Long? = null,
    val medium: String? = null,
    val startedAt: String? = null,
    val endedAt: String? = null,
    val crossesMidnight: Boolean? = null,
    val seconds: Int? = null,
    val progressFrom: Double? = null,
    val progressTo: Double? = null,
    val devices: List<String> = emptyList(),
    val formats: List<String> = emptyList(),
    val sessions: List<BookOrbitSession> = emptyList(),
    val highlightCount: Int? = null,
)

data class BookOrbitTimelineDay(
    val day: String? = null,
    val seconds: Long? = null,
    val readingSeconds: Long? = null,
    val listeningSeconds: Long? = null,
    val removedSeconds: Long? = null,
    val sittings: List<BookOrbitSitting> = emptyList(),
    val incomplete: Boolean = false,
)

data class BookOrbitTimeline(
    val books: List<BookOrbitBook> = emptyList(),
    val days: List<BookOrbitTimelineDay> = emptyList(),
    val nextCursor: String? = null,
    val timezone: String? = null,
)
