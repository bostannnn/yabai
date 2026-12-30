package com.example.unifiedreader.feature.library

import androidx.compose.runtime.compositionLocalOf
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow

/** One per app host. Lookup observes the visible registry and consults memory indexes only. */
class BookCoverPolicy(
    private val lookup: (ReadableItem, LibraryCoverImageVariant) -> String?,
    private val request: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    internal val prefetchKey: (ReadableItem, LibraryCoverImageVariant) -> String? = { item, _ -> item.id },
    internal val scrolling: (Boolean) -> Unit = {},
    val cachedFileCount: (SourceType) -> Flow<Int> = { emptyFlow() },
) {
    /** Server addresses must go through the authenticated repository, never a Coil network request. */
    internal fun cachedUrl(item: ReadableItem, variant: LibraryCoverImageVariant): String? =
        lookup(item, variant)?.takeUnless { url ->
            url.startsWith("http:", ignoreCase = true) || url.startsWith("https:", ignoreCase = true)
        }

    /** A saved original can be shown at once while the resolver prepares the requested size locally. */
    internal fun requestMissing(item: ReadableItem, variant: LibraryCoverImageVariant) {
        if (item.sourceType == SourceType.LOCAL) return
        val url = cachedUrl(item, variant)
        if (url.isNullOrBlank() || url.endsWith(".cover")) request(item, variant)
    }

    /** The Cached covers preview must keep observing files without repopulating a cleared cache. */
    fun cacheOnly(): BookCoverPolicy = BookCoverPolicy(lookup = lookup, request = { _, _ -> }, cachedFileCount = cachedFileCount)

    /** Colour sampling observes the same files without scheduling another size. */
    fun paletteSource(item: ReadableItem): String? = cachedUrl(item, LibraryCoverImageVariant.Grid)
}

// Standalone previews can display imported files. Never hand a server URL to Coil outside the app host.
val LocalBookCoverPolicy = compositionLocalOf {
    BookCoverPolicy(
        lookup = { item, _ -> item.coverUrl.takeIf { item.sourceType == SourceType.LOCAL } },
        request = { _, _ -> },
    )
}

/** A reference from history may know the book ID but lack the edition used by the cache. */
fun ReadableItem.hasCoverFileIdentity(): Boolean {
    // Kavita builds these roots from issues. There is no corresponding file row to look up.
    if (remoteId == null) return false
    val hasFile = remoteFileId != null || remoteFileType != null
    return hasFile || (sourceType == SourceType.KAVITA && isSeriesContainer())
}
