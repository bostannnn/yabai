package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.defaultVisibleLibraryFilterPanels
import com.example.unifiedreader.feature.downloads.DownloadEntriesSnapshot
import com.example.unifiedreader.feature.downloads.DownloadEntry
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus
import com.example.unifiedreader.feature.downloads.DownloadsSheet
import com.example.unifiedreader.feature.downloads.QueuedDownloadItem
import com.example.unifiedreader.feature.reader.core.ReaderDock
import com.example.unifiedreader.feature.reader.core.ReaderTopBar
import com.example.unifiedreader.feature.reader.core.ReaderDockProgress
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.settings.SettingsPage
import com.example.unifiedreader.feature.settings.SettingsScreen
import com.example.unifiedreader.feature.settings.SyncSettingsItemRow
import com.example.unifiedreader.feature.settings.SyncSettingsSourceGroup
import com.example.unifiedreader.feature.settings.SyncSettingsUiState
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.feature.updates.AppRelease
import com.example.unifiedreader.feature.updates.AppReleaseApk
import com.example.unifiedreader.feature.updates.AppUpdateActions
import com.example.unifiedreader.feature.updates.AppUpdateDialog
import com.example.unifiedreader.feature.updates.AppUpdateDialogs
import com.example.unifiedreader.feature.updates.AppUpdateFailure
import com.example.unifiedreader.feature.updates.AppUpdateState
import com.example.unifiedreader.feature.updates.AppUpdateStatus
import com.example.unifiedreader.feature.updates.AppVersion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopRecoveryTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun retryUploadsAndMoveFiltersIndependently() {
        val page = mutableStateOf<SettingsPage?>(null)
        val filters = mutableStateOf(emptyMap<SourceType, List<LibraryFilterPanel>>())
        var attempts = 0
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background)) {
                    SettingsScreen(
                        page.value, onPageChanged = { page.value = it },
                        themeMode = ThemeMode.Graphite, onThemeModeSelected = {},
                        sources = emptyList(), sourceOrder = SourceType.entries, onSourceOrderChanged = {},
                        libraryFilterPanelsBySource = filters.value,
                        onLibraryFilterPanelsChanged = { source, order -> filters.value += source to order },
                        syncSettings = pendingUploads(), onRetrySync = { attempts++ },
                        onKeepUploadsOnDevice = { error("No missing books") },
                        onLibraryDirectionSelected = { _, _ -> }, onLibraryReaderModeSelected = { _, _ -> },
                        versionName = "Preview",
                    )
                }
            }
        }
        rule.onRoot().captureLoop("hub7")
        rule.onNodeWithText("Reading progress sync").performClick()
        rule.onNodeWithText("Retry now").assertIsDisplayed()
        rule.onRoot().captureLoop("sync7")
        rule.onNodeWithText("Retry now").performClick()
        rule.runOnIdle {
            assertEquals(1, attempts)
            page.value = null
        }
        rule.onNodeWithText("Filter chips").performClick()
        rule.onNodeWithText("Kavita").performClick()
        val panels = defaultVisibleLibraryFilterPanels(SourceType.KAVITA)
        rule.onRoot().captureLoop("filters7")
        rule.onNodeWithContentDescription("Move ${panels.first().label}").performClick()
        rule.onNodeWithText("Move down").performClick()
        rule.runOnIdle {
            val expected = listOf(panels[1], panels.first()) + panels.drop(2)
            assertEquals(mapOf(SourceType.KAVITA to expected), filters.value)
        }
    }

    private fun pendingUploads() = SyncSettingsUiState(
        pendingCount = 2, queuedCount = 1, failedCount = 1, lastAttemptLabel = "today at 09:14",
        sourceGroups = listOf(
            SyncSettingsSourceGroup(
                "Kavita", "Offline", queuedCount = 1, failedCount = 1, lastError = "The server stopped responding.",
                items = listOf(
                    SyncSettingsItemRow("Moonrise", artifactLabel = "Progress", stateLabel = "Queued"),
                    SyncSettingsItemRow("Golden Leaves", artifactLabel = "Journal", stateLabel = "Failed"),
                ),
            ),
        ),
    )

    @Test
    fun retryAndClearHistoryDoNotRemoveFiles() {
        val snapshot = DownloadEntriesSnapshot(
            listOf(
                entry("Sunrise", DownloadEntryStatus.Running, 3),
                entry("The Blue Room", DownloadEntryStatus.PausedConnectivity),
                entry("Golden Leaves", DownloadEntryStatus.Failed),
                entry("Acacia", DownloadEntryStatus.Completed),
            ),
        )
        val events = mutableListOf<String>()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                DownloadsSheet(
                    snapshot, itemResolver = { null }, coverImageUrlProvider = { _, _ -> null },
                    onCoverVisible = { _, _ -> }, onDismiss = {}, onCancel = { events += "cancel $it" },
                    onRemove = { events += "remove $it" }, onRetry = { events += "retry $it" },
                    onClearCompleted = { events += "clear" }, onReadEntry = {}, onOpenBookPage = { _, _ -> },
                )
            }
        }
        rule.onNodeWithText("Stop").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("downloads")
        rule.onNodeWithText("Stop").performClick()
        val retry = rule.onNodeWithText("Try again").performScrollTo()
        // Measure the title itself. A clickable row merges its children into the full row bounds.
        val title = rule.onNodeWithText("Golden Leaves", useUnmergedTree = true)
            .assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val button = retry.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue("Retry $button must follow title $title", button.left >= title.right)
        retry.performClick()
        rule.onNodeWithText("Clear history").performScrollTo().performClick()
        rule.runOnIdle { assertEquals(listOf("cancel Sunrise", "retry Golden Leaves", "clear"), events) }
    }

    private fun entry(title: String, status: DownloadEntryStatus, count: Int = 1): DownloadEntry {
        val now = System.currentTimeMillis()
        val items = List(count) { index ->
            QueuedDownloadItem("$title-$index", SourceType.KAVITA, "books", null, null, null, title, "EPUB", null)
        }
        return DownloadEntry(
            title, items.first().id, title, SourceType.KAVITA, items, items.map { it.id }.toSet(),
            if (count > 1 || status == DownloadEntryStatus.Completed) setOf(items.first().id) else emptySet(),
            status, currentItemTitle = title, errorMessage = "Connection interrupted",
            createdAtEpochMillis = now, updatedAtEpochMillis = now,
            completedAtEpochMillis = now.takeIf { status == DownloadEntryStatus.Completed },
        )
    }

    @Test
    fun tapsMirrorForRightToLeftBooks() {
        val positions = mutableListOf<Float>()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Column(Modifier.background(LocalLoopColors.current.background).padding(16.dp)) {
                    ReaderTopBar("A Summer Atlas", "Mira Kalden", onBack = {})
                    listOf(ComicReadingDirection.LTR, ComicReadingDirection.RTL).forEach { direction ->
                        ReaderDock(modifier = Modifier.padding(top = 16.dp)) {
                            ReaderDockProgress(0.36f, "36%", "12 / 34", direction, listOf(0.15f, 0.44f, 0.7f)) {
                                positions += it
                            }
                        }
                    }
                }
            }
        }
        rule.onRoot().captureLoop("reader7")
        val tracks = rule.onAllNodesWithContentDescription("Reading position")
        repeat(2) { tracks[it].performTouchInput { click(center.copy(x = width * 0.25f)) } }
        rule.runOnIdle { assertEquals(listOf(0.25f, 0.75f), positions) }
    }

    @Test
    fun updateDialogsHandleFailuresWithoutOpeningTheInstaller() {
        val release = AppRelease(
            AppVersion(listOf(1, 2)), "1.2", listOf("Reader adjustments"), "",
            AppReleaseApk("preview.apk", "", 24_000_000, null),
        )
        val state = mutableStateOf(AppUpdateState("1.1", dialog = AppUpdateDialog.WhatsNew, currentRelease = release))
        val actions = AppUpdateActions(
            onInstall = { error("Unexpected install") }, onOpenInstallSettings = { error("Unexpected settings") },
        )
        rule.setContent { UnifiedReaderTheme(ThemeMode.Graphite) { AppUpdateDialogs(state.value, actions) } }
        rule.onNodeWithText("What's new in 1.2").assertIsDisplayed()
        rule.runOnIdle { state.value = state.value.copy(dialog = AppUpdateDialog.InstallPermission) }
        rule.onNodeWithText("Not now").performClick()
        rule.runOnIdle {
            state.value = state.value.copy(
                dialog = AppUpdateDialog.Update, status = AppUpdateStatus.Downloading(release, 512_000, 0),
            )
        }
        rule.onNodeWithText("512 KB").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("update7")
        mapOf(
            AppUpdateFailure.DownloadFailed(512_000, 0) to "Couldn't download the update",
            AppUpdateFailure.NotEnoughSpace(24_000_000, 10_000_000) to "Not enough space",
            AppUpdateFailure.DifferentKey to "This copy can't update itself",
            AppUpdateFailure.NotNewer to "Not a newer version",
            AppUpdateFailure.NotThisApp to "This release isn't yabai",
            AppUpdateFailure.Damaged to "The download was damaged",
            AppUpdateFailure.InstallCancelled to "Update not installed",
        ).forEach { (failure, title) ->
            rule.runOnIdle { state.value = state.value.copy(status = AppUpdateStatus.Failed(failure, release)) }
            rule.onNodeWithText(title).assertIsDisplayed()
        }
    }
}
