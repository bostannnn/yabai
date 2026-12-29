package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries

// remoteFileType is the source-specific descriptor shared by all four Room projections,
// including the narrow badge query. Keep legacy plain types and expose the raw type to readers.
private const val SERIES_TAG = "|series1|"

internal fun ReadableItem.storedFileType(): String? {
    val series = remoteSeries ?: return remoteFileType
    return remoteFileType.orEmpty() + SERIES_TAG + listOf(
        series.id, series.number ?: "", series.serverOrder, series.grouped,
    ).joinToString("|")
}

internal fun String?.fileType(): String? = this?.substringBefore(SERIES_TAG)

internal fun String?.storedSeries(): RemoteSeries? {
    if (this == null || SERIES_TAG !in this) return null
    val fields = substringAfter(SERIES_TAG).split('|')
    if (fields.size != 4) return null
    return RemoteSeries(
        id = fields[0].toLongOrNull() ?: return null,
        number = fields[1].toDoubleOrNull(),
        serverOrder = fields[2].toIntOrNull() ?: return null,
        grouped = fields[3].toBooleanStrictOrNull() ?: return null,
    )
}

internal fun String?.changedSeriesGrouping(grouped: Boolean): String? {
    if (this == null) return null
    val current = storedSeries() ?: return null
    if (current.grouped == grouped) return null
    return substringBeforeLast('|') + "|" + grouped
}

fun ReadableItemEntity.withSeriesGrouping(grouped: Boolean): ReadableItemEntity? =
    remoteFileType.changedSeriesGrouping(grouped)?.let { copy(remoteFileType = it) }
