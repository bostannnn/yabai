package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.LibraryGridRoot
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.librarySortIndexKey
import com.example.unifiedreader.core.model.libraryRootFacetEntries
import com.example.unifiedreader.core.model.normalizedAuthors
import com.example.unifiedreader.core.model.primaryAuthor

fun Library.toEntity(): LibraryEntity = LibraryEntity(
    id = id,
    sourceType = sourceType.name,
    title = title,
    remoteId = remoteId,
    contentType = contentType.name,
)

fun Library.toRemoteLibraryCacheEntity(
    baseUrl: String,
    username: String,
): RemoteLibraryCacheEntity = RemoteLibraryCacheEntity(
    sourceType = sourceType.name,
    baseUrl = baseUrl,
    username = username,
    libraryId = id,
    title = title,
    remoteId = remoteId,
    contentType = contentType.name,
)

fun LibraryEntity.toDomainOrNull(): Library? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    return Library(
        id = id,
        sourceType = source,
        title = title,
        remoteId = remoteId,
        contentType = contentType.toLibraryContentType(),
    )
}

fun RemoteLibraryCacheEntity.toDomainOrNull(): Library? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    return Library(
        id = libraryId,
        sourceType = source,
        title = title,
        remoteId = remoteId,
        contentType = contentType.toLibraryContentType(),
    )
}

fun ReadableItem.toEntity(
    updatedAtEpochMillis: Long,
): ReadableItemEntity = ReadableItemEntity(
    id = id,
    sourceType = sourceType.name,
    libraryId = libraryId,
    remoteId = remoteId,
    isLocalImport = isLocalImport,
    remoteFileId = remoteFileId,
    remoteFileType = storedFileType(),
    title = title,
    format = format.name,
    kind = kind.name,
    pageCount = pageCount,
    coverUrl = coverUrl,
    seriesCoverUrl = seriesCoverUrl,
    description = description,
    addedAtEpochMillis = addedAtEpochMillis,
    publishedYear = publishedYear,
    bookAuthor = bookMetadata?.primaryAuthor(),
    bookAuthorsJson = encodeMetadataValues(bookMetadata?.normalizedAuthors()),
    bookSeriesName = bookMetadata?.seriesName,
    bookPublishersJson = encodeMetadataValues(bookMetadata?.publishers),
    bookGenresJson = encodeMetadataValues(bookMetadata?.genres),
    bookTagsJson = encodeMetadataValues(bookMetadata?.tags),
    bookLanguagesJson = encodeMetadataValues(bookMetadata?.languages),
    bookMoodsJson = encodeMetadataValues(bookMetadata?.moods),
    comicSeries = comicMetadata?.series,
    comicIssueTitle = comicMetadata?.issueTitle,
    comicVolume = comicMetadata?.volume,
    comicIssueNumber = comicMetadata?.issueNumber,
    comicWritersJson = encodeMetadataValues(comicMetadata?.writers),
    comicPencillersJson = encodeMetadataValues(comicMetadata?.pencillers),
    comicPublishersJson = encodeMetadataValues(comicMetadata?.publishers),
    comicGenresJson = encodeMetadataValues(comicMetadata?.genres),
    comicTagsJson = encodeMetadataValues(comicMetadata?.tags),
    comicLanguagesJson = encodeMetadataValues(comicMetadata?.languages),
    comicLocationsJson = encodeMetadataValues(comicMetadata?.locations),
    updatedAtEpochMillis = updatedAtEpochMillis,
)

// The library projection already has all the stored metadata columns. Only grid roots carry issueCount.
fun ReadableItemEntity.toDomainOrNull(): ReadableItem? = ReadableItemLibraryEntity(
    id = id,
    sourceType = sourceType,
    libraryId = libraryId,
    remoteId = remoteId,
    isLocalImport = isLocalImport,
    remoteFileId = remoteFileId,
    remoteFileType = remoteFileType,
    title = title,
    format = format,
    kind = kind,
    pageCount = pageCount,
    coverUrl = coverUrl,
    seriesCoverUrl = seriesCoverUrl,
    description = description,
    addedAtEpochMillis = addedAtEpochMillis,
    publishedYear = publishedYear,
    bookAuthor = bookAuthor,
    bookAuthorsJson = bookAuthorsJson,
    bookSeriesName = bookSeriesName,
    bookPublishersJson = bookPublishersJson,
    bookGenresJson = bookGenresJson,
    bookTagsJson = bookTagsJson,
    bookLanguagesJson = bookLanguagesJson,
    bookMoodsJson = bookMoodsJson,
    comicSeries = comicSeries,
    comicIssueTitle = comicIssueTitle,
    comicVolume = comicVolume,
    comicIssueNumber = comicIssueNumber,
    comicWritersJson = comicWritersJson,
    comicPencillersJson = comicPencillersJson,
    comicPublishersJson = comicPublishersJson,
    comicGenresJson = comicGenresJson,
    comicTagsJson = comicTagsJson,
    comicLanguagesJson = comicLanguagesJson,
    comicLocationsJson = comicLocationsJson,
).toDomainOrNull()

