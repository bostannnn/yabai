package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata

internal object CatalogMetadataDecoder {
    // Test the stored columns before normalizing lists. Even a blank value means metadata was present.
    fun book(row: ReadableItemLibraryEntity): BookMetadata? = with(row) {
        val hasAuthors = bookAuthor != null || bookAuthorsJson != null
        val hasPublication = bookSeriesName != null || bookPublishersJson != null || bookLanguagesJson != null
        val hasCategories = bookGenresJson != null || bookTagsJson != null || bookMoodsJson != null
        if (!hasAuthors && !hasPublication && !hasCategories) return@with null

        BookMetadata(
            author = bookAuthor,
            authors = decodeMetadataValues(bookAuthorsJson),
            seriesName = bookSeriesName,
            publishers = decodeMetadataValues(bookPublishersJson),
            genres = decodeMetadataValues(bookGenresJson),
            tags = decodeMetadataValues(bookTagsJson),
            languages = decodeMetadataValues(bookLanguagesJson),
            moods = decodeMetadataValues(bookMoodsJson),
        )
    }

    fun comic(row: ReadableItemLibraryEntity): ComicMetadata? = with(row) {
        val hasIssue = comicSeries != null || comicIssueTitle != null || comicVolume != null || comicIssueNumber != null
        val hasCredits = comicWritersJson != null || comicPencillersJson != null || comicPublishersJson != null
        val hasCategories = comicGenresJson != null || comicTagsJson != null || comicLanguagesJson != null || comicLocationsJson != null
        if (!hasIssue && !hasCredits && !hasCategories) return@with null

        ComicMetadata(
            series = comicSeries,
            issueTitle = comicIssueTitle,
            volume = comicVolume,
            issueNumber = comicIssueNumber,
            writers = decodeMetadataValues(comicWritersJson),
            pencillers = decodeMetadataValues(comicPencillersJson),
            publishers = decodeMetadataValues(comicPublishersJson),
            genres = decodeMetadataValues(comicGenresJson),
            tags = decodeMetadataValues(comicTagsJson),
            languages = decodeMetadataValues(comicLanguagesJson),
            locations = decodeMetadataValues(comicLocationsJson),
        )
    }

    private fun decodeMetadataValues(values: String?): List<String> = values
        ?.split(METADATA_VALUES_DELIMITER)
        ?.map(String::trim)
        ?.filter(String::isNotBlank)
        ?.distinctBy(String::lowercase)
        .orEmpty()
}
