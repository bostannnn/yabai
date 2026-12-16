package com.example.unifiedreader.feature.navigation

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

class SourceBookPreview(source: SourceType, items: List<ReadableItem>) {
    val count = items.count { it.sourceType == source }
    val sample = items.asSequence().filter { it.sourceType == source }.take(5).toList()
    val label = if (count == 1) "1 book" else "$count books"
}
