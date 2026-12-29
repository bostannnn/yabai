package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import org.json.JSONObject

// Comic locators carry only a page; Grimmory's web reader reports (page + 1) / pageCount.
fun ReaderProgressSnapshot.pagePercent(
    pageCount: Int?,
): Double? {
    val pageIndex = page?.takeIf { locatorType == LocatorType.PAGE }
    val count = pageCount?.takeIf { it > 0 } ?: return null
    return pageIndex?.let { ((it + 1).toDouble() / count).coerceIn(0.0, 1.0) }
}

/**
 * An EPUB position as Grimmory stores it. [cfi] is only ever a real EPUB CFI (one that came from
 * Grimmory's web reader): that reader takes any other position data for a file path, fails to
 * resolve it and loses the position. Without one, it opens [href] and scrolls to
 * [chapterProgressPercent] in it, as it does for Kobo positions.
 */
data class RemoteEpubPosition(
    val cfi: String? = null,
    val href: String? = null,
    val chapterProgressPercent: Double? = null,
)

fun ReaderProgressSnapshot.toRemoteEpubPosition(): RemoteEpubPosition? {
    val serialized = cfi?.trim()?.takeIf { locatorType == LocatorType.CFI && it.isNotEmpty() } ?: return null
    return if (!serialized.startsWith("{")) {
        RemoteEpubPosition(cfi = serialized.takeIf(String::isEpubCfi))
    } else runCatching {
        val locator = JSONObject(serialized)
        val locations = locator.optJSONObject("locations")
        val fragments = locations?.optJSONArray("fragments")
            ?.let { array -> (0 until array.length()).map(array::optString) }
            .orEmpty()
        RemoteEpubPosition(
            // The reader may put the chapter's anchor ahead of Grimmory's CFI (resolveEpubRestoredLocator).
            cfi = fragments.firstOrNull(String::isEpubCfi),
            // Decoded, like the paths Grimmory's web reader and Kobo save and compare.
            href = locator.optString("href").substringBefore('#').takeIf(String::isNotBlank)?.let(Uri::decode),
            chapterProgressPercent = locations
                ?.optDouble("progression", Double.NaN)
                ?.takeIf { it in 0.0..1.0 }
                ?.let { it * CHAPTER_PERCENT_SCALE },
        )
    }.getOrNull()
}

private const val CHAPTER_PERCENT_SCALE = 100.0

private fun String.isEpubCfi(): Boolean = startsWith("epubcfi(")
