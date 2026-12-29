package com.example.unifiedreader.data.bookorbit

import kotlinx.serialization.Serializable

data class BookOrbitSeries(
    val id: Long? = null,
    val name: String? = null,
    val kind: String? = null,
    val authors: List<String> = emptyList(),
    val bookCount: Int? = null,
    val workCount: Int? = null,
    val readCount: Int? = null,
    val readingCount: Int? = null,
    val ownedVolumeCount: Int? = null,
    val readVolumeCount: Int? = null,
    val expectedBookCount: Int? = null,
    val unitCounts: Map<String, Int>? = null,
    val coverBookIds: List<Long> = emptyList(),
    val nextBookId: Long? = null,
    val nextIndex: String? = null,
    val nextTitle: String? = null,
    val nextUnit: String? = null,
    val gapCount: Int? = null,
)

data class BookOrbitNextBook(
    val bookId: Long? = null,
    val fileId: Long? = null,
    val format: String? = null,
    val title: String? = null,
    val seriesIndex: String? = null,
    val seriesUnit: String? = null,
    val seriesVolumeIndex: String? = null,
)

data class BookOrbitPage<T>(
    val items: List<T>,
    val total: Int,
    val page: Int,
    val size: Int,
    val seriesInfo: BookOrbitSeries? = null,
)

@Serializable
internal data class SeriesDto(
    val id: Long? = null,
    val name: String? = null,
    val kind: String? = null,
    val authors: List<String>? = null,
    val bookCount: Int? = null,
    val workCount: Int? = null,
    val readCount: Int? = null,
    val readingCount: Int? = null,
    val ownedVolumeCount: Int? = null,
    val readVolumeCount: Int? = null,
    val expectedBookCount: Int? = null,
    val unitCounts: Map<String, Int>? = null,
    val coverBookIds: List<Long>? = null,
    val nextBookId: Long? = null,
    val nextIndex: String? = null,
    val nextTitle: String? = null,
    val nextUnit: String? = null,
    val gapCount: Int? = null,
)

internal fun SeriesDto.toDomain() = BookOrbitSeries(
    id = id,
    name = name,
    kind = kind,
    authors = authors.orEmpty(),
    bookCount = bookCount,
    workCount = workCount,
    readCount = readCount,
    readingCount = readingCount,
    ownedVolumeCount = ownedVolumeCount,
    readVolumeCount = readVolumeCount,
    expectedBookCount = expectedBookCount,
    unitCounts = unitCounts,
    coverBookIds = coverBookIds.orEmpty(),
    nextBookId = nextBookId,
    nextIndex = nextIndex,
    nextTitle = nextTitle,
    nextUnit = nextUnit,
    gapCount = gapCount,
)

@Serializable
internal data class NextBookDto(
    val bookId: Long? = null,
    val fileId: Long? = null,
    val format: String? = null,
    val title: String? = null,
    val seriesIndex: String? = null,
    val seriesUnit: String? = null,
    val seriesVolumeIndex: String? = null,
)

internal fun NextBookDto.toDomain() = BookOrbitNextBook(
    bookId = bookId,
    fileId = fileId,
    format = format,
    title = title,
    seriesIndex = seriesIndex,
    seriesUnit = seriesUnit,
    seriesVolumeIndex = seriesVolumeIndex,
)

@Serializable
internal data class NextDto(val next: NextBookDto? = null)

@Serializable
internal data class PageDto<T>(
    val items: List<T>,
    val total: Int,
    val page: Int? = null,
    val size: Int? = null,
    val seriesInfo: SeriesDto? = null,
)

internal fun <T, R> PageDto<T>.toDomain(requestedPage: Int, requestedSize: Int, mapper: (T) -> R) =
    BookOrbitPage(items.map(mapper), total, page ?: requestedPage, size ?: requestedSize, seriesInfo?.toDomain())

@Serializable
internal data class PageCountDto(val pageCount: Int)
