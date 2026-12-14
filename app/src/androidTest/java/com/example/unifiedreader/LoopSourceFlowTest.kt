package com.example.unifiedreader

import androidx.compose.foundation.layout.Row
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performSemanticsAction
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderDockProgress
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.RemoteSourceSettingsActions
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import com.example.unifiedreader.feature.settings.SourceSettingsEntry
import com.example.unifiedreader.feature.settings.SourceStartFlow
import com.example.unifiedreader.feature.settings.SourceStartMode
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopSourceFlowTest {
    @get:Rule val rule = createComposeRule()

    private val source = SourceType.KAVITA
    private val state = mutableStateOf(
        RemoteSourceConnectionUiState(
            source, baseUrl = "https://library.invalid", backupBaseUrl = "", username = "demo", password = "fixture",
        ),
    )
    private val events = mutableListOf<String>()

    private fun showForm() {
        val actions = RemoteSourceSettingsActions(
            onDisplayNameChanged = {}, onUsernameChanged = {}, onPasswordChanged = {},
            onBaseUrlChanged = {}, onBackupBaseUrlChanged = {},
            onPreloadCovers = {}, onRetryFailedCovers = {}, onCancelCoverPreload = {}, onClearCoverCache = {},
            onConnect = {
                events += "connect"
                state.value = state.value.copy(
                    activeAction = ServerConnectionAction.Connect, isConnecting = true, message = "Connecting to Kavita.",
                )
            },
            onCancelConnect = {
                events += "cancel"
                state.value = state.value.copy(activeAction = null, isConnecting = false, message = null)
            },
            onSync = { events += "sync" },
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                SourceStartFlow(
                    mode = SourceStartMode.AddSource, initialServer = source,
                    servers = listOf(SourceSettingsEntry(source, state.value, actions)),
                    onImportFile = {}, onServerConnected = { events += "connected" },
                    onOpenLibrary = { events += "open" }, onClose = { events += "back" },
                )
            }
        }
    }

    @Test
    fun cancelAndBackEndSignInWithoutStartingSync() {
        showForm()
        rule.onRoot().captureLoop("connect")
        rule.onNodeWithText("Add backup URL").performClick()
        rule.onNodeWithText("Backup URL").assertIsDisplayed()
        rule.onNodeWithText("Connect").performScrollTo().performClick()
        rule.onNodeWithText("Cancel").performScrollTo().performClick()
        rule.onNodeWithText("Connect").performScrollTo().performClick()
        rule.onNodeWithContentDescription("Back").performClick()
        rule.runOnIdle { assertEquals(listOf("connect", "cancel", "connect", "cancel", "back"), events) }
    }

    @Test
    fun failedInitialSyncRetriesWithoutAnotherAccount() {
        showForm()
        rule.onNodeWithText("Connect").performScrollTo().performClick()
        rule.runOnIdle {
            state.value = state.value.copy(hasStoredSession = true, activeAction = null, isConnecting = false, password = "")
        }
        rule.runOnIdle {
            state.value = state.value.copy(isError = true, message = "The server stopped responding.")
        }
        rule.onNodeWithText("Try again").assertIsDisplayed()
        rule.onRoot().captureLoop("syncfailed")
        rule.onNodeWithText("Try again").performClick()
        rule.onNodeWithText("Open library").performClick()
        rule.runOnIdle { assertEquals(listOf("connect", "connected", "sync", "sync", "open"), events) }
    }

    @Test
    fun adjustReadingPositionWithAccessibility() {
        var selected = 0f
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Row {
                    ReaderDockProgress(0.36f, "36%", "12 / 34", chapterMarks = listOf(0.15f, 0.44f, 0.7f)) { selected = it }
                }
            }
        }
        rule.onNodeWithContentDescription("Reading position").performSemanticsAction(SemanticsActions.SetProgress) { it(0.72f) }
        rule.runOnIdle { assertEquals(0.72f, selected) }
    }
}
