package com.example.unifiedreader

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.settings.CoverPreloadFailureUiItem
import com.example.unifiedreader.feature.settings.CoverPreloadUiState
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.RemoteSourceSettingsActions
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import com.example.unifiedreader.feature.settings.SettingsPage
import com.example.unifiedreader.feature.settings.SettingsScreen
import com.example.unifiedreader.feature.settings.SourceSettingsEntry
import com.example.unifiedreader.feature.settings.SyncSettingsUiState
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.feature.settings.direction.ReadingDirectionLibraryUiState
import com.example.unifiedreader.feature.settings.mode.ReaderModeLibraryUiState
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class LoopAccountReviewTest {
    @get:Rule val rule = createComposeRule()
    private val source = SourceType.KAVITA
    private val page = mutableStateOf<SettingsPage>(SettingsPage.Source(source))
    private var retries = 0
    private var cancellations = 0
    private var restores = 0
    private val connection = mutableStateOf(
        RemoteSourceConnectionUiState(
            source = source, username = "reader", baseUrl = "https://books.example.invalid",
            hasStoredSession = true, isSessionKnown = true,
        ),
    )
    private val actions = RemoteSourceSettingsActions(
        onDisplayNameChanged = {}, onBaseUrlChanged = {}, onBackupBaseUrlChanged = {}, onUsernameChanged = {},
        onPasswordChanged = {}, onConnect = {}, onSync = {}, onPreloadCovers = {}, onRetryFailedCovers = { retries++ },
        onCancelCoverPreload = { cancellations++ }, onClearCoverCache = {},
        onCancelConnect = { restores++ },
    )
    private fun mount() {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val entry = SourceSettingsEntry(
                    source, connection.value, actions, SourceConnectivityState.Online,
                    readingDirectionLibraries = listOf(
                        ReadingDirectionLibraryUiState("art", "Illustrated books", ComicReadingDirection.RTL),
                    ),
                    readerModeLibraries = listOf(ReaderModeLibraryUiState("art", "Illustrated books", ComicReaderMode.Paged)),
                )
                Surface(
                    Modifier.fillMaxSize(), color = LocalLoopColors.current.background, contentColor = LocalLoopColors.current.onBackground,
                ) {
                    Column {
                        AppPanelHeader(page.value.title, onBack = {}, prominent = true)
                        SettingsScreen(
                            page.value, { page.value = it ?: SettingsPage.Theme }, ThemeMode.Graphite, {}, listOf(entry),
                            listOf(source, SourceType.GRIMMORY, SourceType.LOCAL), {}, emptyMap(), { _, _ -> },
                            SyncSettingsUiState(),
                            {}, {}, { _, _ -> }, { _, _ -> }, "test",
                        )
                    }
                }
            }
        }
    }

    @Test fun coverProgressAndFailureRecovery() {
        mount()
        rule.onRoot().captureLoop("account")
        rule.runOnIdle {
            connection.value = connection.value.copy(coverPreload = CoverPreloadUiState(
                isRunning = true, progressFraction = 0.65f, progressLabel = "13 of 20 covers",
            ))
        }
        rule.onNodeWithText("Cached covers").performScrollTo().performClick()
        rule.onRoot().captureLoop("cache")
        rule.onNodeWithText("Cancel preload").performClick()
        rule.runOnIdle {
            assertEquals(1, cancellations)
            connection.value = connection.value.copy(coverPreload = CoverPreloadUiState(
                failedItems = listOf(
                    CoverPreloadFailureUiItem("Winter Birds", "Small", "Timed out"),
                    CoverPreloadFailureUiItem("Evening", "Large", "Unavailable"),
                ),
            ))
        }
        rule.onNodeWithText("Retry failed covers").assertIsDisplayed()
        rule.onNodeWithText("Remove cached covers").assertIsDisplayed()
        rule.onRoot().captureLoop("coverfail")
        rule.onNodeWithText("Retry failed covers").performClick()
        rule.runOnIdle { assertEquals(1, retries) }
    }

    @Test fun editAndRefresh() {
        mount()
        rule.onNodeWithContentDescription("Edit account").performClick()
        rule.onNodeWithText("Reconnect").performScrollTo().assertIsDisplayed()
        rule.onRoot().captureLoop("credentials")
        rule.runOnIdle { page.value = SettingsPage.Source(source) }
        rule.runOnIdle {
            assertEquals(1, restores)
            connection.value = connection.value.copy(isConnecting = true, activeAction = ServerConnectionAction.Sync,
                syncProgressFraction = 0.45f, syncProgressLabel = "Syncing titles")
        }
        rule.onNodeWithText("Syncing titles").performScrollTo().assertIsDisplayed()
        rule.onRoot().captureLoop("refresh")
        rule.onNodeWithText("Reading defaults").performScrollTo().performClick()
        rule.onNodeWithText("Illustrated books").performScrollTo().assertIsDisplayed()
        rule.onRoot().captureLoop("defaults")
    }

    @Test fun disconnectedAndSourceOrder() {
        connection.value = RemoteSourceConnectionUiState(source = source, isSessionKnown = true)
        mount()
        rule.onNodeWithText("Connect").assertIsNotEnabled()
        rule.onRoot().captureLoop("signIn")
        rule.runOnIdle { page.value = SettingsPage.DrawerOrder }
        rule.onRoot().captureLoop("source-order")
        rule.runOnIdle { page.value = SettingsPage.SyncStatus }
        rule.onNodeWithText("Everything is uploaded").assertIsDisplayed()
        rule.onRoot().captureLoop("synced")
    }
}
