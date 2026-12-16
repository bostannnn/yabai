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

    private val syncedAt = mutableStateOf<Long?>(null)
    private val mode = mutableStateOf(SourceStartMode.AddSource)

    private fun showForm(direct: Boolean = true) {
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
                    mode = mode.value, initialServer = source.takeIf { direct },
                    servers = listOf(SourceSettingsEntry(source, state.value, actions, lastSyncedAtEpochMillis = syncedAt.value)),
                    onImportFile = {}, onServerConnected = { events += "connected" },
                    onOpenLibrary = { events += "open" }, onClose = { events += "back" },
                )
            }
        }
    }

    @Test
    fun setupAndFirstSyncStates() {
        mode.value = SourceStartMode.FirstLaunch
        showForm(direct = false)
        rule.onNodeWithText("Not now").assertIsDisplayed()
        rule.onRoot().captureLoop("start")
        rule.runOnIdle { mode.value = SourceStartMode.AddSource }
        rule.onRoot().captureLoop("addsource")
        rule.onNodeWithText("Kavita").performClick()
        rule.runOnIdle { state.value = state.value.copy(isError = true, message = "Check your server address.") }
        rule.onNodeWithText("Try again").assertIsDisplayed()
        rule.onRoot().captureLoop("failed")
        rule.runOnIdle {
            state.value = state.value.copy(isError = false, message = null, password = "", hasStoredSession = true)
        }
        rule.onNodeWithText("Sync now").assertIsDisplayed()
        rule.onRoot().captureLoop("pending")
        rule.runOnIdle {
            state.value = state.value.copy(isConnecting = true, activeAction = ServerConnectionAction.Sync,
                syncProgressFraction = 0.5f, syncProgressLabel = "Syncing titles")
        }
        rule.onNodeWithText("Getting your library").assertIsDisplayed()
        rule.onRoot().captureLoop("first-sync")
        rule.runOnIdle {
            state.value = state.value.copy(isConnecting = false, activeAction = null)
            syncedAt.value = System.currentTimeMillis()
        }
        rule.onNodeWithText("Your library is here").assertIsDisplayed()
        rule.onRoot().captureLoop("connected")
    }

    @Test
    fun cancelAndBackEndSignInWithoutStartingSync() {
        showForm()
        rule.onRoot().captureLoop("connect")
        rule.onNodeWithText("Add backup URL").performClick()
        rule.onNodeWithText("Backup URL").assertIsDisplayed()
        rule.onNodeWithText("Connect").performScrollTo().performClick()
        rule.onRoot().captureLoop("connecting")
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
