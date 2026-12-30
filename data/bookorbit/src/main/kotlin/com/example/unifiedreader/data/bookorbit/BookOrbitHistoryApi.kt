package com.example.unifiedreader.data.bookorbit

import io.ktor.client.request.parameter

private const val HISTORY_LIMIT = 200
private const val TIMELINE_LIMIT = 31

interface BookOrbitHistoryApi {
    suspend fun getHistory(limit: Int = HISTORY_LIMIT, offset: Int = 0, libraryId: Long? = null): BookOrbitHistory

    /** Returns null without contacting an unsupported route. Use getSessionTimeline on older servers. */
    suspend fun getTimelineDays(
        server: BookOrbitServerInfo,
        limit: Int = TIMELINE_LIMIT,
        cursor: String? = null,
        libraryId: Long? = null,
    ): BookOrbitTimeline?

    suspend fun getTimelineDay(day: String, libraryId: Long? = null): BookOrbitTimelineDay

    suspend fun getSessionTimeline(year: Int, week: Int): BookOrbitSessionWeek
}

internal class HistoryApi(private val http: BookOrbitHttp) : BookOrbitHistoryApi {
    override suspend fun getHistory(limit: Int, offset: Int, libraryId: Long?): BookOrbitHistory {
        require(limit in 1..HISTORY_LIMIT && offset >= 0)
        return http.read<HistoryDto>("reading-history") {
            libraryId?.let { parameter("libraryId", it) }
            parameter("limit", limit)
            parameter("offset", offset)
            for (outcome in listOf("completed", "skimmed", "abandoned")) parameter("outcomes", outcome)
        }.toDomain()
    }

    override suspend fun getTimelineDays(server: BookOrbitServerInfo, limit: Int, cursor: String?, libraryId: Long?): BookOrbitTimeline? {
        if (!server.hasFeature("reading-timeline")) return null
        require(limit in 1..TIMELINE_LIMIT)
        return http.read<TimelineDto>("reading-timeline/days") {
            libraryId?.let { parameter("libraryId", it) }
            parameter("limit", limit)
            cursor?.let { parameter("cursor", it) }
        }.toDomain()
    }

    override suspend fun getTimelineDay(day: String, libraryId: Long?): BookOrbitTimelineDay {
        val date = java.time.LocalDate.parse(day)
        return http.read<FullDayDto>("reading-timeline/days/$date") {
            libraryId?.let { parameter("libraryId", it) }
        }.day.toDomain().also { require(it.day == day) }
    }

    override suspend fun getSessionTimeline(year: Int, week: Int) = http.read<SessionWeekDto>("user-statistics/session-timeline") {
        parameter("year", year)
        parameter("week", week)
    }.toDomain()
}
