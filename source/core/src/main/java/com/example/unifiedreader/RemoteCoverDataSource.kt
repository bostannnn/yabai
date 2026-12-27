package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant

data class CachedRemoteCover(
    val uri: Uri,
    val isPersistent: Boolean,
    val matchesRequestedVariant: Boolean = true,
)

interface RemoteCoverDataSource {
    val sourceType: SourceType

    val usesRemoteDisplayFallback: Boolean
        get() = true

    /** Synchronous display lookup. Only in-memory sources can use the default. */
    fun indexedCover(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): CachedRemoteCover? = cachedCover(item, variant)

    fun cachedCover(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): CachedRemoteCover?

    suspend fun getCoverUri(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): Uri?

    suspend fun warmCacheIndexes() = Unit

    /** Release the first grid as soon as the index is usable, before any cache housekeeping. */
    suspend fun warmCacheIndexes(onIndexed: () -> Unit) {
        warmCacheIndexes()
        onIndexed()
    }

    suspend fun clearCachedCovers()
}
