package com.example.unifiedreader.feature.reader.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.retryWhen
import kotlinx.coroutines.launch

internal class ComicPreferenceStoreSupport<T : Enum<T>, P>(
    private val dataStore: DataStore<Preferences>,
    private val libraryPrefix: String,
    private val seriesPrefix: String,
    entries: List<T>,
    private val createPreferences: (Map<String, T>, Map<String, T>) -> P,
) {
    private val valuesByName = entries.associateBy { it.name }
    private val preferencesState = MutableStateFlow(createPreferences(emptyMap(), emptyMap()))
    private val hydrationState = MutableStateFlow(false)
    private val readerReady = MutableStateFlow(false)

    val preferencesFlow: StateFlow<P> = preferencesState
    val isHydratedFlow: StateFlow<Boolean> = hydrationState
    val isReadyForReaderFlow: StateFlow<Boolean> = readerReady

    fun observe(scope: CoroutineScope, ioRetryDelayMillis: Long) {
        scope.launch {
            dataStore.data
                .retryWhen { error, _ ->
                    if (error !is IOException) return@retryWhen false
                    // The reader can save progress, but reconciliation still needs a successful read.
                    readerReady.value = true
                    delay(ioRetryDelayMillis)
                    true
                }
                .collect { preferences ->
                    preferencesState.value = decode(preferences)
                    hydrationState.value = true
                    readerReady.value = true
                }
        }
    }

    suspend fun setLibrary(libraryId: String, value: T) = write(libraryPrefix, libraryId, value)

    suspend fun setSeriesOverride(seriesKey: String, value: T?) = write(seriesPrefix, seriesKey, value)

    private suspend fun write(prefix: String, id: String, value: T?) {
        dataStore.edit { preferences ->
            val key = stringPreferencesKey(prefix + encodeComicPreferenceId(id))
            if (value == null) {
                preferences.remove(key)
            } else {
                preferences[key] = value.name
            }
        }
    }

    private fun decode(preferences: Preferences): P {
        val libraries = mutableMapOf<String, T>()
        val series = mutableMapOf<String, T>()
        preferences.asMap().forEach { (key, rawValue) ->
            val name = rawValue as? String ?: return@forEach
            val value = valuesByName[name] ?: return@forEach
            when {
                key.name.startsWith(libraryPrefix) ->
                    decodeComicPreferenceId(key.name.removePrefix(libraryPrefix))?.let { libraries[it] = value }
                key.name.startsWith(seriesPrefix) ->
                    decodeComicPreferenceId(key.name.removePrefix(seriesPrefix))?.let { series[it] = value }
            }
        }
        return createPreferences(libraries, series)
    }
}
