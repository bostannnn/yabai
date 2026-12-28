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

interface ComicReadingDirectionPreferencesStore {
    /** True once preferencesFlow holds a successful DataStore read, even if it was empty. */
    val isHydratedFlow: StateFlow<Boolean>

    /** The reader can restore and save progress with defaults after an I/O failure. */
    val isReadyForReaderFlow: StateFlow<Boolean> get() = isHydratedFlow

    val preferencesFlow: StateFlow<ComicReadingDirectionPreferences>

    suspend fun setLibraryDirection(
        libraryId: String,
        direction: ComicReadingDirection,
    )

    suspend fun setSeriesDirectionOverride(
        seriesKey: String,
        direction: ComicReadingDirection?,
    )
}

class DataStoreComicReadingDirectionPreferencesStore(
    context: Context,
    private val dataStore: DataStore<Preferences> = context.applicationContext.comicReadingDirectionPreferencesDataStore,
    /** The app scope; saves run on it so they outlive the reader. */
    private val scope: CoroutineScope,
    private val ioRetryDelayMillis: Long = DATASTORE_IO_RETRY_DELAY_MILLIS,
) : ComicReadingDirectionPreferencesStore {
    private val hydrationState = MutableStateFlow(false)
    override val isHydratedFlow: StateFlow<Boolean> = hydrationState

    private val readerReady = MutableStateFlow(false)
    override val isReadyForReaderFlow: StateFlow<Boolean> = readerReady

    private val preferencesState = MutableStateFlow(ComicReadingDirectionPreferences())
    override val preferencesFlow: StateFlow<ComicReadingDirectionPreferences> = preferencesState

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
                    preferencesState.value = toComicReadingDirectionPreferences(preferences)
                    hydrationState.value = true
                    readerReady.value = true
                }
        }
    }

    override suspend fun setLibraryDirection(
        libraryId: String,
        direction: ComicReadingDirection,
    ) {
        dataStore.edit { preferences ->
            preferences[DirectionKeys.libraryDirection(libraryId)] = direction.name
        }
    }

    override suspend fun setSeriesDirectionOverride(
        seriesKey: String,
        direction: ComicReadingDirection?,
    ) {
        dataStore.edit { preferences ->
            val key = DirectionKeys.seriesDirection(seriesKey)
            if (direction == null) {
                preferences.remove(key)
            } else {
                preferences[key] = direction.name
            }
        }
    }
}

private fun toComicReadingDirectionPreferences(
    preferences: Preferences,
): ComicReadingDirectionPreferences {
    val libraryDirectionsById = mutableMapOf<String, ComicReadingDirection>()
    val seriesDirectionsByKey = mutableMapOf<String, ComicReadingDirection>()
    preferences.asMap().forEach { (key, value) ->
        val rawValue = value as? String ?: return@forEach
        val direction = runCatching { ComicReadingDirection.valueOf(rawValue) }.getOrNull() ?: return@forEach
        when {
            key.name.startsWith(LIBRARY_DIRECTION_PREFIX) -> {
                decodeComicPreferenceId(key.name.removePrefix(LIBRARY_DIRECTION_PREFIX))?.let { decodedId ->
                    libraryDirectionsById[decodedId] = direction
                }
            }

            key.name.startsWith(SERIES_DIRECTION_PREFIX) -> {
                decodeComicPreferenceId(key.name.removePrefix(SERIES_DIRECTION_PREFIX))?.let { decodedId ->
                    seriesDirectionsByKey[decodedId] = direction
                }
            }
        }
    }
    return ComicReadingDirectionPreferences(
        libraryDirectionsById = libraryDirectionsById,
        seriesDirectionsByKey = seriesDirectionsByKey,
    )
}

private val Context.comicReadingDirectionPreferencesDataStore: DataStore<Preferences> by preferencesDataStore(
    name = COMIC_READING_DIRECTION_DATASTORE_NAME,
)

private object DirectionKeys {
    fun libraryDirection(
        libraryId: String,
    ) = stringPreferencesKey(LIBRARY_DIRECTION_PREFIX + encodeComicPreferenceId(libraryId))

    fun seriesDirection(
        seriesKey: String,
    ) = stringPreferencesKey(SERIES_DIRECTION_PREFIX + encodeComicPreferenceId(seriesKey))
}

internal const val COMIC_READING_DIRECTION_DATASTORE_NAME = "comic_reading_direction_preferences"
internal const val LIBRARY_DIRECTION_PREFIX = "library_direction."
internal const val SERIES_DIRECTION_PREFIX = "series_direction."
internal const val DATASTORE_IO_RETRY_DELAY_MILLIS = 1_000L
