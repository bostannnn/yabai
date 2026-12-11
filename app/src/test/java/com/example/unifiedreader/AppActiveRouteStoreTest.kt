package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AppActiveRouteStoreTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val preferences = context.getSharedPreferences("unified_reader_active_route", Context.MODE_PRIVATE)
    private val seriesKeys = mapOf(SourceType.KAVITA to "kavita:library:1::12")

    @Before
    fun clearPreferences() {
        preferences.edit().clear().commit()
    }

    @Test
    fun `kavita series selection round trips using the existing preference key`() {
        val snapshot = AppActiveRouteSnapshot(
            topLevel = TopLevelDestination.Library,
            selectedSource = SourceType.KAVITA,
            selectedSeriesKeys = seriesKeys,
        )
        SharedPreferencesAppActiveRouteStore(context).save(snapshot)

        assertEquals(seriesKeys[SourceType.KAVITA], preferences.getString("selected_kavita_series_key", null))
        assertEquals(snapshot, SharedPreferencesAppActiveRouteStore(context).restore())
    }

    @Test
    fun `route written by 0_48_0 restores kavita selection and preserves blank values`() {
        preferences.edit()
            .putBoolean("has_snapshot", true)
            .putString("top_level", TopLevelDestination.Library.name)
            .putString("selected_source", SourceType.GRIMMORY.name)
            .putString("selected_kavita_series_key", "")
            .commit()

        val restored = SharedPreferencesAppActiveRouteStore(context).restore()
        assertEquals(SourceType.GRIMMORY, restored?.selectedSource)
        assertEquals(
            mapOf(SourceType.KAVITA to ""),
            restored?.selectedSeriesKeys,
        )
        val switched = requireNotNull(restored).copy(selectedSource = SourceType.KAVITA)
        SharedPreferencesAppActiveRouteStore(context).save(switched)
        assertEquals("", preferences.getString("selected_kavita_series_key", null))
        assertEquals(switched, SharedPreferencesAppActiveRouteStore(context).restore())
    }

    @Test
    fun `clearing the kavita selection removes its preference key`() {
        val store = SharedPreferencesAppActiveRouteStore(context)
        val snapshot = AppActiveRouteSnapshot(TopLevelDestination.Library, SourceType.GRIMMORY, seriesKeys)
        store.save(snapshot)
        val remaining = snapshot.copy(selectedSeriesKeys = seriesKeys - SourceType.KAVITA)
        store.save(remaining)

        assertFalse(preferences.contains("selected_kavita_series_key"))
        assertEquals(remaining, SharedPreferencesAppActiveRouteStore(context).restore())

        store.save(remaining.copy(selectedSeriesKeys = emptyMap()))
        assertEquals(emptyMap<SourceType, String>(), SharedPreferencesAppActiveRouteStore(context).restore()?.selectedSeriesKeys)
    }
}
