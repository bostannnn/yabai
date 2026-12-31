package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItem

internal fun ComicReaderModePreferences.inheritance() =
    InheritedComicPreference(ComicReaderMode.Paged, libraryModesById, seriesModesByKey)

fun resolveInheritedComicReaderMode(
    item: ReadableItem,
    preferences: ComicReaderModePreferences,
): ComicReaderMode = preferences.inheritance().resolve(item)

fun resolveComicReaderMode(
    item: ReadableItem,
    itemOverride: ComicReaderMode?,
    preferences: ComicReaderModePreferences,
): ComicReaderMode = preferences.inheritance().resolve(item, itemOverride)

fun normalizeComicSeriesModeOverride(
    item: ReadableItem,
    selectedMode: ComicReaderMode,
    preferences: ComicReaderModePreferences,
): ComicReaderMode? = preferences.inheritance().normalizeSeries(item.libraryId, selectedMode)

fun normalizeComicItemModeOverride(
    item: ReadableItem,
    selectedMode: ComicReaderMode,
    preferences: ComicReaderModePreferences,
): ComicReaderMode? = preferences.inheritance().normalizeItem(item, selectedMode)
