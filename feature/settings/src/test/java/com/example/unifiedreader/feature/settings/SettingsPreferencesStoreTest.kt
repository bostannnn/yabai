package com.example.unifiedreader.feature.settings

import android.app.Application
import android.content.Context
import android.content.SharedPreferences
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.SharedPreferencesMigration
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.mutablePreferencesOf
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.test.core.app.ApplicationProvider
import java.io.File
import java.io.IOException
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class SettingsPreferencesStoreTest {
    @Test
    fun `data store persists theme mode for startup cache reads`() = soon {
        val fixture = createTestStoreFixture()

        fixture.store.setThemeMode(ThemeMode.Dark)

        assertEquals(
            ThemeMode.Dark,
            fixture.store.preferencesFlow.first { it.themeMode == ThemeMode.Dark }.themeMode,
        )
        assertEquals(
            ThemeMode.Dark,
            SettingsPreferencesStoreTestAccess.loadStartupPreferences(
                startupPreferences = fixture.startupPreferences,
                legacyPreferences = fixture.legacyPreferences,
            ).themeMode,
        )
    }

    @Test
    fun `legacy shared preferences migrate into data store`() = soon {
        val fixture = createTestStoreFixture(legacyThemeMode = ThemeMode.Dark)

        val migratedThemeMode = fixture.store.preferencesFlow
            .first { it.themeMode == ThemeMode.Dark }
            .themeMode

        assertEquals(ThemeMode.Dark, migratedThemeMode)
        assertEquals(
            ThemeMode.Dark,
            SettingsPreferencesStoreTestAccess.loadStartupPreferences(
                startupPreferences = fixture.startupPreferences,
                legacyPreferences = fixture.legacyPreferences,
            ).themeMode,
        )
    }

    @Test
    fun `io fallback retries and resumes preferences observation`() = soon {
        val context = ApplicationProvider.getApplicationContext<Application>()
        val suffix = System.nanoTime().toString()
        val startupPreferences = context.getSharedPreferences(
            "${SettingsPreferencesStoreTestAccess.startupSharedPreferencesName}_test_$suffix",
            Context.MODE_PRIVATE,
        )
        val legacyPreferences = context.getSharedPreferences(
            "${SettingsPreferencesStoreTestAccess.legacySharedPreferencesName}_test_$suffix",
            Context.MODE_PRIVATE,
        )
        startupPreferences.edit()
            .putString(SettingsPreferencesStoreTestAccess.themeModeKey, ThemeMode.Dark.storageValue)
            .commit()
        val failingDataStore = RecoveringPreferencesDataStore(initialThemeMode = ThemeMode.Light)
        val store = DataStoreSettingsPreferencesStore(
            appContext = context,
            dataStore = failingDataStore,
            startupPreferences = startupPreferences,
            ioRetryDelayMillis = 0L,
            scope = CoroutineScope(SupervisorJob() + Dispatchers.IO),
        )

        assertEquals(ThemeMode.Dark, store.preferencesFlow.value.themeMode)
        failingDataStore.awaitCollection()
        startupPreferences.edit()
            .putString(SettingsPreferencesStoreTestAccess.themeModeKey, ThemeMode.Light.storageValue)
            .commit()
        failingDataStore.fail()
        assertEquals(
            ThemeMode.Light,
            store.preferencesFlow.first { it.themeMode == ThemeMode.Light }.themeMode,
        )
        failingDataStore.setThemeMode(ThemeMode.Dark)
        assertEquals(
            ThemeMode.Dark,
            store.preferencesFlow.first { it.themeMode == ThemeMode.Dark }.themeMode,
        )
    }
}

/** The store works on real threads. If it stops there, say so instead of waiting for ever, as one run did in December. */
private fun soon(block: suspend CoroutineScope.() -> Unit) = runBlocking { withTimeout(20_000, block) }

private data class TestStoreFixture(
    val store: DataStoreSettingsPreferencesStore,
    val startupPreferences: SharedPreferences,
    val legacyPreferences: SharedPreferences,
)

private fun createTestStoreFixture(
    legacyThemeMode: ThemeMode? = null,
): TestStoreFixture {
    val context = ApplicationProvider.getApplicationContext<Application>()
    val suffix = System.nanoTime().toString()
    val legacyPreferencesName = "${SettingsPreferencesStoreTestAccess.legacySharedPreferencesName}_test_$suffix"
    val startupPreferencesName = "${SettingsPreferencesStoreTestAccess.startupSharedPreferencesName}_test_$suffix"
    val startupPreferences = context.getSharedPreferences(startupPreferencesName, Context.MODE_PRIVATE)
    val legacyPreferences = context.getSharedPreferences(legacyPreferencesName, Context.MODE_PRIVATE)
    if (legacyThemeMode != null) {
        legacyPreferences.edit()
            .putString(SettingsPreferencesStoreTestAccess.themeModeKey, legacyThemeMode.storageValue)
            .commit()
    }
    val dataStore = PreferenceDataStoreFactory.create(
        migrations = listOf(
            SharedPreferencesMigration(context, legacyPreferencesName),
        ),
        scope = CoroutineScope(SupervisorJob() + Dispatchers.IO),
        produceFile = {
            File(context.filesDir, "datastore/settings-preferences-test-$suffix.preferences_pb").apply {
                parentFile?.mkdirs()
            }
        },
    )

    return TestStoreFixture(
        store = DataStoreSettingsPreferencesStore(
            appContext = context,
            dataStore = dataStore,
            startupPreferences = startupPreferences,
            scope = CoroutineScope(SupervisorJob() + Dispatchers.IO),
        ),
        startupPreferences = startupPreferences,
        legacyPreferences = legacyPreferences,
    )
}

private class RecoveringPreferencesDataStore(
    initialThemeMode: ThemeMode? = null,
) : DataStore<Preferences> {
    private val collectionStarted = CompletableDeferred<Unit>()
    private val failRead = CompletableDeferred<Unit>()
    private val shouldFail = AtomicBoolean(true)
    private val preferencesState = MutableStateFlow<Preferences>(
        initialThemeMode?.let { themeMode ->
            mutablePreferencesOf(
                stringPreferencesKey(SettingsPreferencesStoreTestAccess.themeModeKey) to themeMode.storageValue,
            )
        } ?: emptyPreferences(),
    )

    override val data: Flow<Preferences> = flow {
        collectionStarted.complete(Unit)
        if (shouldFail.compareAndSet(true, false)) {
            failRead.await()
            throw IOException("Simulated read failure")
        }
        emitAll(preferencesState)
    }

    suspend fun awaitCollection() {
        withTimeout(1_000) {
            collectionStarted.await()
        }
    }

    fun fail() {
        failRead.complete(Unit)
    }

    fun setThemeMode(themeMode: ThemeMode) {
        preferencesState.value = mutablePreferencesOf(
            stringPreferencesKey(SettingsPreferencesStoreTestAccess.themeModeKey) to themeMode.storageValue,
        )
    }

    override suspend fun updateData(
        transform: suspend (t: Preferences) -> Preferences,
    ): Preferences = transform(preferencesState.value).also { updatedPreferences ->
        preferencesState.value = updatedPreferences
    }
}
