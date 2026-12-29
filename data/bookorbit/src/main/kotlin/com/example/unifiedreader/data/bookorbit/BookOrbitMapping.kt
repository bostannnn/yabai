package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import io.ktor.http.encodeURLParameter
import java.time.ZoneOffset
import kotlinx.serialization.SerializationException

private const val YEAR_LENGTH = 4
private const val PERCENT_SCALE = 100.0
private fun Long?.requiredId(): Long = this ?: throw SerializationException("Missing BookOrbit identifier.")

private val source = SourceType.BOOKORBIT

fun BookOrbitLibrary.toLibrary(): Library {
    val remoteId = id?.toString() ?: throw SerializationException("Missing BookOrbit library ID.")
    return Library(
        id = source.remoteLibraryId(remoteId),
        sourceType = source,
        title = name?.takeIf(String::isNotBlank) ?: "Library $remoteId",
        remoteId = remoteId,
        contentType = LibraryContentType.BOOKS,
    )
}

// Until grouping is per library, never expose a comic as an individual book.
fun BookOrbitBook.hasSupportedPrimaryFile(): Boolean = when (primaryFile?.format?.lowercase()) {
    "epub", "pdf" -> true
    else -> false
}

/** Preserve the fields that only the journal and series adapters can use outside ReadableItem. */
data class BookOrbitCatalogEntry(
    val item: ReadableItem,
    val progress: ReadingProgress?,
    val readStatus: BookOrbitReadStatus?,
    val personalRating: Double?,
    val seriesIndex: String?,
)

fun BookOrbitBook.toCatalogEntry(thumbnailUrl: (Long) -> String): BookOrbitCatalogEntry? {
    if (!hasSupportedPrimaryFile()) return null
    val bookId = id.requiredId()
    val library = libraryId.requiredId()
    val file = checkNotNull(primaryFile)
    val fileId = file.id.requiredId()
    val format = FormatType.valueOf(checkNotNull(file.format).uppercase())
    val item = ReadableItem(
        id = source.remoteItemId(bookId.toString()),
        sourceType = source,
        libraryId = source.remoteLibraryId(library.toString()),
        remoteId = bookId.toString(),
        remoteFileId = fileId.toString(),
        remoteFileType = format.name,
        title = title?.takeIf(String::isNotBlank) ?: file.filename?.takeIf(String::isNotBlank) ?: "Book $bookId",
        format = format,
        pageCount = pageCount,
        coverUrl = if (hasCover == false) null else thumbnailUrl(bookId) + coverVersion
            ?.takeIf(String::isNotBlank)?.let { "?v=${it.encodeURLParameter()}" }.orEmpty(),
        description = description,
        addedAtEpochMillis = addedAt.toServerEpochMillisOrNull(),
        publishedYear = publishedYear ?: publishedDate?.take(YEAR_LENGTH)?.toIntOrNull(),
        bookMetadata = BookMetadata(
            author = authors.firstOrNull(String::isNotBlank),
            authors = authors.filter(String::isNotBlank),
            seriesName = (seriesName ?: seriesMemberships.firstOrNull()?.seriesName)?.trim()?.takeIf(String::isNotEmpty),
            publishers = listOfNotNull(publisher),
            genres = genres,
            tags = tags,
            languages = listOfNotNull(language),
        ),
    )
    return BookOrbitCatalogEntry(
        item, readingProgressFor(item.id), readStatus, personalRating, seriesIndex ?: seriesMemberships.firstOrNull()?.seriesIndex,
    )
}

private fun BookOrbitBook.readingProgressFor(itemId: String): ReadingProgress? {
    val status = readStatus?.status
    val finished = status == BookOrbitStatus.READ.value
    val fraction = readingProgress?.takeIf(Double::isFinite)?.let { (it / PERCENT_SCALE).coerceIn(0.0, 1.0) }
    if (status == BookOrbitStatus.UNREAD.value || (!finished && (fraction ?: 0.0) == 0.0)) return null
    val day = readStatus?.finishedAt ?: readStatus?.startedAt
    return ReadingProgress(
        itemId = itemId,
        locatorType = LocatorType.PERCENT,
        percent = fraction ?: 1.0,
        isFinished = finished,
        updatedAtEpochMillis = readStatus?.updatedAt.toServerEpochMillisOrNull()
            ?: day?.atStartOfDay(ZoneOffset.UTC)?.toInstant()?.toEpochMilli(),
    )
}
