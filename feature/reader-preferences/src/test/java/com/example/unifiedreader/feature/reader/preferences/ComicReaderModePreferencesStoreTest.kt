package com.example.unifiedreader.feature.reader.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.mutablePreferencesOf
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.test.core.app.ApplicationProvider
import java.io.File
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.plus
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class ComicReaderModePreferencesStoreTest {
    @Test
    fun `store reports hydrated after first DataStore value`() = runTest {
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        val data = MutableSharedFlow<Preferences>(replay = 1)
        val store = DataStoreComicReaderModePreferencesStore(
            context = context,
            dataStore = FlowBackedReaderModePreferencesDataStore(data),
            scope = backgroundScope + Dispatchers.IO,
        )

        assertFalse(store.isHydratedFlow.value)

        data.emit(emptyPreferences())

        assertTrue(store.isHydratedFlow.first { it })
    }

    @Test
    fun `read errors neither hydrate nor replace the last loaded mode`() = runTest {
        val key = stringPreferencesKey(LIBRARY_MODE_PREFIX + encodeComicPreferenceId("library"))
        var attempts = 0
        val data = flow {
            if (++attempts == 1) throw IOException("First read failed")
            emit(mutablePreferencesOf(key to ComicReaderMode.VerticalScroll.name))
            throw IOException("Later read failed")
        }
        val store = DataStoreComicReaderModePreferencesStore(
            context = ApplicationProvider.getApplicationContext(),
            dataStore = FlowBackedReaderModePreferencesDataStore(data),
            scope = backgroundScope,
        )

        runCurrent()
        assertEquals(1, attempts)
        assertFalse(store.isHydratedFlow.value)

        // Observe the value immediately when the controller would be allowed to start cleanup.
        val atHydration = async(UnconfinedTestDispatcher(testScheduler)) {
            store.isHydratedFlow.first { it }
            store.preferencesFlow.value
        }
        advanceTimeBy(DATASTORE_IO_RETRY_DELAY_MILLIS)
        runCurrent()
        assertTrue(store.isHydratedFlow.value)
        assertEquals(store.preferencesFlow.value, atHydration.await())
        assertEquals(ComicReaderMode.VerticalScroll, store.preferencesFlow.value.libraryModesById["library"])
    }

    @Test
    fun `store persists library and series modes`() = runTest {
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        val dataStore = PreferenceDataStoreFactory.create(
            scope = backgroundScope,
            produceFile = {
                File(context.cacheDir, "comic-reader-mode-test.preferences_pb")
            },
        )
        val store = DataStoreComicReaderModePreferencesStore(
            context = context,
            dataStore = dataStore,
            scope = backgroundScope + Dispatchers.IO,
        )

        store.setLibraryMode(
            libraryId = "kavita:library:webtoons",
            mode = ComicReaderMode.VerticalScroll,
        )
        store.setSeriesModeOverride(
            seriesKey = "kavita:library:webtoons::Tower of God",
            mode = ComicReaderMode.Paged,
        )

        val preferences = store.preferencesFlow.first { current ->
            current.libraryModesById.isNotEmpty() && current.seriesModesByKey.isNotEmpty()
        }

        assertEquals(
            ComicReaderMode.VerticalScroll,
            preferences.libraryModesById["kavita:library:webtoons"],
        )
        assertEquals(
            ComicReaderMode.Paged,
            preferences.seriesModesByKey["kavita:library:webtoons::Tower of God"],
        )
    }

    @Test
    fun `store removes series override when null is saved`() = runTest {
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        val dataStore = PreferenceDataStoreFactory.create(
            scope = backgroundScope,
            produceFile = {
                File(context.cacheDir, "comic-reader-mode-remove-test.preferences_pb")
            },
        )
        val store = DataStoreComicReaderModePreferencesStore(
            context = context,
            dataStore = dataStore,
            scope = backgroundScope + Dispatchers.IO,
        )

        val seriesKey = "kavita:library:webtoons::Solo Leveling"
        // preferencesFlow is collected on Dispatchers.IO, so wait for each edit to land instead of
        // reading whatever value the collector has reached (the saved override, on a slow machine).
        store.setSeriesModeOverride(
            seriesKey = seriesKey,
            mode = ComicReaderMode.VerticalScroll,
        )
        store.preferencesFlow.first { current -> seriesKey in current.seriesModesByKey }
        store.setSeriesModeOverride(
            seriesKey = seriesKey,
            mode = null,
        )

        val preferences = store.preferencesFlow.first { current -> seriesKey !in current.seriesModesByKey }

        assertTrue(preferences.seriesModesByKey.isEmpty())
    }
}

private class FlowBackedReaderModePreferencesDataStore(
    override val data: Flow<Preferences>,
) : DataStore<Preferences> {
    override suspend fun updateData(
        transform: suspend (t: Preferences) -> Preferences,
    ): Preferences = error("Not supported in this test.")
}
