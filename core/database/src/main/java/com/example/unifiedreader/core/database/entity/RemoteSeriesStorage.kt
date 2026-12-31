package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType

// remoteFileType is the source-specific descriptor shared by all four Room projections,
// including the narrow badge query. Keep legacy plain types and expose the raw type to readers.
private const val SERIES_TAG = "|series1|"

private const val HOLD = "|hold|"
private const val DROP = "|drop|"

internal fun String?.storedStatus(source: SourceType): LibraryReadingStatus? {
    if (source != SourceType.BOOKORBIT && source != SourceType.GRIMMORY) return null
    return storedStatus()
}

internal fun String?.storedStatus(): LibraryReadingStatus? = when {
    this == null -> null
    startsWith(HOLD) -> LibraryReadingStatus.ON_HOLD
    startsWith(DROP) -> LibraryReadingStatus.DROPPED
    else -> null
}

// Prefix the descriptor so regrouping can still change its last field independently.
internal fun String?.withoutStatus(status: LibraryReadingStatus?): String? = when (status) {
    LibraryReadingStatus.ON_HOLD -> this?.removePrefix(HOLD)?.ifEmpty { null }
    LibraryReadingStatus.DROPPED -> this?.removePrefix(DROP)?.ifEmpty { null }
    else -> this
}

internal fun String?.withStatus(status: LibraryReadingStatus?): String? = when (status) {
    LibraryReadingStatus.ON_HOLD -> HOLD + orEmpty()
    LibraryReadingStatus.DROPPED -> DROP + orEmpty()
    null -> this
    else -> error("Only a set-aside status belongs in the catalog")
}

internal fun ReadableItem.storedFileType(): String? {
    val raw = remoteFileType.withStatus(setAside)
    val series = remoteSeries?.takeIf { sourceType == SourceType.BOOKORBIT } ?: return raw
    return raw.orEmpty() + SERIES_TAG + listOf(
        series.id, series.number ?: "", series.serverOrder, series.grouped,
    ).joinToString("|")
}

private val orbitTypes = setOf("EPUB", "PDF", "CBZ", "CBR", "CB7")

internal fun String?.fileType(series: RemoteSeries?): String? =
    if (series == null) this else this?.substringBefore(SERIES_TAG)

private const val SERIES_FIELD_COUNT = 4

internal fun String?.storedSeries(source: SourceType): RemoteSeries? {
    if (source != SourceType.BOOKORBIT || this == null || SERIES_TAG !in this) return null
    val type = withoutStatus(storedStatus(source))?.substringBefore(SERIES_TAG)
    return if (type in orbitTypes) parseSeries(substringAfter(SERIES_TAG).split('|')) else null
}

private fun parseSeries(fields: List<String>): RemoteSeries? {
    return if (fields.size == SERIES_FIELD_COUNT) decodeSeries(fields) else null
}

private fun decodeSeries(fields: List<String>): RemoteSeries? {
    val id = fields[0].toLongOrNull()?.takeIf { it > 0 }
    val number = fields[1].toDoubleOrNull()?.takeIf(Double::isFinite)
    val order = fields[2].toIntOrNull()?.takeIf { it >= 0 }
    val grouped = fields.last().toBooleanStrictOrNull()
    if (fields[1].isNotEmpty() && number == null) return null
    return if (id != null && order != null && grouped != null) {
        RemoteSeries(id, number, order, grouped)
    } else null
}

fun ReadableItemEntity.withSeriesGrouping(grouped: Boolean): ReadableItemEntity? {
    if (sourceType != SourceType.BOOKORBIT.name) return null
    val series = remoteFileType.storedSeries(SourceType.BOOKORBIT)
    return if (series == null || series.grouped == grouped) null
    else copy(remoteFileType = checkNotNull(remoteFileType).substringBeforeLast('|') + "|" + grouped)
}
