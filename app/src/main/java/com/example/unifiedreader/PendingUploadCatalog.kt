package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.data.repository.ReadableItemRepository
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlinx.coroutines.flow.combine

internal fun RemoteCatalogReadiness.uploadCatalog(repository: ReadableItemRepository) =
    combine(repository.observeItems(), isHydratedFlow, catalogSources) { items, hydrated, sources ->
        PendingUploadCatalog(items, hydrated, sources)
    }

internal class PendingUploadCatalog(
    val catalogItems: List<ReadableItem>,
    val isCatalogComplete: Boolean,
    sources: Set<SourceType> = emptySet(),
) {
    val loadedSources: Set<SourceType> = if (isCatalogComplete) {
        catalogItems.mapTo(sources.toMutableSet(), ReadableItem::sourceType)
    } else {
        emptySet()
    }

    // Local-only and in-flight positions can enter or leave the choice list without becoming upload keys.
    fun resolvableIds(keys: List<PendingRemoteSyncKey>, progress: Map<String, ReaderProgressSnapshot>): Set<String> {
        val ids = keys.mapTo(mutableSetOf(), PendingRemoteSyncKey::itemId)
        progress.values.forEach {
            if (it.syncState == SyncState.LOCAL_ONLY || it.syncState == SyncState.SYNCING) ids.add(it.itemId)
        }
        return if (ids.isEmpty()) emptySet() else catalogItems.mapNotNullTo(mutableSetOf()) { it.id.takeIf(ids::contains) }
    }

    // A selected or recently closed book can outlive its catalog row. Only sources that explicitly
    // support uploading hidden books can use that fallback after catalog hydration.
    fun itemsForFlush(selected: ReadableItem?, retained: Collection<ReadableItem>): List<ReadableItem> {
        val extras = (listOfNotNull(selected) + retained).filter { !isCatalogComplete || it.sourceType.profile.uploadsHiddenItems }
        return if (extras.isEmpty()) catalogItems else (catalogItems + extras).distinctBy(ReadableItem::id)
    }
}
