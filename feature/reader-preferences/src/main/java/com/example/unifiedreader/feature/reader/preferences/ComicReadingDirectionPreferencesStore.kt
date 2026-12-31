package com.example.unifiedreader.feature.reader.preferences

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.StateFlow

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
    dataStore: DataStore<Preferences> = context.applicationContext.comicReadingDirectionPreferencesDataStore,
    scope: CoroutineScope,
    ioRetryDelayMillis: Long = DATASTORE_IO_RETRY_DELAY_MILLIS,
) : ComicReadingDirectionPreferencesStore {
    private val support = ComicPreferenceStoreSupport(
        dataStore = dataStore,
        libraryPrefix = LIBRARY_DIRECTION_PREFIX,
        seriesPrefix = SERIES_DIRECTION_PREFIX,
        entries = ComicReadingDirection.entries,
        createPreferences = ::ComicReadingDirectionPreferences,
    )

    override val isHydratedFlow = support.isHydratedFlow
    override val isReadyForReaderFlow = support.isReadyForReaderFlow
    override val preferencesFlow = support.preferencesFlow

    init {
        support.observe(scope, ioRetryDelayMillis)
    }

    override suspend fun setLibraryDirection(
        libraryId: String,
        direction: ComicReadingDirection,
    ) = support.setLibrary(libraryId, direction)

    override suspend fun setSeriesDirectionOverride(
        seriesKey: String,
        direction: ComicReadingDirection?,
    ) = support.setSeriesOverride(seriesKey, direction)
}

private val Context.comicReadingDirectionPreferencesDataStore: DataStore<Preferences> by preferencesDataStore(
    name = COMIC_READING_DIRECTION_DATASTORE_NAME,
)

internal const val COMIC_READING_DIRECTION_DATASTORE_NAME = "comic_reading_direction_preferences"
internal const val LIBRARY_DIRECTION_PREFIX = "library_direction."
internal const val SERIES_DIRECTION_PREFIX = "series_direction."
internal const val DATASTORE_IO_RETRY_DELAY_MILLIS = 1_000L
