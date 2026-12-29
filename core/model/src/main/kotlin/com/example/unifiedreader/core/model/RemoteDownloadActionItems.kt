package com.example.unifiedreader.core.model

fun ReadableItem.isStreamOnly(): Boolean = remoteFileType in sourceType.profile.streamOnlyFileTypes

fun resolveRemoteDownloadActionItems(
    selectedItem: ReadableItem,
    items: List<ReadableItem>,
): List<ReadableItem> = when {
    selectedItem.isSeriesContainer() -> selectedItem.remoteId?.let { seriesKey ->
        items.filter { item ->
            item.sourceType == selectedItem.sourceType && item.belongsToSeries(seriesKey) && !item.isStreamOnly()
        }
    }.orEmpty()

    selectedItem.isStreamOnly() -> emptyList()
    else -> listOf(selectedItem)
}
