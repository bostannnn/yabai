package com.example.unifiedreader.data.bookorbit

import kotlinx.serialization.Serializable

data class BookOrbitSession(
    val id: Long? = null,
    val bookId: Long? = null,
    val bookFileId: Long? = null,
    val bookTitle: String? = null,
    val bookFormat: String? = null,
    val bookSource: String? = null,
    val startedAt: String? = null,
    val endedAt: String? = null,
    val durationSeconds: Int? = null,
    val secondsOnDay: Int? = null,
    val progressDelta: Double? = null,
    val endProgress: Double? = null,
    val progressFrom: Double? = null,
    val progressTo: Double? = null,
    val format: String? = null,
    val source: String? = null,
    val attemptId: Long? = null,
    val sessionType: String? = null,
    val device: String? = null,
    val hasStart: Boolean = progressFrom != null || progressDelta != null,
    val hasEnd: Boolean = endProgress != null || progressTo != null,
)

data class BookOrbitSessionStats(
    val totalSessions: Int? = null,
    val totalSeconds: Long? = null,
    val avgDurationSeconds: Double? = null,
    val firstSessionAt: String? = null,
    val lastSessionAt: String? = null,
    val lastReadAt: String? = null,
    val latestEndProgress: Double? = null,
    val longestSessionSeconds: Int? = null,
    val longestSessionAt: String? = null,
    val backtrackCount: Int? = null,
)

data class BookOrbitSessionWeek(
    val year: Int? = null,
    val week: Int? = null,
    val weekStart: String? = null,
    val weekEnd: String? = null,
    val items: List<BookOrbitSession> = emptyList(),
)

data class BookOrbitSessionPage(
    val items: List<BookOrbitSession>,
    val total: Int,
    val page: Int,
    val pageSize: Int,
    val stats: BookOrbitSessionStats? = null,
)

@Serializable
internal data class SessionDto(
    val sessionId: Long? = null,
    val id: Long? = null,
    val bookId: Long? = null,
    val bookFileId: Long? = null,
    val bookTitle: String? = null,
    val bookFormat: String? = null,
    val bookSource: String? = null,
    val startedAt: String? = null,
    val endedAt: String? = null,
    val durationSeconds: Int? = null,
    val secondsOnDay: Int? = null,
    val progressDelta: Double? = Double.NaN,
    val endProgress: Double? = Double.NaN,
    val progressFrom: Double? = Double.NaN,
    val progressTo: Double? = Double.NaN,
    val format: String? = null,
    val source: String? = null,
    val attemptId: Long? = null,
    val sessionType: String? = null,
    val device: String? = null,
)

internal fun SessionDto.toDomain(parentBookId: Long? = null) = BookOrbitSession(
    id = id ?: sessionId,
    bookId = bookId ?: parentBookId,
    bookFileId = bookFileId,
    bookTitle = bookTitle,
    bookFormat = bookFormat,
    bookSource = bookSource,
    startedAt = startedAt,
    endedAt = endedAt,
    durationSeconds = durationSeconds,
    secondsOnDay = secondsOnDay,
    progressDelta = progressDelta?.takeIf(Double::isFinite),
    endProgress = endProgress?.takeIf(Double::isFinite),
    progressFrom = progressFrom?.takeIf(Double::isFinite),
    progressTo = progressTo?.takeIf(Double::isFinite),
    format = format,
    source = source,
    attemptId = attemptId,
    sessionType = sessionType,
    device = device,
    // NaN is a decoder-only default for an omitted field. JSON null is an explicit clear.
    hasStart = progressFrom?.isNaN() != true || progressDelta?.isNaN() != true,
    hasEnd = endProgress?.isNaN() != true || progressTo?.isNaN() != true,
)

@Serializable
internal data class SessionStatsDto(
    val totalSessions: Int? = null,
    val totalSeconds: Long? = null,
    val avgDurationSeconds: Double? = null,
    val firstSessionAt: String? = null,
    val lastSessionAt: String? = null,
    val lastReadAt: String? = null,
    val latestEndProgress: Double? = null,
    val longestSessionSeconds: Int? = null,
    val longestSessionAt: String? = null,
    val backtrackCount: Int? = null,
)

internal fun SessionStatsDto.toDomain() = BookOrbitSessionStats(
    totalSessions = totalSessions,
    totalSeconds = totalSeconds,
    avgDurationSeconds = avgDurationSeconds,
    firstSessionAt = firstSessionAt,
    lastSessionAt = lastSessionAt,
    lastReadAt = lastReadAt,
    latestEndProgress = latestEndProgress,
    longestSessionSeconds = longestSessionSeconds,
    longestSessionAt = longestSessionAt,
    backtrackCount = backtrackCount,
)

@Serializable
internal data class SessionWeekDto(
    val year: Int? = null,
    val week: Int? = null,
    val weekStart: String? = null,
    val weekEnd: String? = null,
    val items: List<SessionDto>,
)

internal fun SessionWeekDto.toDomain() = BookOrbitSessionWeek(
    year = year,
    week = week,
    weekStart = weekStart,
    weekEnd = weekEnd,
    items = items.map { it.toDomain() },
)

@Serializable
internal data class SessionPageDto(
    val items: List<SessionDto>,
    val total: Int,
    val page: Int? = null,
    val pageSize: Int? = null,
    val stats: SessionStatsDto? = null,
)

internal fun SessionPageDto.toDomain(bookId: Long, requestedPage: Int, requestedSize: Int) = BookOrbitSessionPage(
    items = items.map { it.toDomain(bookId) },
    total = total,
    page = page ?: requestedPage,
    pageSize = pageSize ?: requestedSize,
    stats = stats?.toDomain(),
)
