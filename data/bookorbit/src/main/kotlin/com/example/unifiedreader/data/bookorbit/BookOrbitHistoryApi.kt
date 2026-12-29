package com.example.unifiedreader.data.bookorbit

import io.ktor.client.request.parameter

private const val HISTORY_LIMIT = 200
private const val TIMELINE_LIMIT = 31

interface BookOrbitHistoryApi {
    suspend fun getHistory(limit: Int = HISTORY_LIMIT, offset: Int = 0): BookOrbitHistory

    /** Returns null without contacting an unsupported route. Use getSessionTimeline on older servers. */
    suspend fun getTimelineDays(
        server: BookOrbitServerInfo,
        limit: Int = TIMELINE_LIMIT,
        cursor: String? = null,
    ): BookOrbitTimeline?

    suspend fun getSessionTimeline(year: Int, week: Int): BookOrbitSessionWeek
}

internal class HistoryApi(private val http: BookOrbitHttp) : BookOrbitHistoryApi {
    override suspend fun getHistory(limit: Int, offset: Int): BookOrbitHistory {
        require(limit in 1..HISTORY_LIMIT && offset >= 0)
        return http.read<HistoryDto>("reading-history") {
            parameter("limit", limit)
            parameter("offset", offset)
        }.toDomain()
    }

    override suspend fun getTimelineDays(server: BookOrbitServerInfo, limit: Int, cursor: String?): BookOrbitTimeline? {
        if (!server.hasFeature("reading-timeline")) return null
        require(limit in 1..TIMELINE_LIMIT)
        return http.read<TimelineDto>("reading-timeline/days") {
            parameter("limit", limit)
            cursor?.let { parameter("cursor", it) }
        }.toDomain()
    }

    override suspend fun getSessionTimeline(year: Int, week: Int) = http.read<SessionWeekDto>("user-statistics/session-timeline") {
        parameter("year", year)
        parameter("week", week)
    }.toDomain()
}