fun ReadableItemLibraryEntity.toDomainOrNull(): ReadableItem? = decodeItem(issueCount = null)

private fun ReadableItemLibraryEntity.decodeItem(issueCount: Int?): ReadableItem? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    val status = remoteFileType.storedStatus(source)
    val series = remoteFileType.storedSeries(source)
    return ReadableItem(
        id = id,
        sourceType = source,
        libraryId = libraryId,
        remoteId = remoteId,
        isLocalImport = isLocalImport,
        remoteFileId = remoteFileId,
        remoteFileType = remoteFileType.withoutStatus(status).fileType(series),
        setAside = status,
        remoteSeries = series,
        title = title,
        format = format.toFormatType(),
        kind = kind.toReadableItemKind(),
        pageCount = pageCount,
        coverUrl = coverUrl,
        seriesCoverUrl = seriesCoverUrl,
        description = description,
        addedAtEpochMillis = addedAtEpochMillis,
        publishedYear = publishedYear,
        issueCount = issueCount,
        bookMetadata = CatalogMetadataDecoder.book(this),
        comicMetadata = CatalogMetadataDecoder.comic(this),
    )
}

fun ReadableItem.toGridRootEntity(): LibraryGridRootEntity = LibraryGridRootEntity(
    id = id,
    sourceType = sourceType.name,
    libraryId = libraryId,
    remoteId = remoteId,
    isLocalImport = isLocalImport,
    remoteFileId = remoteFileId,
    remoteFileType = storedFileType(),
    title = title,
    format = format.name,
    kind = kind.name,
    pageCount = pageCount,
    coverUrl = coverUrl,
    seriesCoverUrl = seriesCoverUrl,
    description = description,
    addedAtEpochMillis = addedAtEpochMillis,
    issueCount = issueCount,
    bookAuthor = bookMetadata?.primaryAuthor(),
    bookAuthorsJson = encodeMetadataValues(bookMetadata?.normalizedAuthors()),
    bookSeriesName = bookMetadata?.seriesName,
    bookPublishersJson = encodeMetadataValues(bookMetadata?.publishers),
    bookGenresJson = encodeMetadataValues(bookMetadata?.genres),
    bookTagsJson = encodeMetadataValues(bookMetadata?.tags),
    bookLanguagesJson = encodeMetadataValues(bookMetadata?.languages),
    comicSeries = comicMetadata?.series,
    comicIssueTitle = comicMetadata?.issueTitle,
    comicVolume = comicMetadata?.volume,
    comicIssueNumber = comicMetadata?.issueNumber,
    comicWritersJson = encodeMetadataValues(comicMetadata?.writers),
    comicPencillersJson = encodeMetadataValues(comicMetadata?.pencillers),
    comicPublishersJson = encodeMetadataValues(comicMetadata?.publishers),
    comicGenresJson = encodeMetadataValues(comicMetadata?.genres),
    comicTagsJson = encodeMetadataValues(comicMetadata?.tags),
    comicLanguagesJson = encodeMetadataValues(comicMetadata?.languages),
    sortTitleKey = librarySortIndexKey(LibrarySortMode.TITLE),
    sortAuthorKey = librarySortIndexKey(LibrarySortMode.AUTHOR),
    sortSeriesKey = librarySortIndexKey(LibrarySortMode.SERIES),
)

fun LibraryGridRoot.toMemberEntities(): List<LibraryRootMemberEntity> =
    memberItemIds.map { itemId ->
        LibraryRootMemberEntity(rootId = root.id, itemId = itemId, sourceType = root.sourceType.name, libraryId = root.libraryId)
    }

