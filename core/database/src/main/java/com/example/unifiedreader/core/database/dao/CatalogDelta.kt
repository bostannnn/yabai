package com.example.unifiedreader.core.database.dao

import com.example.unifiedreader.core.database.entity.LibraryEntity
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.RemoteCatalogSyncGroupEntity
import com.example.unifiedreader.core.model.SourceType

data class CatalogDelta(
    val sourceType: SourceType,
    val libraries: List<LibraryEntity>,
    val upsertItems: List<ReadableItemEntity>,
    val removeItemIds: Set<String> = emptySet(),
    val syncGroups: List<RemoteCatalogSyncGroupEntity> = emptyList(),
    val removeSyncGroupIds: Set<String> = emptySet(),
    val statuses: CatalogStatuses = CatalogStatuses(),
    val librariesChanged: Boolean = true,
)
