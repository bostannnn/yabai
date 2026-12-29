package com.example.unifiedreader.core.model

/** Stored with the server identity. Even an all-checked choice names only the libraries shown. */
data class LibrarySyncState(
    val ids: Set<String> = emptySet(),
    val confirmed: Boolean = false,
    val lastSyncedAt: Long? = null,
    val seriesDefaults: Map<String, Boolean> = emptyMap(),
    val seriesOverrides: Map<String, Boolean> = emptyMap(),
    val comicLibraries: Set<String> = emptySet(),
) {
    fun showsSeries(id: String): Boolean = seriesOverrides[id] ?: seriesDefaults[id] ?: false

    val needsChoice: Boolean get() = !confirmed || ids.isEmpty()
}
