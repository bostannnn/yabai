package com.example.unifiedreader.feature.library

import androidx.compose.runtime.compositionLocalOf
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isSeriesContainer

val LocalLibraryReadAgain = compositionLocalOf<(ReadableItem) -> Unit> { {} }

// Only the primary "Read again" button has this meaning. Browsing a finished book does not.
internal fun openLibraryBook(
    item: ReadableItem, progress: ItemProgressSummary?, again: (ReadableItem) -> Unit, open: (ReadableItem) -> Unit,
) {
    if (!item.isSeriesContainer() && progress?.isComplete == true) again(item)
    open(item)
}
