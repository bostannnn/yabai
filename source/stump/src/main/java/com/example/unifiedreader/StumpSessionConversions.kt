package com.example.unifiedreader

import com.example.unifiedreader.data.stump.StumpSession

internal fun StumpSession.toStoredSession(
    displayName: String,
    baseUrl: String,
    backupBaseUrl: String?,
    activeBaseUrl: String?,
    username: String,
): StumpStoredSession = StumpStoredSession(
    displayName = displayName,
    baseUrl = baseUrl,
    backupBaseUrl = backupBaseUrl,
    activeBaseUrl = activeBaseUrl,
    username = username,
    accessToken = accessToken,
    refreshToken = refreshToken,
)
