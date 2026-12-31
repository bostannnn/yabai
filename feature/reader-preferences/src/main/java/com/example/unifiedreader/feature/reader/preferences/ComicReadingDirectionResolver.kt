package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItem

data class ComicReadingDirectionPreferences(
    val libraryDirectionsById: Map<String, ComicReadingDirection> = emptyMap(),
    val seriesDirectionsByKey: Map<String, ComicReadingDirection> = emptyMap(),
)

internal fun ComicReadingDirectionPreferences.inheritance() =
    InheritedComicPreference(ComicReadingDirection.LTR, libraryDirectionsById, seriesDirectionsByKey)

fun resolveInheritedComicReadingDirection(
    item: ReadableItem,
    preferences: ComicReadingDirectionPreferences,
): ComicReadingDirection = preferences.inheritance().resolve(item)

fun resolveComicReadingDirection(
    item: ReadableItem,
    itemOverride: ComicReadingDirection?,
    preferences: ComicReadingDirectionPreferences,
): ComicReadingDirection = preferences.inheritance().resolve(item, itemOverride)

fun normalizeComicSeriesDirectionOverride(
    item: ReadableItem,
    selectedDirection: ComicReadingDirection,
    preferences: ComicReadingDirectionPreferences,
): ComicReadingDirection? = preferences.inheritance().normalizeSeries(item.libraryId, selectedDirection)

fun normalizeComicItemDirectionOverride(
    item: ReadableItem,
    selectedDirection: ComicReadingDirection,
    preferences: ComicReadingDirectionPreferences,
): ComicReadingDirection? = preferences.inheritance().normalizeItem(item, selectedDirection)
