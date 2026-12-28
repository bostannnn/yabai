package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderChrome
import com.example.unifiedreader.feature.reader.core.ReaderDownloadAgain
import com.example.unifiedreader.feature.reader.core.ReaderHost
import com.example.unifiedreader.feature.reader.core.ReaderNavigationActions
import com.example.unifiedreader.feature.reader.core.ReaderOpenFailure
import com.example.unifiedreader.feature.reader.core.ReaderOpenStatus
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import com.example.unifiedreader.feature.reader.core.ReportReaderOpening
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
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
import com.example.unifiedreader.feature.reader.core.ReaderDockSeek
import com.example.unifiedreader.feature.reader.core.ReaderHeader
import com.example.unifiedreader.feature.reader.core.ReaderLoopDock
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
        openRow("Theme")
        rule.onNodeWithText("Follow device appearance").assertIsDisplayed()
        rule.onAllNodesWithText("Graphite").onLast().assertIsDisplayed()
        rule.onRoot().captureLoop("specimens")
        rule.runOnIdle { page.value = null }
        openRow("Reading progress sync")
        rule.onNodeWithText("Retry now").assertIsDisplayed()
        rule.onRoot().captureLoop("sync7")
        rule.onNodeWithText("Retry now").performClick()
        rule.runOnIdle {
            assertEquals(1, attempts)
            page.value = null
        }
        openRow("Filter chips")
        openRow("Kavita")
        val panels = defaultVisibleLibraryFilterPanels(SourceType.KAVITA)
        rule.onRoot().captureLoop("filters7")
        rule.onNodeWithContentDescription("Move ${panels.first().label}").performClick()
        rule.onNodeWithText("Move down").performClick()
        rule.runOnIdle {
            val expected = listOf(panels[1], panels.first()) + panels.drop(2)
            assertEquals(mapOf(SourceType.KAVITA to expected), filters.value)
        }
    }

    /** A wide window shows the hub beside the page, and both say the page's name. */
    private fun openRow(label: String) {
        rule.onNode(hasText(label) and hasClickAction()).performScrollTo().performClick()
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
                    queuedFiles = mapOf("Acacia" to setOf("Acacia-0")),
                )
            }
        }
        rule.onNodeWithContentDescription("Stop").assertIsDisplayed()
        rule.onNodeWithText("1 of 3 files").assertIsDisplayed()
        rule.onNodeWithText("33%").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("downloads")
        rule.onNodeWithContentDescription("Stop").performClick()
        val retry = rule.onNodeWithText("Retry").performScrollTo()
        // Measure the title itself. A clickable row merges its children into the full row bounds.
        val title = rule.onNodeWithText("Golden Leaves", useUnmergedTree = true)
            .assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val button = retry.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        assertTrue("Retry $button must follow title $title", button.left >= title.right)
        retry.performClick()
        rule.onNodeWithText("Clear history").performScrollTo().performClick()
        rule.runOnIdle { assertEquals(listOf("cancel Sunrise", "retry Golden Leaves", "clear"), events) }
    }

    @Test
    fun longQueueScrollsToItsEnd() {
        val entries = List(24) { number ->
            val status = when {
                number == 0 -> DownloadEntryStatus.Running
                number < 10 -> DownloadEntryStatus.PausedConnectivity
                number < 13 -> DownloadEntryStatus.Failed
                else -> DownloadEntryStatus.Completed
            }
            entry("The lighthouse keeper's daughter, volume ${number + 1}", status, if (number == 0) 12 else 1)
        }
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                DownloadsSheet(
                    DownloadEntriesSnapshot(entries), itemResolver = { null }, coverImageUrlProvider = { _, _ -> null },
                    queuedFiles = entries.associate { it.id to it.completedItemIds },
                    onCoverVisible = { _, _ -> }, onDismiss = {}, onCancel = {}, onRemove = {}, onRetry = {},
                    onClearCompleted = {}, onReadEntry = {}, onOpenBookPage = { _, _ -> },
                )
            }
        }
        rule.onNodeWithContentDescription("Stop").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("long-queue")
        rule.onNode(hasScrollToNodeAction()).performScrollToNode(hasText("Clear history"))
        rule.onNodeWithText("Clear history").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("long-queue-end")
    }

    @Test
    fun emptyQueueListsRetainedCopiesAndOpensTheBook() {
        val books = listOf("Moonrise", "Nightfall", "Northern Lights").map { title ->
            ReadableItem(title, SourceType.KAVITA, "books", title = title, format = FormatType.EPUB)
        }
        val events = mutableListOf<String>()
        val snapshot = mutableStateOf(DownloadEntriesSnapshot(listOf(entry("Moonrise", DownloadEntryStatus.Completed))))
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                DownloadsSheet(
                    snapshot.value, queuedFiles = mapOf("Moonrise" to setOf("Moonrise-0")),
                    itemResolver = { null }, coverImageUrlProvider = { _, _ -> null },
                    onCoverVisible = { _, _ -> }, onDismiss = {}, onCancel = {}, onRemove = {}, onRetry = {},
                    onClearCompleted = { snapshot.value = DownloadEntriesSnapshot(emptyList()) }, onReadEntry = {},
                    onOpenBookPage = { id, _ -> events += id }, downloadedItems = books, onBrowseLibrary = {},
                )
            }
        }
        rule.onNodeWithText("Clear history").performClick()
        rule.onNodeWithText("Nothing in the queue").assertIsDisplayed()
        rule.onNodeWithText("Browse library").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("clear")
        rule.onNodeWithText("Show downloaded books").performClick()
        rule.onNodeWithText("Moonrise").performScrollTo().assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("clear-offline")
        rule.onNodeWithText("Moonrise").performClick()
        rule.waitForIdle()
        rule.runOnIdle { assertEquals(listOf("Moonrise"), events) }
    }

    @Test
    fun transferStatesExposeTheRemainingActions() {
        val current = mutableStateOf(DownloadEntryStatus.PausedConnectivity)
        val removed = mutableStateOf(false)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val status = current.value
                val count = if (status == DownloadEntryStatus.Canceling || status == DownloadEntryStatus.Canceled) 3 else 1
                val snapshot = androidx.compose.runtime.remember(status) {
                    DownloadEntriesSnapshot(listOf(entry("Moonrise", status, count)))
                }
                DownloadsSheet(
                    snapshot, queuedFiles = mapOf("Moonrise" to if (removed.value) emptySet() else setOf("Moonrise-0")),
                    // The catalog misses the stored book, then still lists it after deletion.
                    downloadedItems = if (removed.value) {
                        listOf(ReadableItem("Moonrise-0", SourceType.KAVITA, "books", title = "Moonrise", format = FormatType.EPUB))
                    } else {
                        emptyList()
                    },
                    itemResolver = { null }, coverImageUrlProvider = { _, _ -> null },
                    onCoverVisible = { _, _ -> }, onDismiss = {}, onCancel = {}, onRemove = {}, onRetry = {},
                    onClearCompleted = {}, onReadEntry = {}, onOpenBookPage = { _, _ -> },
                )
            }
        }
        rule.onNodeWithText("Waiting for Kavita").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("waiting")
        rule.runOnIdle { current.value = DownloadEntryStatus.Canceling }
        rule.onNodeWithText("Stopping after this file").assertIsDisplayed()
        rule.onNodeWithContentDescription("Stop").assertDoesNotExist()
        rule.onNode(isDialog()).captureLoop("stopping")
        rule.runOnIdle { current.value = DownloadEntryStatus.Canceled }
        rule.onNodeWithText("Retry").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("canceled")
        rule.runOnIdle { current.value = DownloadEntryStatus.Completed }
        rule.onNodeWithText("Retry").assertDoesNotExist()
        rule.onNodeWithText("Read").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("downloaded")
        rule.runOnIdle { removed.value = true }
        rule.onNodeWithText("Removed from device", substring = true).assertIsDisplayed()
        rule.onNodeWithText("Read").assertDoesNotExist()
        rule.onNodeWithText("Available offline", substring = true).assertDoesNotExist()
        rule.onNodeWithText("Clear history").assertIsDisplayed()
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
    fun missingLocalCopyOffersThePickerAfterClosingTheReader() {
        val events = mutableListOf<String>()
        val item = ReadableItem(
            id = "missing", sourceType = SourceType.LOCAL, libraryId = "test", remoteId = null,
            title = "Field Notes", format = FormatType.PDF,
        )
        val factory = object : ReaderScreenFactory {
            override val chrome = ReaderChrome.Immersive
            override fun supports(item: ReadableItem) = true

            @Composable
            override fun Content(item: ReadableItem, onBack: () -> Unit, navigationActions: ReaderNavigationActions) {
                ReportReaderOpening(ReaderOpenStatus.Failed(ReaderOpenFailure.LocalFileGone))
            }
        }
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                ReaderHost(
                    item, listOf(factory), onBack = { events += "close" },
                    navigationActions = ReaderNavigationActions(onChooseFile = { events += "pick" }),
                )
            }
        }
        rule.onNodeWithText("Import again").assertIsDisplayed()
        rule.onRoot().captureLoop("missing-copy")
        rule.onNodeWithText("Import again").performClick()
        rule.runOnIdle { assertEquals(listOf("close", "pick"), events) }
    }

    @Test
    fun readerFailuresOfferSourceSpecificActions() {
        val fixtures = listOf(
            FailureScene("locked", SourceType.LOCAL, FormatType.PDF, ReaderOpenFailure.PdfUnreadable),
            FailureScene("nopages", SourceType.LOCAL, FormatType.CBZ, ReaderOpenFailure.NoComicPages),
            FailureScene("signedout", SourceType.GRIMMORY, FormatType.EPUB, ReaderOpenFailure.ServerNotConnected(SourceType.GRIMMORY)),
            FailureScene("timeout", SourceType.KAVITA, FormatType.EPUB, ReaderOpenFailure.ServerUnreachable(SourceType.KAVITA)),
            FailureScene("broken", SourceType.KAVITA, FormatType.EPUB, ReaderOpenFailure.DownloadGone),
        )
        val scene = mutableStateOf(fixtures.first())
        val factory = object : ReaderScreenFactory {
            override val chrome = ReaderChrome.Immersive
            override fun supports(item: ReadableItem) = true

            @Composable
            override fun Content(item: ReadableItem, onBack: () -> Unit, navigationActions: ReaderNavigationActions) {
                ReportReaderOpening(ReaderOpenStatus.Failed(scene.value.failure), retry = {})
            }
        }
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val current = scene.value
                ReaderHost(
                    item = ReadableItem(
                        id = current.name, sourceType = current.source, libraryId = "test", remoteId = null,
                        title = "Field Notes", format = current.format,
                    ),
                    factories = listOf(factory), onBack = {},
                    navigationActions = ReaderNavigationActions(onChooseFile = {}, onReconnect = {}),
                    downloadAgain = ReaderDownloadAgain(isDownloaded = { current.name == "broken" }, start = { false }),
                )
            }
        }
        fixtures.forEach { fixture ->
            rule.runOnIdle { scene.value = fixture }
            val action = when {
                fixture.source == SourceType.LOCAL -> "Choose another file"
                fixture.name == "broken" -> "Download again"
                fixture.name == "signedout" -> "Reconnect"
                else -> "Try again"
            }
            rule.onNodeWithText(action).assertIsDisplayed()
            if (fixture.source != SourceType.LOCAL) rule.onNodeWithText("Choose another file").assertDoesNotExist()
            rule.onRoot().captureLoop("reader-${fixture.name}")
        }
    }

    private data class FailureScene(
        val name: String,
        val source: SourceType,
        val format: FormatType,
        val failure: ReaderOpenFailure,
    )

    @Test
    fun tapsMirrorForRightToLeftBooks() {
        val positions = mutableListOf<Float>()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                Column(Modifier.background(LocalLoopColors.current.background).padding(16.dp)) {
                    ReaderHeader("A Summer Atlas", "Mira Kalden", onBack = {}) {}
                    listOf(false, true).forEach { rightToLeft ->
                        ReaderLoopDock(modifier = Modifier.padding(top = 16.dp)) {
                            ReaderDockSeek("36%", "12 / 34", 0.36f, rightToLeft, onPreview = {}, onSeek = { positions += it })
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
        rule.onNodeWithText("What's new").assertIsDisplayed()
        rule.onNodeWithText("Yabai 1.2").assertIsDisplayed()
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
            AppUpdateFailure.DownloadFailed(512_000, 0) to "Download stopped",
            AppUpdateFailure.NotEnoughSpace(24_000_000, 10_000_000) to "Not enough space",
            AppUpdateFailure.DifferentKey to "Different signing key",
            AppUpdateFailure.NotNewer to "Version mismatch",
            AppUpdateFailure.NotThisApp to "Package mismatch",
            AppUpdateFailure.Damaged to "Download damaged",
            AppUpdateFailure.InstallCancelled to "Installation cancelled",
        ).forEach { (failure, title) ->
            rule.runOnIdle { state.value = state.value.copy(status = AppUpdateStatus.Failed(failure, release)) }
            rule.onNodeWithText(title).assertIsDisplayed()
        }
    }
}
