package com.example.unifiedreader

import com.example.unifiedreader.data.grimmory.GrimmorySession

internal fun GrimmorySession.toStoredSession(
    displayName: String,
    baseUrl: String,
    backupBaseUrl: String?,
    activeBaseUrl: String?,
    username: String,
): GrimmoryStoredSession = GrimmoryStoredSession(
    displayName = displayName,
    baseUrl = baseUrl,
    backupBaseUrl = backupBaseUrl,
    activeBaseUrl = activeBaseUrl,
    username = username,
    accessToken = accessToken,
    refreshToken = refreshToken,
)
