package com.example.unifiedreader

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.feature.reader.comics.ComicsReaderModeKey
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReaderModePreferencesStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AppComicReaderModeControllerTest {
    @Test
    fun `cancelling mode observation stops state updates and item cleanup`() = runTest {
        val item = sampleItem(format = FormatType.CBZ)
        val store = FakeComicReaderModePreferencesStore()
        store.setLibraryMode(item.libraryId, ComicReaderMode.Paged)
        val sessions = FakeReaderSessionStore()
        val mode = ComicReaderMode.VerticalScroll
        sessions.updateSession(item, preferences = mapOf(ComicsReaderModeKey to mode.name))
        val controller = AppComicReaderModeController(store, sessions, FakeReadableItemRepository(listOf(item)))
        var state = AppUiState()
        val observation = controller.observePreferences(this) { state = it(state) }
        advanceUntilIdle()
        observation.cancelAndJoin()

        assertEquals(store.preferencesFlow.value, state.comicReaderModePreferences)
        store.setLibraryMode(item.libraryId, mode)
        advanceUntilIdle()
        assertEquals(ComicReaderMode.Paged, state.comicReaderModePreferences.libraryModesById[item.libraryId])
        assertEquals(mode.name, sessions.getSession(item)?.preferences?.get(ComicsReaderModeKey))
    }

    @Test
    fun `a library mode change clears the series immediately but waits for the hidden item`() = runTest {
        val item = sampleItem(format = FormatType.CBZ).copy(remoteFileType = "series-1")
        val repository = FakeReadableItemRepository()
        val store = FakeComicReaderModePreferencesStore()
        val mode = ComicReaderMode.VerticalScroll
        store.setSeriesModeOverride(requireNotNull(item.comicSeriesPreferenceKey()), mode)
        val sessions = FakeReaderSessionStore()
        sessions.updateSession(item, preferences = mapOf(ComicsReaderModeKey to mode.name))
        val controller = AppComicReaderModeController(store, sessions, repository)
        val observation = controller.observePreferences(this) {}
        try {
            advanceUntilIdle()
            controller.onLibraryModeSelected(this, item.libraryId, mode)
            advanceUntilIdle()
            assertTrue(store.preferencesFlow.value.seriesModesByKey.isEmpty())
            assertEquals(mode.name, sessions.getSession(item)?.preferences?.get(ComicsReaderModeKey))

            repository.emitItems(listOf(item))
            advanceUntilIdle()
            assertEquals("", sessions.getSession(item)?.preferences?.get(ComicsReaderModeKey))
        } finally {
            observation.cancel()
        }
    }

    @Test
    fun `item mode survives startup until the loaded library setting matches it`() = runTest {
        val item = sampleItem(format = FormatType.CBZ)
        val hydrated = MutableStateFlow(false)
        val store = object : ComicReaderModePreferencesStore by FakeComicReaderModePreferencesStore() {
            override val isHydratedFlow = hydrated
        }
        val sessions = FakeReaderSessionStore().apply {
            updateSession(item = item, preferences = mapOf(ComicsReaderModeKey to ComicReaderMode.Paged.name))
        }
        val controller = AppComicReaderModeController(
            preferencesStore = store,
            readerSessionStore = sessions,
            readableItemRepository = FakeReadableItemRepository(items = listOf(item)),
        )
        val observation = controller.observePreferences(scope = this, updateState = {})
        try {
            advanceUntilIdle()
            assertEquals(ComicReaderMode.Paged.name, sessions.getSession(item)?.preferences?.get(ComicsReaderModeKey))

            store.setLibraryMode(item.libraryId, ComicReaderMode.VerticalScroll)
            hydrated.value = true
            advanceUntilIdle()
            assertEquals(ComicReaderMode.Paged.name, sessions.getSession(item)?.preferences?.get(ComicsReaderModeKey))

            store.setLibraryMode(item.libraryId, ComicReaderMode.Paged)
            advanceUntilIdle()
            assertEquals("", sessions.getSession(item)?.preferences?.get(ComicsReaderModeKey))
        } finally {
            observation.cancel()
        }
    }

    @Test
    fun `library reader mode change clears redundant child overrides`() = runTest {
        val libraryId = SourceType.KAVITA.remoteLibraryId("webtoons")
        val item = ReadableItem(
            id = "kavita:item:tog-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            remoteId = "tog-1",
            remoteFileType = "Tower of God",
            title = "Tower of God 001",
            format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Tower of God"),
        )
        val preferencesStore = FakeComicReaderModePreferencesStore()
        preferencesStore.setLibraryMode(libraryId, ComicReaderMode.Paged)
        preferencesStore.setSeriesModeOverride("$libraryId::Tower of God", ComicReaderMode.VerticalScroll)
        val sessionStore = FakeReaderSessionStore().apply {
            updateSession(
                item = item,
                pageCount = null,
                preferences = mapOf(
                    ComicsReaderModeKey to ComicReaderMode.VerticalScroll.name,
                ),
            )
        }
        val controller = AppComicReaderModeController(
            preferencesStore = preferencesStore,
            readerSessionStore = sessionStore,
            readableItemRepository = FakeReadableItemRepository(items = listOf(item)),
        )
        val observationJob = controller.observePreferences(
            scope = this,
            updateState = {},
        )
        try {
            controller.onLibraryModeSelected(
                scope = this,
                libraryId = libraryId,
                mode = ComicReaderMode.VerticalScroll,
            )
            advanceUntilIdle()

            val preferences = preferencesStore.preferencesFlow.value
            assertEquals(ComicReaderMode.VerticalScroll, preferences.libraryModesById[libraryId])
            assertTrue(preferences.seriesModesByKey.isEmpty())
            assertEquals(
                "",
                sessionStore.getSession(item)?.preferences?.get(ComicsReaderModeKey),
            )
        } finally {
            observationJob.cancel()
        }
    }
}
