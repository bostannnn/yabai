package com.example.unifiedreader.core.model

fun resolveRemoteDownloadActionItems(
    selectedItem: ReadableItem,
    items: List<ReadableItem>,
): List<ReadableItem> = when {
    selectedItem.isSeriesContainer() -> selectedItem.remoteId?.let { seriesKey ->
        items.filter { item -> item.sourceType == selectedItem.sourceType && item.belongsToSeries(seriesKey) }
    }.orEmpty()

    else -> listOf(selectedItem)
}
