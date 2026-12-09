package com.example.unifiedreader

import com.example.unifiedreader.data.kavita.KavitaSession

internal fun KavitaSession.toStoredSession(
    displayName: String,
    baseUrl: String,
    backupBaseUrl: String?,
    activeBaseUrl: String?,
    username: String,
): KavitaStoredSession = KavitaStoredSession(
    displayName = displayName,
    baseUrl = baseUrl,
    backupBaseUrl = backupBaseUrl,
    activeBaseUrl = activeBaseUrl,
    username = username,
    accessToken = accessToken,
    refreshToken = refreshToken,
    apiKey = apiKey,
)
