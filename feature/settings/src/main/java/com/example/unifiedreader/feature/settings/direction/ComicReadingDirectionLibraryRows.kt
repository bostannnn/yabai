package com.example.unifiedreader.feature.settings.direction

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirectionPreferences

internal fun Library.hasComicDefaults(source: SourceType): Boolean =
    sourceType == source && (!source.profile.comicDefaultsRequireComics || contentType == LibraryContentType.COMICS)

fun buildComicReadingDirectionLibraryRows(
    availableLibraries: List<Library>,
    preferences: ComicReadingDirectionPreferences,
    sourceType: SourceType,
): List<ReadingDirectionLibraryUiState> {
    return availableLibraries
        .filter { library -> library.hasComicDefaults(sourceType) }
        .asSequence()
        .sortedBy { library -> library.title.lowercase() }
        .map { library ->
            ReadingDirectionLibraryUiState(
                libraryId = library.id,
                title = library.title,
                direction = preferences.libraryDirectionsById[library.id] ?: ComicReadingDirection.LTR,
            )
        }
        .toList()
}
