package com.example.unifiedreader

import com.example.unifiedreader.core.model.requiresUsername
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState

// withStoredSession leaves the message and whether it is an error as they were: the session is
// saved again on its own (a token renewal, a new network), and an error that turned plain on that hid a
// failed first sync behind a bar that never filled.
fun RemoteSourceConnectionUiState.withStoredSession(
    session: StoredSourceSession?,
): RemoteSourceConnectionUiState = if (session == null) {
    copy(
        availableLibraries = emptyList(),
        hasStoredSession = false,
        librarySync = null,
        lastFullSyncAt = null,
        libraryPicker = null,
        newerThanTested = false,
        uploadWarning = null,
        downloadWarning = null,
        isSessionKnown = true,
        activeAction = null,
        syncProgressFraction = null,
        syncProgressLabel = null,
    )
} else {
    copy(
        displayName = session.displayName,
        baseUrl = session.baseUrl,
        backupBaseUrl = session.backupBaseUrl.orEmpty(),
        username = session.username,
        password = "",
        availableLibraries = emptyList(),
        hasStoredSession = true,
        librarySync = (session as? LibrarySyncSession)?.librarySync,
        lastFullSyncAt = (session as? LibrarySyncSession)?.lastFullSyncAt,
        newerThanTested = (session as? VersionedSourceSession)?.newerThanTested == true,
        uploadWarning = (session as? VersionedSourceSession)?.uploadWarning,
        downloadWarning = (session as? VersionedSourceSession)?.downloadWarning,
        isSessionKnown = true,
        activeAction = null,
        syncProgressFraction = null,
        syncProgressLabel = null,
    )
}

/** Check the normalized sign-in at publication, since library caching can suspend after the save. */
fun RemoteSourceConnectionUiState.withCurrentStoredFlag(stored: StoredSourceSession?): RemoteSourceConnectionUiState {
    val matches = stored != null && stored.sourceType == source &&
        (!source.requiresUsername || stored.username == username.trim()) &&
        stored.baseUrl == baseUrl && stored.backupBaseUrl.orEmpty() == backupBaseUrl
    val current = stored?.takeIf { matches } as? VersionedSourceSession
    return copy(
        hasStoredSession = matches,
        librarySync = (stored as? LibrarySyncSession)?.librarySync,
        lastFullSyncAt = (stored as? LibrarySyncSession)?.lastFullSyncAt,
        newerThanTested = current?.newerThanTested == true,
        uploadWarning = current?.uploadWarning,
        downloadWarning = current?.downloadWarning,
    )
}
