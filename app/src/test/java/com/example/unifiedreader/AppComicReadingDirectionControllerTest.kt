package com.example.unifiedreader

import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.runtime.snapshots.SnapshotStateObserver
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.buildSeriesContainer
import com.example.unifiedreader.core.model.comicSeriesPreferenceKey
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.feature.reader.comics.ComicsReadingDirectionKey
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirectionPreferencesStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AppComicReadingDirectionControllerTest {
    @Test
    fun `cancelling direction observation stops state updates and item cleanup`() = runTest {
        val item = sampleItem(format = FormatType.CBZ)
        val store = FakeComicReadingDirectionPreferencesStore()
        store.setLibraryDirection(item.libraryId, ComicReadingDirection.LTR)
        val sessions = FakeReaderSessionStore()
        val direction = ComicReadingDirection.RTL
        sessions.updateSession(item, preferences = mapOf(ComicsReadingDirectionKey to direction.name))
        val controller = AppComicReadingDirectionController(store, sessions, FakeReadableItemRepository(listOf(item)))
        var state = AppUiState()
        val observation = controller.observePreferences(this) { state = it(state) }
        advanceUntilIdle()
        observation.cancelAndJoin()

        assertEquals(store.preferencesFlow.value, state.comicReadingDirectionPreferences)
        store.setLibraryDirection(item.libraryId, direction)
        advanceUntilIdle()
        assertEquals(ComicReadingDirection.LTR, state.comicReadingDirectionPreferences.libraryDirectionsById[item.libraryId])
        assertEquals(direction.name, sessions.getSession(item)?.preferences?.get(ComicsReadingDirectionKey))
    }

    @Test
    fun `a library direction change clears the series immediately but waits for the hidden item`() = runTest {
        val item = sampleItem(format = FormatType.CBZ).copy(remoteFileType = "series-1")
        val repository = FakeReadableItemRepository()
        val store = FakeComicReadingDirectionPreferencesStore()
        val direction = ComicReadingDirection.RTL
        store.setSeriesDirectionOverride(requireNotNull(item.comicSeriesPreferenceKey()), direction)
        val sessions = FakeReaderSessionStore()
        sessions.updateSession(item, preferences = mapOf(ComicsReadingDirectionKey to direction.name))
        val controller = AppComicReadingDirectionController(store, sessions, repository)
        val observation = controller.observePreferences(this) {}
        try {
            advanceUntilIdle()
            controller.onLibraryDirectionSelected(this, item.libraryId, direction)
            advanceUntilIdle()
            assertTrue(store.preferencesFlow.value.seriesDirectionsByKey.isEmpty())
            assertEquals(direction.name, sessions.getSession(item)?.preferences?.get(ComicsReadingDirectionKey))

            repository.emitItems(listOf(item))
            advanceUntilIdle()
            assertEquals("", sessions.getSession(item)?.preferences?.get(ComicsReadingDirectionKey))
        } finally {
            observation.cancel()
        }
    }

    @Test
    fun `pile direction ignores tab changes but observes direction changes`() {
        val issue = sampleItem(format = FormatType.CBZ).copy(remoteFileType = "series-1")
        val series = buildSeriesContainer(SourceType.KAVITA, "${issue.libraryId}::series-1", listOf(issue))
        val observer = SnapshotStateObserver { callback -> callback() }
        var invalidations = 0
        Dispatchers.setMain(Dispatchers.Unconfined)
        var viewModel: AppViewModel? = null
        try {
            viewModel = createViewModel(sampleItems = listOf(issue))
            val direction = viewModel::seriesReadingDirectionFor
            Snapshot.sendApplyNotifications()
            observer.start()
            observer.observeReads(series, { invalidations++ }) {
                assertEquals(ComicReadingDirection.LTR, direction(series))
            }

            viewModel.onTopLevelSelected(TopLevelDestination.Settings)
            Snapshot.sendApplyNotifications()
            assertEquals(0, invalidations)

            viewModel.onLibraryDirectionSelected(issue.libraryId, ComicReadingDirection.RTL)
            Snapshot.sendApplyNotifications()
            assertEquals(1, invalidations)
            assertEquals(ComicReadingDirection.RTL, direction(series))
        } finally {
            observer.stop()
            viewModel?.let(::clearViewModel)
            Dispatchers.resetMain()
        }
    }

    @Test
    fun `item direction survives startup until the loaded library setting matches it`() = runTest {
        val item = sampleItem(format = FormatType.CBZ)
        val hydrated = MutableStateFlow(false)
        val store = object : ComicReadingDirectionPreferencesStore by FakeComicReadingDirectionPreferencesStore() {
            override val isHydratedFlow = hydrated
        }
        val sessions = FakeReaderSessionStore().apply {
            updateSession(item = item, preferences = mapOf(ComicsReadingDirectionKey to ComicReadingDirection.LTR.name))
        }
        val controller = AppComicReadingDirectionController(
            preferencesStore = store,
            readerSessionStore = sessions,
            readableItemRepository = FakeReadableItemRepository(items = listOf(item)),
        )
        val observation = controller.observePreferences(scope = this, updateState = {})
        try {
            advanceUntilIdle()
            assertEquals(ComicReadingDirection.LTR.name, sessions.getSession(item)?.preferences?.get(ComicsReadingDirectionKey))

            store.setLibraryDirection(item.libraryId, ComicReadingDirection.RTL)
            hydrated.value = true
            advanceUntilIdle()
            assertEquals(ComicReadingDirection.LTR.name, sessions.getSession(item)?.preferences?.get(ComicsReadingDirectionKey))

            store.setLibraryDirection(item.libraryId, ComicReadingDirection.LTR)
            advanceUntilIdle()
            assertEquals("", sessions.getSession(item)?.preferences?.get(ComicsReadingDirectionKey))
        } finally {
            observation.cancel()
        }
    }

    @Test
    fun `library direction change clears redundant child overrides`() = runTest {
        val libraryId = SourceType.KAVITA.remoteLibraryId("comics")
        val item = ReadableItem(
            id = "kavita:item:akira-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            remoteId = "akira-1",
            remoteFileType = "Akira",
            title = "Akira 001",
            format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Akira"),
        )
        val preferencesStore = FakeComicReadingDirectionPreferencesStore()
        preferencesStore.setLibraryDirection(libraryId, ComicReadingDirection.LTR)
        preferencesStore.setSeriesDirectionOverride("$libraryId::Akira", ComicReadingDirection.RTL)
        val sessionStore = FakeReaderSessionStore().apply {
            updateSession(
                item = item,
                pageCount = null,
                preferences = mapOf(
                    ComicsReadingDirectionKey to ComicReadingDirection.RTL.name,
                ),
            )
        }
        val controller = AppComicReadingDirectionController(
            preferencesStore = preferencesStore,
            readerSessionStore = sessionStore,
            readableItemRepository = FakeReadableItemRepository(items = listOf(item)),
        )
        val observationJob = controller.observePreferences(
            scope = this,
            updateState = {},
        )
        try {
            controller.onLibraryDirectionSelected(
                scope = this,
                libraryId = libraryId,
                direction = ComicReadingDirection.RTL,
            )
            advanceUntilIdle()

            val preferences = preferencesStore.preferencesFlow.value
            assertEquals(ComicReadingDirection.RTL, preferences.libraryDirectionsById[libraryId])
            assertTrue(preferences.seriesDirectionsByKey.isEmpty())
            assertEquals(
                "",
                sessionStore.getSession(item)?.preferences?.get(ComicsReadingDirectionKey),
            )
        } finally {
            observationJob.cancel()
        }
    }

    @Test
    fun `library direction change reconciles hidden item override after items hydrate`() = runTest {
        val libraryId = SourceType.KAVITA.remoteLibraryId("comics")
        val item = ReadableItem(
            id = "kavita:item:akira-1",
            sourceType = SourceType.KAVITA,
            libraryId = libraryId,
            remoteId = "akira-1",
            remoteFileType = "Akira",
            title = "Akira 001",
            format = FormatType.CBZ,
            comicMetadata = ComicMetadata(series = "Akira"),
        )
        val readableItemRepository = FakeReadableItemRepository()
        val preferencesStore = FakeComicReadingDirectionPreferencesStore()
        preferencesStore.setLibraryDirection(libraryId, ComicReadingDirection.LTR)
        val sessionStore = FakeReaderSessionStore().apply {
            updateSession(
                item = item,
                preferences = mapOf(
                    ComicsReadingDirectionKey to ComicReadingDirection.RTL.name,
                ),
            )
        }
        val controller = AppComicReadingDirectionController(
            preferencesStore = preferencesStore,
            readerSessionStore = sessionStore,
            readableItemRepository = readableItemRepository,
        )
        val observationJob = controller.observePreferences(
            scope = this,
            updateState = {},
        )
        try {
            controller.onLibraryDirectionSelected(
                scope = this,
                libraryId = libraryId,
                direction = ComicReadingDirection.RTL,
            )
            advanceUntilIdle()

            assertEquals(
                ComicReadingDirection.RTL.name,
                sessionStore.getSession(item)?.preferences?.get(ComicsReadingDirectionKey),
            )

            readableItemRepository.emitItems(listOf(item))
            advanceUntilIdle()

            assertEquals(
                "",
                sessionStore.getSession(item)?.preferences?.get(ComicsReadingDirectionKey),
            )
        } finally {
            observationJob.cancel()
        }
    }
}
