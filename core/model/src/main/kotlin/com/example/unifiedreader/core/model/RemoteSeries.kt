package com.example.unifiedreader.core.model

/** The server's series id is global. Retain membership and order even in a flat library. */
data class RemoteSeries(
    val id: Long,
    val number: Double?,
    val serverOrder: Int = 0,
    val grouped: Boolean,
)

internal val BookOrbitSeriesGrouping = SeriesGrouping(
    containerIdPrefix = "bookorbit:series:",
    coverUrl = { it.seriesCoverUrl ?: it.coverUrl },
    fields = SeriesContainerFields(usesRemoteFileId = false, includesLocations = false, includesWriters = true),
    globalSeriesIds = true,
    keyOf = { it.remoteSeries?.takeIf(RemoteSeries::grouped)?.id?.toString() },
    issueOrder = compareBy<ReadableItem> { it.remoteSeries?.number ?: Double.POSITIVE_INFINITY }
        .thenBy { it.remoteSeries?.serverOrder },
)
