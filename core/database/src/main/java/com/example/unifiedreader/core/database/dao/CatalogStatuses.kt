package com.example.unifiedreader.core.database.dao

import com.example.unifiedreader.core.model.LibraryReadingStatus

/** Missing id keeps the current value. A present null explicitly clears it. */
data class CatalogStatuses(
    val updates: Map<String, LibraryReadingStatus?> = emptyMap(),
)

/** Both counters are local to the same Room instance. They order reads, never server responses. */
data class CatalogStatusSnapshot(
    val revision: Long,
    val order: Long,
    val statuses: Map<String, LibraryReadingStatus>,
)
