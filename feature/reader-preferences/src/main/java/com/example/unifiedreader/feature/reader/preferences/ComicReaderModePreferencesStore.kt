package com.example.unifiedreader.feature.reader.preferences

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.StateFlow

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
    dataStore: DataStore<Preferences> = context.applicationContext.comicReaderModePreferencesDataStore,
    scope: CoroutineScope,
    ioRetryDelayMillis: Long = DATASTORE_IO_RETRY_DELAY_MILLIS,
) : ComicReaderModePreferencesStore {
    private val support = ComicPreferenceStoreSupport(
        dataStore = dataStore,
        libraryPrefix = LIBRARY_MODE_PREFIX,
        seriesPrefix = SERIES_MODE_PREFIX,
        entries = ComicReaderMode.entries,
        createPreferences = ::ComicReaderModePreferences,
    )

    override val isHydratedFlow = support.isHydratedFlow
    override val isReadyForReaderFlow = support.isReadyForReaderFlow
    override val preferencesFlow = support.preferencesFlow

    init {
        support.observe(scope, ioRetryDelayMillis)
    }

    override suspend fun setLibraryMode(
        libraryId: String,
        mode: ComicReaderMode,
    ) = support.setLibrary(libraryId, mode)

    override suspend fun setSeriesModeOverride(
        seriesKey: String,
        mode: ComicReaderMode?,
    ) = support.setSeriesOverride(seriesKey, mode)
}

private val Context.comicReaderModePreferencesDataStore: DataStore<Preferences> by preferencesDataStore(
    name = COMIC_READER_MODE_DATASTORE_NAME,
)

internal const val COMIC_READER_MODE_DATASTORE_NAME = "comic_reader_mode_preferences"
internal const val LIBRARY_MODE_PREFIX = "library_mode."
internal const val SERIES_MODE_PREFIX = "series_mode."
