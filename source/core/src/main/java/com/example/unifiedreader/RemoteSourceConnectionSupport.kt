package com.example.unifiedreader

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
        isSessionKnown = true,
        activeAction = null,
        syncProgressFraction = null,
        syncProgressLabel = null,
    )
}
