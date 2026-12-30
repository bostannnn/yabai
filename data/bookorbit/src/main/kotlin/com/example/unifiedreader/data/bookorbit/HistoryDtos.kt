package com.example.unifiedreader.data.bookorbit

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull

@Serializable
internal data class HistoryItemDto(
    val id: Long? = null,
    val bookId: Long? = null,
    val title: String? = null,
    val authors: List<String>? = null,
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
    val sources: List<String>? = null,
    val rating: Double? = null,
    val ratingExact: Double? = null,
    val highlightCount: Int? = null,
    val journalCount: Int? = null,
    val removedAt: String? = null,
)

internal fun HistoryItemDto.toDomain() = BookOrbitHistoryItem(
    id = id,
    bookId = bookId,
    title = title,
    authors = authors.orEmpty(),
    seriesName = seriesName,
    seriesIndex = seriesIndex,
    format = format,
    pageCount = pageCount,
    coverVersion = coverVersion,
    startedOn = startedOn,
    endedOn = endedOn,
    outcome = outcome,
    readNumber = readNumber,
    completedReads = completedReads,
    progressPercent = progressPercent,
    sessions = sessions,
    seconds = seconds,
    sources = sources.orEmpty(),
    rating = rating,
    ratingExact = ratingExact,
    highlightCount = highlightCount,
    journalCount = journalCount,
    removedAt = removedAt,
)

@Serializable
internal data class HistoryMonthDto(
    val month: String? = null,
    val reads: Int? = null,
    val completed: Int? = null,
    val rereads: Int? = null,
    val pages: Int? = null,
    val seconds: Long? = null,
)

internal fun HistoryMonthDto.toDomain() = BookOrbitHistoryMonth(
    month = month,
    reads = reads,
    completed = completed,
    rereads = rereads,
    pages = pages,
    seconds = seconds,
)

@Serializable
internal data class HistoryDto(
    val items: List<HistoryItemDto>,
    val offset: Int? = null,
    val limit: Int? = null,
    val total: Int? = null,
    val months: List<HistoryMonthDto>? = null,
)

internal fun HistoryDto.toDomain() = BookOrbitHistory(
    items = items.map { it.toDomain() },
    offset = offset,
    limit = limit,
    total = total,
    months = months.orEmpty().map { it.toDomain() },
)

@Serializable
internal data class SittingDto(
    val key: String? = null,
    val bookId: Long? = null,
    val medium: String? = null,
    val startedAt: String? = null,
    val endedAt: String? = null,
    val crossesMidnight: Boolean? = null,
    val seconds: Int? = null,
    val progressFrom: Double? = null,
    val progressTo: Double? = null,
    val devices: List<String>? = null,
    val formats: List<String>? = null,
    val sessions: List<SessionDto>? = null,
    val highlightCount: Int? = null,
)

internal fun SittingDto.toDomain() = BookOrbitSitting(
    key = key,
    bookId = bookId,
    medium = medium,
    startedAt = startedAt,
    endedAt = endedAt,
    crossesMidnight = crossesMidnight,
    seconds = seconds,
    progressFrom = progressFrom,
    progressTo = progressTo,
    devices = devices.orEmpty(),
    formats = formats.orEmpty(),
    sessions = sessions.orEmpty().map { it.toDomain(bookId) },
    highlightCount = highlightCount,
)

@Serializable
internal data class BriefDto(val sittings: List<SittingDto>)

@Serializable
internal data class FullDayDto(val day: TimelineDayDto)

@Serializable
internal data class TimelineDayDto(
    val day: String? = null,
    val seconds: Long? = null,
    val readingSeconds: Long? = null,
    val listeningSeconds: Long? = null,
    val removedSeconds: Long? = null,
    val sittings: List<SittingDto>? = null,
    val more: JsonElement? = null,
    val brief: BriefDto? = null,
)

internal fun TimelineDayDto.toDomain() = BookOrbitTimelineDay(
    day = day,
    seconds = seconds,
    readingSeconds = readingSeconds,
    listeningSeconds = listeningSeconds,
    removedSeconds = removedSeconds,
    incomplete = sittings == null || more != null && more != JsonNull,
    sittings = (sittings.orEmpty() + brief?.sittings.orEmpty()).map { it.toDomain() },
)

@Serializable
internal data class TimelineDto(
    val books: List<BookDto>? = null,
    val days: List<TimelineDayDto>,
    val nextCursor: String? = null,
    val timezone: String? = null,
)

internal fun TimelineDto.toDomain() = BookOrbitTimeline(
    books = books.orEmpty().map { it.toDomain() },
    days = days.map { it.toDomain() },
    nextCursor = nextCursor,
    timezone = timezone,
)
