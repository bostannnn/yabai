package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType

// remoteFileType is the source-specific descriptor shared by all four Room projections,
// including the narrow badge query. Keep legacy plain types and expose the raw type to readers.
private const val SERIES_TAG = "|series1|"

internal fun ReadableItem.storedFileType(): String? {
    val series = remoteSeries?.takeIf { sourceType == SourceType.BOOKORBIT } ?: return remoteFileType
    return remoteFileType.orEmpty() + SERIES_TAG + listOf(
        series.id, series.number ?: "", series.serverOrder, series.grouped,
    ).joinToString("|")
}

private val orbitTypes = setOf("EPUB", "PDF", "CBZ", "CBR", "CB7")

internal fun String?.fileType(series: RemoteSeries?): String? =
    if (series == null) this else this?.substringBefore(SERIES_TAG)

internal fun String?.storedSeries(source: SourceType): RemoteSeries? {
    if (source != SourceType.BOOKORBIT || this == null || SERIES_TAG !in this) return null
    if (substringBefore(SERIES_TAG) !in orbitTypes) return null
    val fields = substringAfter(SERIES_TAG).split('|')
    if (fields.size != 4) return null
    val number = fields[1]
    return RemoteSeries(
        id = fields[0].toLongOrNull()?.takeIf { it > 0 } ?: return null,
        number = if (number.isEmpty()) null else number.toDoubleOrNull()?.takeIf(Double::isFinite) ?: return null,
        serverOrder = fields[2].toIntOrNull()?.takeIf { it >= 0 } ?: return null,
        grouped = fields[3].toBooleanStrictOrNull() ?: return null,
    )
}

fun ReadableItemEntity.withSeriesGrouping(grouped: Boolean): ReadableItemEntity? {
    if (sourceType != SourceType.BOOKORBIT.name) return null
    val series = remoteFileType.storedSeries(SourceType.BOOKORBIT) ?: return null
    if (series.grouped == grouped) return null
    return copy(remoteFileType = checkNotNull(remoteFileType).substringBeforeLast('|') + "|" + grouped)
}