fun ReadableItem.toRootFacetEntities(): List<LibraryRootFacetEntity> =
    libraryRootFacetEntries().map { entry ->
        LibraryRootFacetEntity(
            rootId = id, sourceType = sourceType.name, libraryId = libraryId,
            dimension = entry.dimension.name, value = entry.value,
        )
    }

fun LibraryGridRootEntity.toDomainOrNull(): ReadableItem? = ReadableItemLibraryEntity(
    id = id,
    sourceType = sourceType,
    libraryId = libraryId,
    remoteId = remoteId,
    isLocalImport = isLocalImport,
    remoteFileId = remoteFileId,
    remoteFileType = remoteFileType,
    title = title,
    format = format,
    kind = kind,
    pageCount = pageCount,
    coverUrl = coverUrl,
    seriesCoverUrl = seriesCoverUrl,
    description = description,
    addedAtEpochMillis = addedAtEpochMillis,
    bookAuthor = bookAuthor,
    bookAuthorsJson = bookAuthorsJson,
    bookSeriesName = bookSeriesName,
    bookPublishersJson = bookPublishersJson,
    bookGenresJson = bookGenresJson,
    bookTagsJson = bookTagsJson,
    bookLanguagesJson = bookLanguagesJson,
    comicSeries = comicSeries,
    comicIssueTitle = comicIssueTitle,
    comicVolume = comicVolume,
    comicIssueNumber = comicIssueNumber,
    comicWritersJson = comicWritersJson,
    comicPencillersJson = comicPencillersJson,
    comicPublishersJson = comicPublishersJson,
    comicGenresJson = comicGenresJson,
    comicTagsJson = comicTagsJson,
    comicLanguagesJson = comicLanguagesJson,
).decodeItem(issueCount)

/**
 * Lightweight member item for paged-window badge rollups. Only the fields the rollups read are
 * populated (series grouping, progress summaries, download-action resolution); the rest keep their
 * [ReadableItem] defaults. `comicSeries` is carried as [ComicMetadata.series] purely as the
 * grouping-key fallback used when `remoteFileType` is blank.
 */
fun LibraryMemberBadgeProjection.toDomainOrNull(): ReadableItem? {
    val source = sourceType.toSourceTypeOrNull() ?: return null
    val status = remoteFileType.storedStatus(source)
    val series = remoteFileType.storedSeries(source)
    return ReadableItem(
        id = id,
        sourceType = source,
        libraryId = libraryId,
        remoteId = remoteId,
        // Part of the downloaded-file name ({id}-{remoteFileId}.{ext}); required so the window's download
        // scan finds members' downloaded files (else container download status lags to the full-catalog scan).
        remoteFileId = remoteFileId,
        remoteFileType = remoteFileType.withoutStatus(status).fileType(series),
        setAside = status,
        remoteSeries = series,
        title = title,
        format = format.toFormatType(),
        kind = kind.toReadableItemKind(),
        pageCount = pageCount,
        comicMetadata = comicSeries?.let { series -> ComicMetadata(series = series) },
    )
}

private fun String.toSourceTypeOrNull(): SourceType? =
    SourceType.entries.firstOrNull { it.name == this }

private fun String.toFormatType(): FormatType =
    enumValueOfOrDefault(defaultValue = FormatType.EPUB)

private fun String.toReadableItemKind(): ReadableItemKind =
    enumValueOfOrDefault(defaultValue = ReadableItemKind.BOOK)

private fun String.toLibraryContentType(): LibraryContentType =
    enumValueOfOrDefault(defaultValue = LibraryContentType.UNKNOWN)

private inline fun <reified T : Enum<T>> String.enumValueOfOrDefault(
    defaultValue: T,
): T = runCatching {
    enumValueOf<T>(this)
}.getOrDefault(defaultValue)

private fun encodeMetadataValues(
    values: List<String>?,
): String? = values
    ?.map(String::trim)
    ?.filter(String::isNotBlank)
    ?.distinctBy(String::lowercase)
    ?.takeIf(List<String>::isNotEmpty)
    ?.joinToString(METADATA_VALUES_DELIMITER)

internal const val METADATA_VALUES_DELIMITER = "\u001F"
