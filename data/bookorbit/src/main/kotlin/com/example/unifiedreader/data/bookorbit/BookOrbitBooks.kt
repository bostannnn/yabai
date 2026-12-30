package com.example.unifiedreader.data.bookorbit

import java.time.LocalDate

data class BookOrbitLibrary(
    val id: Long? = null,
    val name: String? = null,
    val bookCount: Int? = null,
    val workCount: Int? = null,
    val coverAspectRatio: String? = null,
    val readOnly: Boolean? = null,
    val readingThreshold: Double? = null,
    val markAsFinishedPercentComplete: Double? = null,
    val formatPriority: List<String> = emptyList(),
    val accessLevel: String? = null,
)

data class BookOrbitBookFile(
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

data class BookOrbitSeriesMembership(
    val seriesId: Long? = null,
    val seriesName: String? = null,
    val seriesIndex: String? = null,
    val unit: String? = null,
    val volumeIndex: String? = null,
    val displayOrder: Int? = null,
    val expectedBookCount: Int? = null,
    val kind: String? = null,
)

data class BookOrbitReadStatus(
    val status: String? = null,
    val source: String? = null,
    val startedAt: LocalDate? = null,
    val finishedAt: LocalDate? = null,
    val updatedAt: String? = null,
)

data class BookOrbitBook(
    val id: Long? = null,
    val libraryId: Long? = null,
    val libraryName: String? = null,
    val libraryReadOnly: Boolean? = null,
    val status: String? = null,
    val title: String? = null,
    val sortTitle: String? = null,
    val subtitle: String? = null,
    val description: String? = null,
    val authors: List<String> = emptyList(),
    val publisher: String? = null,
    val publishedDate: String? = null,
    val publishedYear: Int? = null,
    val language: String? = null,
    val pageCount: Int? = null,
    val isbn10: String? = null,
    val isbn13: String? = null,
    val genres: List<String> = emptyList(),
    val tags: List<String> = emptyList(),
    val seriesId: Long? = null,
    val seriesName: String? = null,
    val seriesIndex: String? = null,
    val seriesUnit: String? = null,
    val seriesVolumeIndex: String? = null,
    val seriesMemberships: List<BookOrbitSeriesMembership> = emptyList(),
    val files: List<BookOrbitBookFile> = emptyList(),
    val readStatus: BookOrbitReadStatus? = null,
    val readingProgress: Double? = null,
    val rating: Double? = null,
    val ratingExact: Double? = null,
    val personalNote: String? = null,
    val personalNoteUpdatedAt: String? = null,
    val collections: List<BookOrbitCollection> = emptyList(),
    val coverAspectRatio: String? = null,
    val coverVersion: String? = null,
    val hasCover: Boolean? = null,
    val addedAt: String? = null,
    val updatedAt: String? = null,
    val lastReadAt: String? = null,
    val hasReadStatus: Boolean = readStatus != null,
    val hasRating: Boolean = ratingExact != null || rating != null,
) {
    val primaryFile: BookOrbitBookFile? get() = files.firstOrNull { it.role == "primary" }
    val personalRating: Double? get() = (ratingExact ?: rating)?.takeIf { it > 0 }
}
