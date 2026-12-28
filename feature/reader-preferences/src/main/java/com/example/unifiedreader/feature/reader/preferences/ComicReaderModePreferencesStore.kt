package com.example.unifiedreader.feature.reader.preferences

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.retryWhen
import kotlinx.coroutines.launch

data class ComicReaderModePreferences(
    val libraryModesById: Map<String, ComicReaderMode> = emptyMap(),
    val seriesModesByKey: Map<String, ComicReaderMode> = emptyMap(),
)

interface ComicReaderModePreferencesStore {
    /** True once preferencesFlow holds a successful DataStore read, even if it was empty. */
    val isHydratedFlow: StateFlow<Boolean>

    /** The reader can restore and save progress with defaults after an I/O failure. */
    val isReadyForReaderFlow: StateFlow<Boolean> get() = isHydratedFlow

    val preferencesFlow: StateFlow<ComicReaderModePreferences>

    suspend fun setLibraryMode(
        libraryId: String,
        mode: ComicReaderMode,
    )

    suspend fun setSeriesModeOverride(
        seriesKey: String,
        mode: ComicReaderMode?,
    )
}

class DataStoreComicReaderModePreferencesStore(
    context: Context,
    private val dataStore: DataStore<Preferences> = context.applicationContext.comicReaderModePreferencesDataStore,
    /** The app scope; saves run on it so they outlive the reader. */
    private val scope: CoroutineScope,
    private val ioRetryDelayMillis: Long = DATASTORE_IO_RETRY_DELAY_MILLIS,
) : ComicReaderModePreferencesStore {
    private val hydrationState = MutableStateFlow(false)
    override val isHydratedFlow: StateFlow<Boolean> = hydrationState

    private val readerReady = MutableStateFlow(false)
    override val isReadyForReaderFlow: StateFlow<Boolean> = readerReady

    private val preferencesState = MutableStateFlow(ComicReaderModePreferences())
    override val preferencesFlow: StateFlow<ComicReaderModePreferences> = preferencesState

    init {
        scope.launch {
            dataStore.data
                .retryWhen { error, _ ->
                    if (error !is IOException) return@retryWhen false
                    readerReady.value = true
                    delay(ioRetryDelayMillis)
                    true
                }
                .collect { preferences ->
                    preferencesState.value = toComicReaderModePreferences(preferences)
                    hydrationState.value = true
                    readerReady.value = true
                }
        }
    }

    override suspend fun setLibraryMode(
        libraryId: String,
        mode: ComicReaderMode,
    ) {
        dataStore.edit { preferences ->
            preferences[ReaderModeKeys.libraryMode(libraryId)] = mode.name
        }
    }

    override suspend fun setSeriesModeOverride(
        seriesKey: String,
        mode: ComicReaderMode?,
    ) {
        dataStore.edit { preferences ->
            val key = ReaderModeKeys.seriesMode(seriesKey)
            if (mode == null) {
                preferences.remove(key)
            } else {
                preferences[key] = mode.name
            }
        }
    }
}

private fun toComicReaderModePreferences(
    preferences: Preferences,
): ComicReaderModePreferences {
    val libraryModesById = mutableMapOf<String, ComicReaderMode>()
    val seriesModesByKey = mutableMapOf<String, ComicReaderMode>()
    preferences.asMap().forEach { (key, value) ->
        val rawValue = value as? String ?: return@forEach
        val mode = runCatching { ComicReaderMode.valueOf(rawValue) }.getOrNull() ?: return@forEach
        when {
            key.name.startsWith(LIBRARY_MODE_PREFIX) -> {
                decodeComicPreferenceId(key.name.removePrefix(LIBRARY_MODE_PREFIX))?.let { decodedId ->
                    libraryModesById[decodedId] = mode
                }
            }

            key.name.startsWith(SERIES_MODE_PREFIX) -> {
                decodeComicPreferenceId(key.name.removePrefix(SERIES_MODE_PREFIX))?.let { decodedId ->
                    seriesModesByKey[decodedId] = mode
                }
            }
        }
    }
    return ComicReaderModePreferences(
        libraryModesById = libraryModesById,
        seriesModesByKey = seriesModesByKey,
    )
}

private val Context.comicReaderModePreferencesDataStore: DataStore<Preferences> by preferencesDataStore(
    name = COMIC_READER_MODE_DATASTORE_NAME,
)

private object ReaderModeKeys {
    fun libraryMode(
        libraryId: String,
    ) = stringPreferencesKey(LIBRARY_MODE_PREFIX + encodeComicPreferenceId(libraryId))

    fun seriesMode(
        seriesKey: String,
    ) = stringPreferencesKey(SERIES_MODE_PREFIX + encodeComicPreferenceId(seriesKey))
}

internal const val COMIC_READER_MODE_DATASTORE_NAME = "comic_reader_mode_preferences"
internal const val LIBRARY_MODE_PREFIX = "library_mode."
internal const val SERIES_MODE_PREFIX = "series_mode."
