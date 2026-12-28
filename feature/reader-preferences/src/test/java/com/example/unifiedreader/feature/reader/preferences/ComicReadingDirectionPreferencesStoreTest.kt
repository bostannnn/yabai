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
class ComicReadingDirectionPreferencesStoreTest {
    @Test
    fun `store reports hydrated after first DataStore value`() = runTest {
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        val data = MutableSharedFlow<Preferences>(replay = 1)
        val store = DataStoreComicReadingDirectionPreferencesStore(
            context = context,
            dataStore = FlowBackedDirectionPreferencesDataStore(data),
            scope = backgroundScope + Dispatchers.IO,
        )

        assertFalse(store.isHydratedFlow.value)

        data.emit(emptyPreferences())

        assertTrue(store.isHydratedFlow.first { it })
    }

    @Test
    fun `read errors neither hydrate nor replace the last loaded direction`() = runTest {
        val key = stringPreferencesKey(LIBRARY_DIRECTION_PREFIX + encodeComicPreferenceId("library"))
        var attempts = 0
        val data = flow {
            if (++attempts == 1) throw IOException("First read failed")
            emit(mutablePreferencesOf(key to ComicReadingDirection.RTL.name))
            throw IOException("Later read failed")
        }
        val store = DataStoreComicReadingDirectionPreferencesStore(
            context = ApplicationProvider.getApplicationContext(),
            dataStore = FlowBackedDirectionPreferencesDataStore(data),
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
        assertEquals(ComicReadingDirection.RTL, store.preferencesFlow.value.libraryDirectionsById["library"])
    }

    @Test
    fun `store persists library and series directions`() = runTest {
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        val dataStore = PreferenceDataStoreFactory.create(
            scope = backgroundScope,
            produceFile = {
                File(context.cacheDir, "comic-direction-test.preferences_pb")
            },
        )
        val store = DataStoreComicReadingDirectionPreferencesStore(
            context = context,
            dataStore = dataStore,
            scope = backgroundScope + Dispatchers.IO,
        )

        store.setLibraryDirection(
            libraryId = "kavita:library:comics",
            direction = ComicReadingDirection.RTL,
        )
        store.setSeriesDirectionOverride(
            seriesKey = "kavita:library:comics::Akira",
            direction = ComicReadingDirection.LTR,
        )

        val preferences = store.preferencesFlow.first { current ->
            current.libraryDirectionsById.isNotEmpty() && current.seriesDirectionsByKey.isNotEmpty()
        }

        assertEquals(
            ComicReadingDirection.RTL,
            preferences.libraryDirectionsById["kavita:library:comics"],
        )
        assertEquals(
            ComicReadingDirection.LTR,
            preferences.seriesDirectionsByKey["kavita:library:comics::Akira"],
        )
    }

    @Test
    fun `store removes series override when null is saved`() = runTest {
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        val dataStore = PreferenceDataStoreFactory.create(
            scope = backgroundScope,
            produceFile = {
                File(context.cacheDir, "comic-direction-remove-test.preferences_pb")
            },
        )
        val store = DataStoreComicReadingDirectionPreferencesStore(
            context = context,
            dataStore = dataStore,
            scope = backgroundScope + Dispatchers.IO,
        )

        val seriesKey = "kavita:library:manga::Berserk"
        // preferencesFlow is collected on Dispatchers.IO, so wait for each edit to land instead of
        // reading whatever value the collector has reached (the saved override, on a slow machine).
        store.setSeriesDirectionOverride(
            seriesKey = seriesKey,
            direction = ComicReadingDirection.RTL,
        )
        store.preferencesFlow.first { current -> seriesKey in current.seriesDirectionsByKey }
        store.setSeriesDirectionOverride(
            seriesKey = seriesKey,
            direction = null,
        )

        val preferences = store.preferencesFlow.first { current -> seriesKey !in current.seriesDirectionsByKey }

        assertTrue(preferences.seriesDirectionsByKey.isEmpty())
    }
}

private class FlowBackedDirectionPreferencesDataStore(
    override val data: Flow<Preferences>,
) : DataStore<Preferences> {
    override suspend fun updateData(
        transform: suspend (t: Preferences) -> Preferences,
    ): Preferences = error("Not supported in this test.")
}
