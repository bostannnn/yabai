package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItem

data class LibraryModeNormalizationPlan(
    val seriesOverrideUpdatesByKey: Map<String, ComicReaderMode?> = emptyMap(),
    val itemOverrideUpdatesByItemId: Map<String, ComicReaderMode?> = emptyMap(),
)

val LibraryModeNormalizationPlan.isEmpty: Boolean
    get() = seriesOverrideUpdatesByKey.isEmpty() && itemOverrideUpdatesByItemId.isEmpty()

fun buildComicReaderModeReconciliationPlan(
    preferences: ComicReaderModePreferences,
    items: List<ReadableItem>,
    itemOverridesByItemId: Map<String, ComicReaderMode>,
): LibraryModeNormalizationPlan = preferences.inheritance().reconcile(
    items = items,
    itemOverridesByItemId = itemOverridesByItemId,
    plan = ::LibraryModeNormalizationPlan,
)
