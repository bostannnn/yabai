package com.example.unifiedreader

import android.content.ComponentCallbacks2
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import kotlin.math.abs

fun readerMemoryTrimRequestForAndroid(
    level: Int,
    retention: ReaderPageCacheRetention?,
): ReaderMemoryTrimRequest? = when {
    level >= ComponentCallbacks2.TRIM_MEMORY_BACKGROUND -> ReaderMemoryTrimRequest.ClearAll
    level == ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN ->
        ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(retention)
    level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL -> ReaderMemoryTrimRequest.ClearAll
    level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_MODERATE ->
        ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(retention)
    else -> null
}

fun readerPageCacheRetentionFor(
    item: ReadableItem,
    pages: List<ComicPageSpec>,
    currentPageIndex: Int?,
    radius: Int = ReaderMemoryRetainedPageRadius,
): ReaderPageCacheRetention? {
    if (pages.isEmpty()) return null
    val safeCurrentPage = (currentPageIndex ?: 0).coerceIn(0, pages.lastIndex)
    val retainedPageIds = pages
        .filter { page -> abs(page.pageIndex - safeCurrentPage) <= radius }
        .mapTo(linkedSetOf(), ComicPageSpec::id)
    if (retainedPageIds.isEmpty()) return null
    return ReaderPageCacheRetention(
        item = item,
        pageIds = retainedPageIds,
    )
}

private const val ReaderMemoryRetainedPageRadius = 1
