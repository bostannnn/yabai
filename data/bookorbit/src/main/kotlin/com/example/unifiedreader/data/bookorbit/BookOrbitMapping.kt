package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.isComicReaderFormat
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

fun BookOrbitBook.hasSupportedPrimaryFile(): Boolean = when (primaryFile?.format?.lowercase()) {
    "epub", "pdf", "cbz", "cbr", "cb7" -> true
    else -> false
}

/** Preserve the fields that only the journal and series adapters can use outside ReadableItem. */
data class BookOrbitCatalogEntry(
    val item: ReadableItem,
    val progress: ReadingProgress?,
    val readStatus: BookOrbitReadStatus?,
    val personalRating: Double?,
    val seriesIndex: String?,
    val updatedAt: String? = null,
    val lastReadAt: String? = null,
    val rawProgress: Double? = progress?.percent?.times(PERCENT_SCALE),
    val hasPersonalNote: Boolean = false,
    val hasReadStatus: Boolean = readStatus != null,
    val primarySize: Long? = null,
)

fun BookOrbitBook.toCatalogEntry(thumbnailUrl: (Long) -> String): BookOrbitCatalogEntry? {
    if (!hasSupportedPrimaryFile()) return null
    val bookId = id.requiredId()
    val library = libraryId.requiredId()
    val file = checkNotNull(primaryFile)
    val fileId = file.id.requiredId()
    val type = checkNotNull(file.format).uppercase()
    // CB7 uses the image-stream reader only. Retain its real type for download and history policy.
    val format = if (type == "CB7") FormatType.CBZ else FormatType.valueOf(type)
    val comic = format.isComicReaderFormat()
    val details = seriesDetails()
    val index = details.index
    val ownTitle = title?.takeIf(String::isNotBlank) ?: file.filename?.takeIf(String::isNotBlank)
    val item = ReadableItem(
        id = source.remoteItemId(bookId.toString()),
        sourceType = source,
        libraryId = source.remoteLibraryId(library.toString()),
        remoteId = bookId.toString(),
        remoteFileId = fileId.toString(),
        remoteFileType = type,
        setAside = readStatus.setAsideStatus(),
        remoteSeries = (details.id)?.let {
            RemoteSeries(it, index?.toDoubleOrNull()?.takeIf(Double::isFinite), grouped = comic)
        },
        title = ownTitle ?: "Book $bookId",
        format = format,
        pageCount = pageCount,
        coverUrl = versionedCover(bookId, thumbnailUrl),
        description = description,
        addedAtEpochMillis = addedAt.toServerEpochMillisOrNull(),
        publishedYear = publishedYear ?: publishedDate?.take(YEAR_LENGTH)?.toIntOrNull(),
        comicMetadata = if (comic) ComicMetadata(
            series = details.name,
            issueTitle = ownTitle,
            issueNumber = index?.let { if (details.wholeVolume) "v$it" else it },
            volume = details.volume ?: index?.takeIf { details.wholeVolume },
            writers = authors.filter(String::isNotBlank),
            publishers = listOfNotNull(publisher),
            genres = genres,
            tags = tags,
            languages = listOfNotNull(language),
        ) else null,
        bookMetadata = if (comic) null else BookMetadata(
            author = authors.firstOrNull(String::isNotBlank),
            authors = authors.filter(String::isNotBlank),
            seriesName = details.name,
            publishers = listOfNotNull(publisher),
            genres = genres,
            tags = tags,
            languages = listOfNotNull(language),
        ),
    )
    return BookOrbitCatalogEntry(
        item, readingProgressFor(item.id), readStatus, personalRating, index, updatedAt, lastReadAt, readingProgress,
        hasReadStatus = hasReadStatus,
        primarySize = file.sizeBytes,
        hasPersonalNote = notePresent(),
    )
}

fun BookOrbitReadStatus?.setAsideStatus(): LibraryReadingStatus? = when (this?.status) {
    BookOrbitStatus.ON_HOLD.value -> LibraryReadingStatus.ON_HOLD
    BookOrbitStatus.ABANDONED.value -> LibraryReadingStatus.DROPPED
    else -> null
}

private fun BookOrbitBook.versionedCover(bookId: Long, thumbnailUrl: (Long) -> String): String? =
    if (hasCover == false) null else thumbnailUrl(bookId) + coverVersion
        ?.takeIf(String::isNotBlank)?.let { "?v=${it.encodeURLParameter()}" }.orEmpty()

private fun BookOrbitBook.notePresent() = !personalNote.isNullOrBlank() || personalNoteUpdatedAt != null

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

private class SeriesDetails(
    val id: Long?,
    val name: String?,
    val index: String?,
    val volume: String?,
    val wholeVolume: Boolean,
)

private fun BookOrbitBook.seriesDetails(): SeriesDetails {
    val membership = seriesMemberships.firstOrNull { seriesId == null || it.seriesId == seriesId }
    val series = (seriesName ?: membership?.seriesName)?.trim()?.takeIf(String::isNotEmpty)
    val unit = seriesUnit ?: membership?.unit
    val volume = seriesVolumeIndex ?: membership?.volumeIndex
    val wholeVolume = unit.equals("volume", ignoreCase = true)
    val index = (seriesIndex ?: membership?.seriesIndex ?: volume?.takeIf { wholeVolume })?.trim()?.ifBlank { null }
    return SeriesDetails(seriesId ?: membership?.seriesId, series, index, volume, wholeVolume)
}
