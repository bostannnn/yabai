package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.core.database.dao.catalogStatus
import com.example.unifiedreader.core.database.dao.structuralRow
import com.example.unifiedreader.core.database.entity.LibraryEntity
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

fun ReadableItem.toCatalogRow(now: Long): ReadableItemEntity =
    (if (setAside == null) this else copy(setAside = null)).toEntity(now)

/**
 * A null library list means a partial answer: retain all unmentioned books and libraries.
 * Compare structural rows independently of the server's status evidence and the local write time.
 */
fun planRemoteCatalogRefresh(
    sourceType: SourceType,
    libraries: List<LibraryEntity>?,
    items: List<ReadableItemEntity>,
    stored: StoredRemoteCatalog,
    statuses: CatalogStatuses = CatalogStatuses(),
): RemoteCatalogDelta? {
    val storedById = stored.byId
    val upsertItems = items.filterNot { item -> storedById[item.id]?.structuralRow(sourceType)?.isSameRowAs(item) == true }
    // A rewritten book takes its reported status even if that value matched the planning snapshot.
    val upsertIds = upsertItems.mapTo(hashSetOf()) { it.id }
    val updates = statuses.updates.filter { (id, status) ->
        id in upsertIds || storedById[id]?.catalogStatus(sourceType) != status
    }
    val removeItemIds = if (libraries == null) emptySet() else storedById.keys - items.mapTo(HashSet(items.size)) { it.id }
    val librariesChanged = libraries != null && libraries.sortedBy(LibraryEntity::id) != stored.libraries.sortedBy(LibraryEntity::id)
    val booksChanged = upsertItems.isNotEmpty() || removeItemIds.isNotEmpty()
    if (!booksChanged && !librariesChanged && updates.isEmpty()) return null
    return RemoteCatalogDelta(
        sourceType = sourceType,
        libraries = libraries ?: stored.libraries,
        upsertItems = upsertItems,
        removeItemIds = removeItemIds,
        statuses = CatalogStatuses(updates),
        librariesChanged = librariesChanged,
    )
}

private fun ReadableItemEntity.isSameRowAs(other: ReadableItemEntity): Boolean =
    this == other.copy(updatedAtEpochMillis = updatedAtEpochMillis)
