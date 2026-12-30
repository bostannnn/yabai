package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem

internal fun ReadableItem.isDownloaded(
    downloadedItemIds: Set<String>,
): Boolean = id in downloadedItemIds
