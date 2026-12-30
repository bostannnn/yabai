package com.example.unifiedreader.feature.settings

import androidx.activity.ComponentActivity
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.BookCover
import com.example.unifiedreader.feature.library.BookCoverPolicy
import com.example.unifiedreader.feature.library.LocalBookCoverPolicy
import com.example.unifiedreader.feature.library.LocalLibraryCoverGeneration
import kotlinx.coroutines.flow.MutableStateFlow
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w400dp-h800dp")
class CoverCachePageTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    private val source = SourceType.KAVITA
    private val books = List(3) { ReadableItem("$it", source, "books", title = "Story $it", format = FormatType.EPUB) }
    private var generation by mutableLongStateOf(0L)
    private var open by mutableStateOf(true)
    private val files = MutableStateFlow(600)
    private val requests = mutableSetOf<String>()
    private val policy = BookCoverPolicy(
        lookup = { _, _ -> null },
        request = { item, _ -> requests += item.id },
        cachedFileCount = { files },
    )

    @Test
    fun removalDoesNotRefillTheCacheUntilPreloadOrReentry() {
        val entry = SourceSettingsEntry(
            source,
            RemoteSourceConnectionUiState(
                source, hasStoredSession = true,
                coverPreload = CoverPreloadUiState(result = CoverPreloadSummary(500, 500, 0)),
            ),
            actions(),
        )
        rule.setContent {
            CompositionLocalProvider(LocalBookCoverPolicy provides policy, LocalLibraryCoverGeneration provides generation) {
                if (open) CoverCachePage(entry, books, { item, modifier -> BookCover(item, modifier) }, 0.dp, 0.dp)
            }
        }
        rule.onNodeWithText("500 of 500").assertExists()
        rule.onNodeWithText("600 files on device, including originals and thumbnails.", substring = true).assertExists()
        rule.runOnIdle { assertEquals(books.size, requests.size) }
        clearAndCheck()
        rule.onNodeWithText("Preload covers").performClick()
        rule.runOnIdle { assertEquals(books.size, requests.size) }
        clearAndCheck()
        rule.runOnIdle { open = false }
        rule.runOnIdle { open = true }
        rule.runOnIdle { assertEquals(books.size, requests.size) }
    }

    private fun clearAndCheck() {
        rule.onNodeWithText("Remove cached covers").performClick()
        rule.runOnIdle { generation++ }
        rule.runOnIdle {
            assertEquals(0, files.value)
            assertEquals(emptySet<String>(), requests)
        }
    }

    private fun actions() = RemoteSourceSettingsActions(
        onDisplayNameChanged = {}, onBaseUrlChanged = {}, onBackupBaseUrlChanged = {},
        onUsernameChanged = {}, onPasswordChanged = {}, onConnect = {}, onSync = {},
        onPreloadCovers = {}, onRetryFailedCovers = {}, onCancelCoverPreload = {},
        onClearCoverCache = {
            requests.clear()
            files.value = 0
            generation++
        },
    )
}
