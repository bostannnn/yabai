package com.example.unifiedreader.feature.reader.comics

import android.graphics.Bitmap
import androidx.activity.ComponentActivity
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performSemanticsAction
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.emptyPreferences
import androidx.lifecycle.lifecycleScope
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.DataStoreComicReaderModePreferencesStore
import com.example.unifiedreader.feature.reader.preferences.DataStoreComicReadingDirectionPreferencesStore
import java.io.IOException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.launch
import kotlinx.coroutines.plus
import kotlinx.coroutines.test.TestCoroutineScheduler
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class ComicsReaderPreferenceFailureTest {
    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>()

    private val source = object : ComicPageSource {
        override fun getPages(item: ReadableItem) = List(5) { ComicPageSpec("p$it", it, "Page $it") }
        override suspend fun loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) =
            ComicPageLoadResult.Success(Bitmap.createBitmap(32, 48, Bitmap.Config.ARGB_8888).asImageBitmap())
    }

    @Test
    fun `leaving before recovered preferences reach the reader keeps both settings inherited`() {
        val scheduler = TestCoroutineScheduler()
        val scope = compose.activity.lifecycleScope + UnconfinedTestDispatcher(scheduler)
        val recovering = object : DataStore<Preferences> {
            var saved = emptyPreferences()
            override val data = flow {
                if (saved.asMap().isEmpty()) throw IOException("First read failed")
                emit(saved)
            }

            override suspend fun updateData(transform: suspend (t: Preferences) -> Preferences): Preferences =
                transform(saved).also { saved = it }
        }
        val direction = DataStoreComicReadingDirectionPreferencesStore(compose.activity, recovering, scope, ioRetryDelayMillis = 10L)
        val mode = DataStoreComicReaderModePreferencesStore(compose.activity, recovering, scope, ioRetryDelayMillis = 10L)
        val item = comicItem()
        val sessions = TestReaderSessionStore(isHydrated = true)
        val adapter = ComicsReaderSessionAdapter(sessions, direction, mode, scope)
        var open by mutableStateOf(true)
        compose.setContent {
            MaterialTheme {
                if (open) ComicsReaderScreen(item, source, adapter, adapter, onBack = {})
            }
        }
        compose.runOnIdle {
            assertFalse(direction.isHydratedFlow.value)
            assertFalse(mode.isHydratedFlow.value)
            scope.launch {
                direction.setLibraryDirection(item.libraryId, ComicReadingDirection.RTL)
                mode.setLibraryMode(item.libraryId, ComicReaderMode.VerticalScroll)
            }
            // Both retries finish in the same frame as disposal, before the restore effect runs.
            scheduler.advanceTimeBy(11L)
            assertEquals(ComicReadingDirection.RTL, adapter.loadReadingDirection(item))
            assertEquals(ComicReaderMode.VerticalScroll, adapter.loadReaderMode(item))
            open = false
        }
        compose.runOnIdle {
            assertEquals(1, sessions.flushPendingWritesCalls)
            val preferences = checkNotNull(sessions.getSession(item)).preferences
            assertNull(preferences[ComicsReadingDirectionKey])
            assertNull(preferences[ComicsReaderModeKey])
        }
    }

    @Test
    fun `leaving saves the selected page while both preference reads keep failing`() {
        val scheduler = TestCoroutineScheduler()
        val scope = compose.activity.lifecycleScope + UnconfinedTestDispatcher(scheduler)
        var attempts = 0
        val failing = object : DataStore<Preferences> {
            override val data = flow<Preferences> {
                attempts++
                throw IOException("Preferences unavailable")
            }

            override suspend fun updateData(transform: suspend (t: Preferences) -> Preferences): Preferences =
                error("Unexpected preference write")
        }
        val direction = DataStoreComicReadingDirectionPreferencesStore(compose.activity, failing, scope, ioRetryDelayMillis = 10L)
        val mode = DataStoreComicReaderModePreferencesStore(compose.activity, failing, scope, ioRetryDelayMillis = 10L)
        val item = comicItem()
        val sessions = TestReaderSessionStore(isHydrated = true)
        val choices = mapOf(
            ComicsReadingDirectionKey to ComicReadingDirection.LTR.name,
            ComicsReaderModeKey to ComicReaderMode.Paged.name,
            ComicsSpreadModeKey to ComicSpreadMode.Single.name,
        )
        sessions.updateSession(item, preferences = choices)
        val adapter = ComicsReaderSessionAdapter(sessions, direction, mode, scope)
        var open by mutableStateOf(true)
        compose.setContent {
            MaterialTheme {
                if (open) ComicsReaderScreen(item, source, adapter, adapter, onBack = {})
            }
        }
        scheduler.advanceTimeBy(11L)
        assertEquals(4, attempts)
        assertFalse(direction.isHydratedFlow.value)
        assertFalse(mode.isHydratedFlow.value)

        // Dispose in the same frame as the seek, before the delayed page save.
        compose.onNodeWithContentDescription("Reading position").performSemanticsAction(SemanticsActions.SetProgress) { seek ->
            seek(0.5f)
            open = false
        }
        compose.runOnIdle {
            assertEquals(2, sessions.getProgress(item)?.page)
            assertEquals(1, sessions.flushPendingWritesCalls)
            choices.forEach { (key, value) -> assertEquals(value, sessions.getSession(item)?.preferences?.get(key)) }
        }
    }
}
