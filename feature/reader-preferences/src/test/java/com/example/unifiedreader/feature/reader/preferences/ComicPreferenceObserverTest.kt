package com.example.unifiedreader.feature.reader.preferences

import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class ComicPreferenceObserverTest {
    @Test
    fun `state publishes before hydration then cleanup writes series before items`() = runTest {
        val item = readerModeComicItem()
        val key = requireNotNull(item.comicSeriesPreferenceKey())
        val mode = ComicReaderMode.VerticalScroll
        val preferences = ComicReaderModePreferences(
            libraryModesById = mapOf(item.libraryId to mode),
            seriesModesByKey = mapOf(key to mode),
        )
        val writes = mutableListOf<Pair<String, ComicReaderMode?>>()
        val store = object : ComicReaderModePreferencesStore {
            override val preferencesFlow = MutableStateFlow(preferences)
            override val isReadyForReaderFlow = MutableStateFlow(true)
            override val isHydratedFlow = MutableStateFlow(false)

            override suspend fun setLibraryMode(libraryId: String, mode: ComicReaderMode) {
                error("Unexpected library write")
            }

            override suspend fun setSeriesModeOverride(seriesKey: String, mode: ComicReaderMode?) {
                writes.add(seriesKey to mode)
            }
        }
        val published = mutableListOf<ComicReaderModePreferences>()
        val observation = ComicPreferenceObserver.readerMode(backgroundScope, store).observe(
            observeItems = {
                assertTrue(store.isHydratedFlow.value)
                flowOf(listOf(item))
            },
            observeSessions = {
                assertTrue(store.isHydratedFlow.value)
                flowOf(mapOf(item.id to mode))
            },
            readOverrides = { it },
            writeItem = { id, value -> writes.add(id to value) },
            onPreferences = { published.add(it) },
        )
        runCurrent()
        assertEquals(listOf(preferences), published)
        assertTrue(writes.isEmpty())

        store.isHydratedFlow.value = true
        runCurrent()
        assertEquals(listOf(key to null, item.id to null), writes)
        observation.cancel()
    }
}
