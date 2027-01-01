package com.example.unifiedreader.core.database.dao

import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.storedStatus
import com.example.unifiedreader.core.database.entity.withStatus
import com.example.unifiedreader.core.database.entity.withoutStatus
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.SourceType

/** Missing id keeps the current value. A present null explicitly clears it. */
data class CatalogStatuses(
    val updates: Map<String, LibraryReadingStatus?> = emptyMap(),
)

fun ReadableItemEntity.catalogStatus(source: SourceType) = remoteFileType.storedStatus(source)

fun ReadableItemEntity.structuralRow(source: SourceType): ReadableItemEntity {
    val status = catalogStatus(source) ?: return this
    return copy(remoteFileType = remoteFileType.withoutStatus(status))
}

/** Merge a structural upsert with the descriptor read inside the write transaction. */
fun ReadableItemEntity.withCatalogStatus(
    previous: String?,
    updates: Map<String, LibraryReadingStatus?>,
): ReadableItemEntity {
    val status = if (id in updates) updates[id] else previous.storedStatus()
    val descriptor = remoteFileType.replacingStatus(status)
    return if (descriptor == remoteFileType) this else copy(remoteFileType = descriptor)
}

internal fun String?.replacingStatus(status: LibraryReadingStatus?): String? =
    withoutStatus(storedStatus()).withStatus(status)
