package com.example.unifiedreader.core.model

/** Stored with the server identity. Even an all-checked choice names only the libraries shown. */
data class LibrarySyncState(
    val ids: Set<String> = emptySet(),
    val confirmed: Boolean = false,
    val lastSyncedAt: Long? = null,
) {
    val needsChoice: Boolean get() = !confirmed || ids.isEmpty()
}
