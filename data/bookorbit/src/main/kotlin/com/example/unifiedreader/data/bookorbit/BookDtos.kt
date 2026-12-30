package com.example.unifiedreader.data.bookorbit

import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeParseException
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

// Cards carry strings, detail carries objects with a name.
private fun JsonElement.authorName(): String? = when (this) {
    is JsonPrimitive -> contentOrNull
    is JsonObject -> (get("name") as? JsonPrimitive)?.contentOrNull
    else -> null
}

@Serializable
internal data class LibraryDto(
    val id: Long? = null,
    val name: String? = null,
    val bookCount: Int? = null,
    val workCount: Int? = null,
    val coverAspectRatio: String? = null,
    val readOnly: Boolean? = null,
    val readingThreshold: Double? = null,
    val markAsFinishedPercentComplete: Double? = null,
    val formatPriority: List<String>? = null,
    val accessLevel: String? = null,
)

internal fun LibraryDto.toDomain() = BookOrbitLibrary(
    id = id,
    name = name,
    bookCount = bookCount,
    workCount = workCount,
    coverAspectRatio = coverAspectRatio,
    readOnly = readOnly,
    accessLevel = accessLevel,
    readingThreshold = readingThreshold,
    markAsFinishedPercentComplete = markAsFinishedPercentComplete,
    formatPriority = formatPriority.orEmpty(),
)

@Serializable
internal data class BookFileDto(
    val id: Long? = null,
    val format: String? = null,
    val role: String? = null,
    val sizeBytes: Long? = null,
    val absolutePath: String? = null,
    val filename: String? = null,
    val fileHash: String? = null,
    val contentVersion: String? = null,
    val createdAt: String? = null,
)

internal fun BookFileDto.toDomain() = BookOrbitBookFile(
    id = id,
    format = format,
    role = role,
    sizeBytes = sizeBytes,
    absolutePath = absolutePath,
    filename = filename,
    fileHash = fileHash,
    contentVersion = contentVersion,
    createdAt = createdAt,
)

@Serializable
internal data class SeriesMembershipDto(
    val seriesId: Long? = null,
    val seriesName: String? = null,
    val seriesIndex: String? = null,
    val unit: String? = null,
    val volumeIndex: String? = null,
    val displayOrder: Int? = null,
    val expectedBookCount: Int? = null,
    val kind: String? = null,
)

internal fun SeriesMembershipDto.toDomain() = BookOrbitSeriesMembership(
    seriesId = seriesId,
    seriesName = seriesName,
    seriesIndex = seriesIndex,
    unit = unit,
    volumeIndex = volumeIndex,
    displayOrder = displayOrder,
    expectedBookCount = expectedBookCount,
    kind = kind,
)

@Serializable
internal data class ReadStatusDto(
    val status: String? = null,
    val source: String? = null,
    val startedAt: String? = null,
    val finishedAt: String? = null,
    val updatedAt: String? = null,
)

// A status is a calendar day even when detail encodes it with a time and offset.
private fun String.statusDay(): LocalDate = try {
    if ('T' in this) LocalDate.parse(this, DateTimeFormatter.ISO_DATE_TIME) else LocalDate.parse(this)
} catch (_: DateTimeParseException) {
    throw SerializationException("Invalid BookOrbit status date.")
}

internal fun ReadStatusDto.toDomain() = BookOrbitReadStatus(
    status = status,
    source = source,
    startedAt = startedAt?.statusDay(),
    finishedAt = finishedAt?.statusDay(),
    updatedAt = updatedAt,
)

// Explicit null means the server confirmed there is no status. An omitted field cannot confirm that.
private val MissingStatus = ReadStatusDto()

@Serializable
internal data class BookDto(
    val id: Long? = null,
    val libraryId: Long? = null,
    val libraryName: String? = null,
    val libraryReadOnly: Boolean? = null,
    val status: String? = null,
    val title: String? = null,
    val sortTitle: String? = null,
    val subtitle: String? = null,
    val description: String? = null,
    val authors: List<JsonElement>? = null,
    val publisher: String? = null,
    val publishedDate: String? = null,
    val publishedYear: Int? = null,
    val language: String? = null,
    val pageCount: Int? = null,
    val isbn10: String? = null,
    val isbn13: String? = null,
    val genres: List<String>? = null,
    val tags: List<String>? = null,
    val seriesId: Long? = null,
    val seriesName: String? = null,
    val seriesIndex: String? = null,
    val seriesUnit: String? = null,
    val seriesVolumeIndex: String? = null,
    val seriesMemberships: List<SeriesMembershipDto>? = null,
    val files: List<BookFileDto>? = null,
    val readStatus: ReadStatusDto? = MissingStatus,
    val readingProgress: Double? = null,
    val rating: Double? = null,
    val ratingExact: Double? = null,
    val personalNote: String? = null,
    val personalNoteUpdatedAt: String? = null,
    val collections: List<CollectionDto>? = null,
    val coverAspectRatio: String? = null,
    val coverVersion: String? = null,
    val hasCover: Boolean? = null,
    val addedAt: String? = null,
    val updatedAt: String? = null,
    val lastReadAt: String? = null,
)

internal fun BookDto.toDomain() = BookOrbitBook(
    hasReadStatus = readStatus !== MissingStatus,
    id = id,
    libraryId = libraryId,
    libraryName = libraryName,
    libraryReadOnly = libraryReadOnly,
    status = status,
    title = title,
    sortTitle = sortTitle,
    subtitle = subtitle,
    description = description,
    authors = authors.orEmpty().mapNotNull { it.authorName() },
    publisher = publisher,
    publishedDate = publishedDate,
    publishedYear = publishedYear,
    language = language,
    pageCount = pageCount,
    isbn10 = isbn10,
    isbn13 = isbn13,
    genres = genres.orEmpty(),
    tags = tags.orEmpty(),
    seriesId = seriesId,
    seriesName = seriesName,
    seriesIndex = seriesIndex,
    seriesUnit = seriesUnit,
    seriesVolumeIndex = seriesVolumeIndex,
    seriesMemberships = seriesMemberships.orEmpty().map { it.toDomain() },
    files = files.orEmpty().map { it.toDomain() },
    readStatus = readStatus?.takeUnless { it === MissingStatus }?.toDomain(),
    readingProgress = readingProgress,
    rating = rating,
    ratingExact = ratingExact,
    personalNote = personalNote,
    personalNoteUpdatedAt = personalNoteUpdatedAt,
    collections = collections.orEmpty().map { it.toDomain() },
    coverAspectRatio = coverAspectRatio,
    coverVersion = coverVersion,
    hasCover = hasCover,
    addedAt = addedAt,
    lastReadAt = lastReadAt,
    updatedAt = updatedAt,
)
