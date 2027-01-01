package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.core.database.entity.LibraryEntity
import com.example.unifiedreader.core.database.entity.withSeriesGrouping
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.RemoteCatalogSyncGroupEntity
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

data class RemoteCatalogSyncGroup(
    val groupId: String,
    val libraryId: String?,
    val fingerprint: String,
)

typealias RemoteCatalogDelta = com.example.unifiedreader.core.database.dao.CatalogDelta

/** A source's libraries and books as stored, each row in full (descriptions untrimmed). */
data class StoredRemoteCatalog(
    val libraries: List<LibraryEntity>,
    val items: List<ReadableItemEntity>,
    val statuses: Map<String, LibraryReadingStatus> = emptyMap(),
) {
    val byId by lazy { items.associateBy(ReadableItemEntity::id) }
}

interface RemoteCatalogWriter {
    suspend fun getItemsForSourceType(
        sourceType: SourceType,
    ): List<ReadableItem>

    /**
     * The rows a library refresh compares the server's catalog with. Null where a writer can't
     * give them; the refresh then replaces the catalog whole, as a sync does.
     */
    suspend fun getStoredSourceCatalog(
        sourceType: SourceType,
    ): StoredRemoteCatalog? = null

    /** A change of owner invalidates the source's overrides before the next confirmed sync. */
    suspend fun clearSourceStatuses(sourceType: SourceType) {
        error("Status removal is unavailable for $sourceType")
    }

    /** Room overrides this with a partial update in the same transaction as the grid roots. */
    suspend fun regroupLibrary(sourceType: SourceType, libraryId: String, grouped: Boolean) {
        val stored = checkNotNull(getStoredSourceCatalog(sourceType))
        val changed = stored.items.filter { it.libraryId == libraryId }.mapNotNull {
            it.withSeriesGrouping(grouped)
        }
        if (changed.isNotEmpty()) applySourceCatalogDelta(RemoteCatalogDelta(sourceType, stored.libraries, changed))
    }

    suspend fun getCatalogSyncGroups(
        sourceType: SourceType,
    ): List<RemoteCatalogSyncGroup> = emptyList()

    suspend fun replaceSourceCatalog(
        sourceType: SourceType,
        libraries: List<LibraryEntity>,
        items: List<ReadableItemEntity>,
        syncGroups: List<RemoteCatalogSyncGroupEntity> = emptyList(),
        statuses: CatalogStatuses = CatalogStatuses(),
    )

    suspend fun applySourceCatalogDelta(
        delta: RemoteCatalogDelta,
    )
}
