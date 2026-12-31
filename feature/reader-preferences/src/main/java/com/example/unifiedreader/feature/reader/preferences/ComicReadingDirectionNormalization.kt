package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItem

data class LibraryDirectionNormalizationPlan(
    val seriesOverrideUpdatesByKey: Map<String, ComicReadingDirection?> = emptyMap(),
    val itemOverrideUpdatesByItemId: Map<String, ComicReadingDirection?> = emptyMap(),
)

val LibraryDirectionNormalizationPlan.isEmpty: Boolean
    get() = seriesOverrideUpdatesByKey.isEmpty() && itemOverrideUpdatesByItemId.isEmpty()

fun buildComicReadingDirectionReconciliationPlan(
    preferences: ComicReadingDirectionPreferences,
    items: List<ReadableItem>,
    itemOverridesByItemId: Map<String, ComicReadingDirection>,
): LibraryDirectionNormalizationPlan = preferences.inheritance().reconcile(
    items = items,
    itemOverridesByItemId = itemOverridesByItemId,
    plan = ::LibraryDirectionNormalizationPlan,
)
