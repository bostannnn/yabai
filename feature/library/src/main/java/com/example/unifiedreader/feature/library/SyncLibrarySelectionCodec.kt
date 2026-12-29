package com.example.unifiedreader.feature.library

import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.stringPreferencesKey
import com.example.unifiedreader.core.model.SourceType

private fun syncLibrariesKey(source: SourceType) = stringPreferencesKey("sync_" + librariesFilterStorageKey(source))

internal fun Preferences.readSyncLibraryIds(source: SourceType): Set<String> = decodeStringValues(this[syncLibrariesKey(source)])

internal fun MutablePreferences.writeSyncLibraryIds(source: SourceType, ids: Set<String>) =
    writeEncodedValues(syncLibrariesKey(source), ids)
