package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow

data class CachedRemoteCover(
    val uri: Uri,
    val isPersistent: Boolean,
    val matchesRequestedVariant: Boolean = true,
)

interface RemoteCoverDataSource {
    val sourceType: SourceType

    val cachedCoverFileCount: Flow<Int> get() = emptyFlow()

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

/**
 * Prefer the catalogue file, including its original. Version 0.65.2 also stored Journal artwork without
 * the file key. Only reuse that file for the same server item and artwork revision. Keep its key on a
 * disk hit so the repository can resize a saved original instead of downloading it under a different name.
 */
fun RemoteCoverDataSource.cachedCoverForReference(
    catalog: ReadableItem,
    reference: ReadableItem,
    variant: LibraryCoverImageVariant,
): Pair<ReadableItem, CachedRemoteCover?> {
    val cached = cachedCover(catalog, variant)
    if (cached != null || catalog === reference) return catalog to cached
    val compatible = reference.remoteId != null && reference.remoteId == catalog.remoteId &&
        reference.coverIdentityFileSegment() == catalog.coverIdentityFileSegment()
    val legacy = if (compatible) cachedCover(reference, variant) else null
    return if (legacy != null) reference to legacy else catalog to null
}
