package com.example.unifiedreader

import com.example.unifiedreader.core.common.mapNotNullValues
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.data.repository.ReadableItemRepository
import com.example.unifiedreader.feature.reader.comics.ComicsReaderModeKey
import com.example.unifiedreader.feature.reader.comics.restoreComicReaderModeOverride
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.preferences.ComicPreferenceObserver
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReaderModePreferences
import com.example.unifiedreader.feature.reader.preferences.ComicReaderModePreferencesStore
import com.example.unifiedreader.feature.reader.preferences.normalizeComicSeriesModeOverride
import com.example.unifiedreader.feature.reader.preferences.resolveInheritedComicReaderMode
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

class AppComicReaderModeController @Inject constructor(
    private val preferencesStore: ComicReaderModePreferencesStore,
    private val readerSessionStore: ReaderSessionStore,
    private val readableItemRepository: ReadableItemRepository,
) {
    fun observePreferences(
        scope: CoroutineScope,
        updateState: AppUiStateUpdater,
    ): Job = ComicPreferenceObserver.readerMode(scope, preferencesStore).observe(
        observeItems = readableItemRepository::observeItems,
        observeSessions = readerSessionStore::sessionByItemIdFlow,
        readOverrides = { sessions ->
            sessions.mapNotNullValues { _, session -> restoreComicReaderModeOverride(session) }
        },
        writeItem = { itemId, mode ->
            readerSessionStore.updateSession(itemId, preferences = mapOf(ComicsReaderModeKey to mode?.name.orEmpty()))
        },
        onPreferences = { preferences ->
            updateState { it.copy(comicReaderModePreferences = preferences) }
        },
    )

    fun onLibraryModeSelected(
        scope: CoroutineScope,
        libraryId: String,
        mode: ComicReaderMode,
    ) {
        scope.launch {
            preferencesStore.setLibraryMode(
                libraryId = libraryId,
                mode = mode,
            )
        }
    }

    fun onSeriesModeSelected(
        scope: CoroutineScope,
        item: ReadableItem,
        mode: ComicReaderMode,
    ) {
        val seriesKey = item.comicSeriesPreferenceKey() ?: return
        val normalizedOverride = normalizeComicSeriesModeOverride(
            item = item,
            selectedMode = mode,
            preferences = preferencesStore.preferencesFlow.value,
        )
        scope.launch {
            preferencesStore.setSeriesModeOverride(
                seriesKey = seriesKey,
                mode = normalizedOverride,
            )
        }
    }

    fun effectiveSeriesMode(
        item: ReadableItem,
        currentPreferences: ComicReaderModePreferences,
    ): ComicReaderMode? = item
        .takeIf { current -> current.isSeriesContainer() }
        ?.comicSeriesPreferenceKey()
        ?.let {
            resolveInheritedComicReaderMode(
                item = item,
                preferences = currentPreferences,
            )
        }
}
