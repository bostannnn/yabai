package com.example.unifiedreader

import android.content.ComponentName
import android.content.Context
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.material3.Text
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.feature.lists.ListFlightStage
import com.example.unifiedreader.feature.lists.ListFolderArt
import com.example.unifiedreader.feature.lists.ListsRouteState
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.ui.components.LocalAppGlassState
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.rememberAppGlassState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.ExternalResource
import org.junit.rules.RuleChain
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

/** Back on the top-level screens: what is open on the screen first, then the Library, and only from there out of the app. */
@RunWith(RobolectricTestRunner::class)
class TopLevelBackTest {
    private val composeRule = createAndroidComposeRule<ComponentActivity>()

    // These tests run without the app's manifest, so the empty activity has to be made known first.
    @get:Rule
    val rules: RuleChain = RuleChain.outerRule(object : ExternalResource() {
        override fun before() {
            val context = ApplicationProvider.getApplicationContext<Context>()
            shadowOf(context.packageManager).addActivityIfNotPresent(ComponentName(context, ComponentActivity::class.java))
        }
    }).around(composeRule)
    private var topLevel by mutableStateOf(TopLevelDestination.Library)
    private var pageOpen by mutableStateOf(false)
    private var seriesOpen by mutableStateOf(false)

    @Test
    fun `back from Lists, Journal and Settings shows the Library`() {
        show()
        for (destination in TopLevelDestination.entries - TopLevelDestination.Library) {
            composeRule.runOnIdle { topLevel = destination }
            back()
            assertEquals("from $destination", TopLevelDestination.Library, topLevel)
            assertFalse(composeRule.activity.isFinishing)
        }
    }

    @Test
    fun `back in the Library leaves the app`() {
        show()
        back()
        assertTrue(composeRule.activity.isFinishing)
    }

    @Test
    fun `a page open on the screen closes first`() {
        show()
        composeRule.runOnIdle { topLevel = TopLevelDestination.Settings }
        composeRule.runOnIdle { pageOpen = true }
        back()
        assertFalse(pageOpen)
        assertEquals(TopLevelDestination.Settings, topLevel)
        back()
        assertEquals(TopLevelDestination.Library, topLevel)
    }

    @Test
    fun `a series left open in the Library is still there`() {
        show()
        composeRule.runOnIdle { seriesOpen = true; topLevel = TopLevelDestination.Journal }
        back()
        assertEquals(TopLevelDestination.Library, topLevel)
        assertTrue(seriesOpen)
        back()
        assertFalse(seriesOpen)
        assertFalse(composeRule.activity.isFinishing)
    }

    @Test
    fun `neither the leaving list nor its selection takes Back from the next tab`() {
        val list = UserList("id", "Club", null, UserListKind.User, UserListOrder.Custom, false, 1, 1, 0, emptyList())
        val state = ListsRouteState(openListId = list.id)
        var leaving by mutableStateOf(false)
        var backs = 0
        composeRule.setContent {
            BackHandler { backs++ }
            CompositionLocalProvider(LocalAppScreenLeaving provides leaving) {
                val closesPage = rememberListsBackHandler(state, list)
                ListFlightStage(
                    state.flight, list, emptyMap(), ListFolderArt(cover = { _, _ -> }),
                    closesPage, { state.back() }, drawer = {}, page = {},
                )
            }
        }
        composeRule.runOnIdle { leaving = true }
        back()
        composeRule.runOnIdle { state.bookSelection = setOf("book") }
        back()
        assertEquals(2, backs)
        assertEquals(list.id, state.openListId)
        assertEquals(setOf("book"), state.bookSelection)
        composeRule.runOnIdle { leaving = false }
        back()
        assertEquals(null, state.bookSelection)
        assertEquals(2, backs)
    }

    private fun show() = composeRule.setContent {
        BackHandler(enabled = seriesOpen) { seriesOpen = false }
        CompositionLocalProvider(LocalAppGlassState provides rememberAppGlassState()) {
            TopLevelScreens(topLevel, PaddingValues(), { topLevel = it }) { shown ->
                Text(shown.name)
                BackHandler(enabled = shown == TopLevelDestination.Settings && pageOpen) { pageOpen = false }
            }
        }
    }

    private fun back() {
        composeRule.waitForIdle()
        composeRule.runOnUiThread { composeRule.activity.onBackPressedDispatcher.onBackPressed() }
        composeRule.waitForIdle()
    }
}
