package com.example.unifiedreader

import com.example.unifiedreader.core.common.mapNotNullValues
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.data.repository.ReadableItemRepository
import com.example.unifiedreader.feature.reader.comics.ComicsReadingDirectionKey
import com.example.unifiedreader.feature.reader.comics.restoreComicReadingDirectionOverride
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.preferences.ComicPreferenceObserver
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirectionPreferences
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirectionPreferencesStore
import com.example.unifiedreader.feature.reader.preferences.normalizeComicSeriesDirectionOverride
import com.example.unifiedreader.feature.reader.preferences.resolveInheritedComicReadingDirection
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

class AppComicReadingDirectionController @Inject constructor(
    private val preferencesStore: ComicReadingDirectionPreferencesStore,
    private val readerSessionStore: ReaderSessionStore,
    private val readableItemRepository: ReadableItemRepository,
) {
    fun observePreferences(
        scope: CoroutineScope,
        updateState: AppUiStateUpdater,
    ): Job = ComicPreferenceObserver.readingDirection(scope, preferencesStore).observe(
        observeItems = readableItemRepository::observeItems,
        observeSessions = readerSessionStore::sessionByItemIdFlow,
        readOverrides = { sessions ->
            sessions.mapNotNullValues { _, session -> restoreComicReadingDirectionOverride(session) }
        },
        writeItem = { itemId, direction ->
            readerSessionStore.updateSession(itemId, preferences = mapOf(ComicsReadingDirectionKey to direction?.name.orEmpty()))
        },
        onPreferences = { preferences ->
            updateState { it.copy(comicReadingDirectionPreferences = preferences) }
        },
    )

    fun onLibraryDirectionSelected(
        scope: CoroutineScope,
        libraryId: String,
        direction: ComicReadingDirection,
    ) {
        scope.launch {
            preferencesStore.setLibraryDirection(
                libraryId = libraryId,
                direction = direction,
            )
        }
    }

    fun onSeriesDirectionSelected(
        scope: CoroutineScope,
        item: ReadableItem,
        direction: ComicReadingDirection,
    ) {
        val seriesKey = item.comicSeriesPreferenceKey() ?: return
        val normalizedOverride = normalizeComicSeriesDirectionOverride(
            item = item,
            selectedDirection = direction,
            preferences = preferencesStore.preferencesFlow.value,
        )
        scope.launch {
            preferencesStore.setSeriesDirectionOverride(
                seriesKey = seriesKey,
                direction = normalizedOverride,
            )
        }
    }

    fun effectiveSeriesDirection(
        item: ReadableItem,
        currentPreferences: ComicReadingDirectionPreferences,
    ): ComicReadingDirection? = item
        .takeIf { current -> current.isSeriesContainer() }
        ?.comicSeriesPreferenceKey()
        ?.let {
            resolveInheritedComicReadingDirection(
                item = item,
                preferences = currentPreferences,
            )
        }
}
