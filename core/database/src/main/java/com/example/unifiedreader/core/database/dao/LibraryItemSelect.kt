package com.example.unifiedreader.core.database.dao

internal const val READABLE_ITEM_LIBRARY_SELECT = """
    SELECT
        id,
        sourceType,
        libraryId,
        remoteId,
        isLocalImport,
        remoteFileId,
        remoteFileType,
        title,
        format,
        kind,
        pageCount,
        coverUrl,
        seriesCoverUrl,
        CASE
            WHEN description IS NULL THEN NULL
            ELSE substr(description, 1, 512)
        END AS description,
        addedAtEpochMillis,
        publishedYear,
        bookAuthor,
        bookAuthorsJson,
        bookSeriesName,
        bookPublishersJson,
        bookGenresJson,
        bookTagsJson,
        bookLanguagesJson,
        bookMoodsJson,
        comicSeries,
        comicIssueTitle,
        comicVolume,
        comicIssueNumber,
        comicWritersJson,
        comicPencillersJson,
        comicPublishersJson,
        comicGenresJson,
        comicTagsJson,
        comicLanguagesJson,
        comicLocationsJson
    FROM readable_items
"""
