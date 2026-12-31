package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.comicSeriesPreferenceKey

internal class InheritedComicPreference<T : Any>(
    private val defaultValue: T,
    private val libraries: Map<String, T>,
    private val series: Map<String, T>,
) {
    private fun libraryValue(libraryId: String): T = libraries[libraryId] ?: defaultValue

    fun resolve(item: ReadableItem, itemOverride: T? = null): T =
        itemOverride ?: item.comicSeriesPreferenceKey()?.let(series::get) ?: libraryValue(item.libraryId)

    fun normalizeSeries(libraryId: String, selected: T): T? =
        selected.takeUnless { it == libraryValue(libraryId) }

    fun normalizeItem(item: ReadableItem, selected: T): T? =
        selected.takeUnless { it == resolve(item) }

    fun <P> reconcile(
        items: List<ReadableItem>,
        itemOverridesByItemId: Map<String, T>,
        plan: (Map<String, T?>, Map<String, T?>) -> P,
    ): P {
        // Stored series can be reconciled even when none of their items are loaded.
        val seriesUpdates = buildMap<String, T?> {
            for ((key, value) in series) {
                val libraryId = key.substringBefore("::", missingDelimiterValue = "")
                if (libraryId.isNotBlank() && normalizeSeries(libraryId, value) == null) {
                    put(key, null)
                }
            }
        }
        val remaining = InheritedComicPreference(defaultValue, libraries, series - seriesUpdates.keys)
        val itemUpdates = items.asSequence()
            .filter { it.kind == ReadableItemKind.COMIC }
            .mapNotNull { item ->
                val value = itemOverridesByItemId[item.id] ?: return@mapNotNull null
                if (remaining.normalizeItem(item, value) == null) item.id to null else null
            }
            .toMap()
        return plan(seriesUpdates, itemUpdates)
    }
}
