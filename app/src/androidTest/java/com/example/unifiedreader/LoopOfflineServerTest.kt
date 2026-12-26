package com.example.unifiedreader

import android.os.Build
import android.graphics.Bitmap
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.performTextReplacement
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import androidx.lifecycle.ViewModelProvider
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/** Only for a fresh emulator install and the local kavita_fixture.py on the host. */
class LoopOfflineServerTest {
    @get:Rule val rule = createAndroidComposeRule<MainActivity>()

    // The runner passes another port when a second session's server holds this one.
    private val server = "http://10.0.2.2:" + (InstrumentationRegistry.getArguments().getString("loopPort") ?: "18786")

    private fun waitFor(label: String) {
        rule.waitUntil(60_000) {
            rule.onAllNodesWithText(label).fetchSemanticsNodes().isNotEmpty()
        }
    }

    private fun capture(scene: String) {
        rule.waitForIdle()
        // The destination may be mounted before the outgoing screen leaves the surface.
        // Wait for the settled window before using the platform screenshot API.
        if (scene in setOf("account", "credentials", "cache", "defaults", "end", "next-issue", "reopened", "chapters")) {
            android.os.SystemClock.sleep(650)
            rule.waitForIdle()
        }
        val test = InstrumentationRegistry.getInstrumentation()
        if (scene == "chapters") {
            test.uiAutomation.waitForIdle(500, 5_000)
            rule.onNodeWithText("Late crossing").assertIsDisplayed()
            check(test.uiAutomation.rootInActiveWindow?.packageName?.toString() == test.targetContext.packageName) {
                "The system is obscuring Contents"
            }
        }
        val frame = requireNotNull(test.uiAutomation.takeScreenshot())
        try {
            File(test.targetContext.cacheDir, "server-$scene.png").outputStream().use {
                check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
            }
        } finally {
            frame.recycle()
        }
    }

    private fun signIn() {
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        waitFor("Not now")
        capture("start")
        rule.onNode(hasText("Kavita") and hasText("Manga,", substring = true)).performClick()
        waitFor("Connect")
        val fields = rule.onAllNodes(hasSetTextAction())
        val address = server
        // Neither the primary nor backup server may point at a real account. Only a build with its own default
        // addresses opens with the backup one filled in.
        fields[0].performTextReplacement(address)
        if (fields.fetchSemanticsNodes().size == 4) fields[1].performTextReplacement("")
        fields[0].assertTextContains(address)
        check(fields.fetchSemanticsNodes().size == 3)
        capture("connect")
        fields[1].performTextReplacement("reader")
        fields[2].performTextReplacement("fixture")
        fields[0].assertTextContains(address)
        rule.onAllNodesWithText("Connect").onLast().assertIsEnabled().performScrollTo().performClick()
    }

    @Test
    fun retrySignInAndSync() {
        signIn()
        waitFor("Cancel")
        capture("signing-in")
        waitFor("Try again")
        capture("failed")
        rule.onAllNodesWithText("Try again").onLast().performScrollTo().performClick()
        waitFor("Getting your library")
        capture("connecting")
        waitFor("The library didn't sync")
        capture("syncfailed")
        rule.onAllNodesWithText("Try again").onLast().performScrollTo().performClick()
        waitFor("Your library is here")
        capture("connected")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        waitFor("Island Notes")
        capture("catalog")
        inspectEmptyStates()
        downloadAndRetry()
        inspectSeries()
        inspectAccount()
    }

    private fun fixture(mode: String) {
        val request = URL("$server/fixture/$mode").openConnection() as HttpURLConnection
        try {
            request.connectTimeout = 15_000
            request.readTimeout = 5_000
            request.requestMethod = "POST"
            check(request.responseCode == 200)
        } finally {
            request.disconnect()
        }
    }

    private fun back() {
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
    }

    @Test
    fun loadingGridPlacement() {
        signIn()
        waitFor("Open library")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        rule.verifyLoadingGrid(islandNotesCard(), ::capture) { fixture("ready") }
    }

    /** Run against a ready local catalog on a 360 × 640 dp emulator at 100% and 180% text. */
    @Test
    fun compactDownloadsAndActions() {
        signIn()
        waitFor("Open library")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        waitFor("Island Notes")
        rule.verifyBrowseFromSeries(islandNotesCard())
        rule.runOnIdle {
            val state = ViewModelProvider(rule.activity)[AppViewModel::class.java].uiState
            check(state.selectedSource == SourceType.KAVITA && !state.isSeriesBrowseActive)
        }
        capture("browse-library")
        rule.verifyCompactSheets(islandNotesCard(), ::capture)
    }

    @Test
    fun emptyAndRefresh() {
        signIn()
        waitFor("Open library")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        rule.waitUntil(10_000) { rule.onAllNodesWithText("Open library").fetchSemanticsNodes().isEmpty() }
        rule.waitUntil(8_000) {
            rule.onAllNodes(hasTestTag("library-grid-loading")).fetchSemanticsNodes().isNotEmpty()
        }
        capture("loading")
        waitFor("No books yet")
        waitFor("Sync now")
        capture("vacant")
        open("Settings")
        waitFor("Reading progress sync")
        rule.onNodeWithText("Reading progress sync").performScrollTo().performClick()
        waitFor("Everything is uploaded")
        capture("synced")
        back()
        open("Kavita")
        waitFor("Sync now")
        fixture("slow-no-art")
        rule.onNodeWithText("Sync now").performScrollTo().performClick()
        rule.waitUntil(10_000) { rule.onAllNodesWithText("Sync now").fetchSemanticsNodes().isEmpty() }
        waitFor("Syncing")
        capture("refresh")
        // A successful Settings sync opens the refreshed source.
        waitFor("Island Notes")
        open("Settings")
        if (rule.onAllNodesWithContentDescription("Edit account").fetchSemanticsNodes().isEmpty()) open("Kavita")
        waitFor("Sync now")
        rule.onNodeWithText("Cached covers").performScrollTo().performClick()
        open("Preload covers")
        // Each book has multiple variants. Offline emulator networking can serialize retries.
        rule.waitUntil(150_000) {
            rule.onAllNodesWithText("Retry failed covers").fetchSemanticsNodes().isNotEmpty()
        }
        capture("coverfail")
        back()
        fixture("ready")
        open("Lists")
        openServerLists()
    }

    private fun openServerLists() {
        val place = rule.onAllNodesWithText("Kavita ", substring = true)
        rule.waitUntil(20_000) { place.fetchSemanticsNodes().isNotEmpty() }
        capture("lists-home")
        place.onFirst().performClick()
        waitFor("Harbor crossing")
        capture("place-lists")
        open("Harbor crossing")
        waitFor("Edit")
        capture("serverlist")
        open("Back to lists")
        waitFor("Collections")
        open("Collections")
        open("Coastal paths")
        rule.waitUntil(10_000) {
            rule.onAllNodes(hasContentDescription("Back to lists")).fetchSemanticsNodes().isNotEmpty()
        }
        capture("shared")
    }

    @Test
    fun rejectedListWrite() {
        signIn()
        waitFor("Your library is here")
        open("Open library")
        waitFor("Island Notes")
        open("Lists")
        val place = rule.onAllNodesWithText("Kavita ", substring = true)
        rule.waitUntil(20_000) { place.fetchSemanticsNodes().isNotEmpty() }
        place.onFirst().performClick()
        open("Harbor crossing")
        open("Edit")
        waitFor("Done")
        rule.onAllNodes(hasSetTextAction()).onFirst().performTextReplacement("Return voyage")
        fixture("write-failed")
        open("Done")
        val toast = hasText("nothing changed", substring = true) or hasText("didn't save", substring = true)
        val draft = hasSetTextAction() and hasText("Return voyage")
        rule.waitUntil(12_000) {
            rule.onAllNodesWithText("Saving changes…").fetchSemanticsNodes().isEmpty() &&
                rule.onAllNodes(draft).fetchSemanticsNodes().isNotEmpty() &&
                rule.onAllNodes(toast).fetchSemanticsNodes().size == 1
        }
        // UiAutomation may still see the previous surface after Compose has gone idle.
        rule.waitForIdle()
        android.os.SystemClock.sleep(450)
        rule.onNode(draft).assertIsDisplayed()
        val failure = rule.onNode(toast).assertIsDisplayed().fetchSemanticsNode().boundsInRoot
        val done = rule.onNodeWithText("Done").assertIsDisplayed().assertIsEnabled().fetchSemanticsNode().boundsInRoot
        check(failure.bottom <= done.top) { "Save failure obscures the retry action" }
        capture("shelferror")
        waitFor("Return voyage")
    }

    @Test
    fun disconnected() {
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        open("Not now")
        rule.waitForIdle()
        // Recreate a restored route without credentials. A fresh source picker hides unconfigured servers.
        rule.runOnIdle {
            ViewModelProvider(rule.activity)[AppViewModel::class.java].openLibrarySource(SourceType.KAVITA)
        }
        waitFor("Kavita isn't connected")
        capture("disconnected")
        open("Connect")
        waitFor("Connect")
    }

    @Test
    fun firstSyncInterrupted() {
        signIn()
        waitFor("The library didn't sync")
        open("Open library")
        waitFor("Can't reach Kavita")
        capture("unreachable")
        open("Settings")
        open("Kavita")
        waitFor("Cached covers")
        rule.openAccount()
        val password = rule.onAllNodes(hasSetTextAction()).onLast()
        password.performTextReplacement("fixture")
        password.performTextReplacement("")
        // The system's back would only put the keyboard away.
        rule.onNodeWithContentDescription("Back").performClick()
        waitFor("Cached covers")
        rule.openLibraryTab()
        open("Kavita")
        waitFor("Source order")
        // The modal drawer also contains this label behind the source picker.
        rule.onAllNodesWithText("Add a server").onLast().assertIsDisplayed().performClick()
        waitFor("Files on this device")
        capture("resume-choices")
        open("Finish first sync")
        waitFor("Your first sync")
        capture("pending")
        open("Edit details")
        rule.waitUntil(12_000) { rule.onAllNodes(hasSetTextAction()).fetchSemanticsNodes().size >= 3 }
        capture("pending-edit")
        open("Cancel")
        waitFor("Your first sync")
        fixture("ready")
        open("Sync now")
        waitFor("Your library is here")
    }

    private fun inspectEmptyStates() {
        open("Journal")
        waitFor("Your first page awaits")
        capture("newlog")
        open("Open library")
        waitFor("Island Notes")
        open("Downloads")
        waitFor("Nothing in the queue")
        capture("clear")
        open("Browse library")
        rule.waitUntil(10_000) { rule.onAllNodesWithText("Browse library").fetchSemanticsNodes().isEmpty() }
    }

    @Test
    fun emptyArchive() {
        signIn()
        waitFor("Your library is here")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        waitFor("Island Notes")
        fixture("no-pages")
        enqueueIslandNotes()
        waitFor("Read")
        capture("archived")
        open("Read")
        waitFor("No readable pages")
        capture("nopages")
        fixture("ready")
        open("Download again")
        rule.waitUntil(20_000) { rule.onAllNodesWithText("No readable pages").fetchSemanticsNodes().isEmpty() }
    }

    @Test
    fun remoteReaderFailures() {
        signIn()
        waitFor("Your library is here")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        waitFor("Island Notes")
        remoteBookFailure("Island Notes", "expired", "Sign in again", "signedout")
        remoteBookFailure("Small Craft", "unreachable", "Server unavailable", "timeout")
    }

    private fun remoteBookFailure(title: String, mode: String, heading: String, scene: String) {
        fixture(mode)
        // On a phone the second row's titles lie under the bottom bar, and a tap would land on the bar.
        rule.onNodeWithText(title).performScrollTo().performSemanticsAction(SemanticsActions.OnClick)
        waitFor(heading)
        capture(scene)
        fixture("ready")
        if (scene == "timeout") {
            open("Try again")
            rule.waitUntil(30_000) {
                rule.onAllNodes(hasTestTag("epub-reader-viewport"), useUnmergedTree = true)
                    .fetchSemanticsNodes().isNotEmpty()
            }
            rule.waitUntil(30_000) {
                rule.onAllNodes(hasTestTag("reader-opening"), useUnmergedTree = true)
                    .fetchSemanticsNodes().isEmpty()
            }
            check(rule.onAllNodes(hasTestTag("reader-error"), useUnmergedTree = true).fetchSemanticsNodes().isEmpty())
            capture("reopened")
            rule.onNodeWithContentDescription("Table of contents").performClick()
            waitFor("Contents")
            waitFor("Chapter 1 of 2")
            waitFor("Late crossing")
            capture("chapters")
        } else {
            open("Reconnect")
            rule.waitUntil(12_000) { rule.onAllNodes(hasSetTextAction()).fetchSemanticsNodes().size >= 3 }
            check(rule.onAllNodesWithText("Your library is here").fetchSemanticsNodes().isEmpty())
            waitFor(HTTP_WARNING_MESSAGE)
            capture("reader-reconnect")
            back()
            waitFor("Island Notes")
        }
    }

    @Test
    fun pendingProgress() {
        signIn()
        waitFor("Your library is here")
        open("Open library")
        waitFor("Island Notes")
        showBookPage(hasTestTag("library-grid-card-kavita:item:21"))
        fixture("unreachable")
        open("Mark finished")
        open("Close book page")
        open("Settings")
        waitFor("Reading progress sync")
        rule.onNodeWithText("Reading progress sync").performScrollTo().performClick()
        waitFor("Retry now")
        waitFor("1 pending")
        waitForProgressNotices()
        capture("sync")
        inspectUnratedBook()
    }

    private fun inspectUnratedBook() {
        open("Journal")
        open("Year")
        val finished = hasContentDescription("See all Finished")
        val activity = rule.onAllNodes(hasScrollToIndexAction())
        rule.waitUntil(20_000) { activity.fetchSemanticsNodes().isNotEmpty() }
        activity.onFirst().performScrollToNode(finished)
        rule.onNode(finished).performClick()
        open("Waiting for a rating")
        val row = hasText("Island Notes") and hasAnyAncestor(isDialog())
        rule.waitUntil(12_000) { rule.onAllNodes(row).fetchSemanticsNodes().size == 1 }
        rule.onNodeWithText("Waiting for a rating").assertIsSelected()
        rule.onNode(hasText("Rate") and hasAnyAncestor(isDialog())).assertIsDisplayed()
        waitForProgressNotices()
        capture("unrated")
        rule.onNode(row).performClick()
        waitFor("Your rating")
    }

    private fun waitForProgressNotices() {
        val toast = hasText("Marked as finished") or hasText("send your progress", substring = true) or hasText("Retry")
        val notices = rule.onAllNodes(toast)
        var clearSince = android.os.SystemClock.elapsedRealtime()
        rule.waitUntil(30_000) {
            if (notices.fetchSemanticsNodes().isNotEmpty()) clearSince = android.os.SystemClock.elapsedRealtime()
            android.os.SystemClock.elapsedRealtime() - clearSince >= 600
        }
        rule.waitForIdle()
    }

    @Test
    fun interruptedTransfer() {
        startIslandNotesTransfer("partial")
        rule.verifyTruncatedDownload(::capture)
        fixture("ready")
        open("Retry")
        rule.verifyRecoveredChapter("transfer", ::capture, ::fixture)
    }

    private fun startIslandNotesTransfer(mode: String) {
        signIn()
        waitFor("Your library is here")
        open("Open library")
        waitFor("Island Notes")
        fixture(mode)
        enqueueIslandNotes()
        waitFor("Downloading")
        InstrumentationRegistry.getInstrumentation().uiAutomation.waitForIdle(500, 2_000)
    }

    @Test
    fun beginTransferRestart() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopRestart") == "true")
        startIslandNotesTransfer("hold-transfer")
        // The fixture holds 8 KiB. A throttled stream may last report the
        // first 4 KiB chunk. The host checks the prefix and final archive.
        val partial = hasText("31%") or hasText("62%")
        rule.waitUntil(20_000) { rule.onAllNodes(partial).fetchSemanticsNodes().isNotEmpty() }
        rule.onNode(partial).assertIsDisplayed()
        rule.onNodeWithText("Read").assertDoesNotExist()
        capture("resume-running")
    }

    @Test
    fun finishTransferRestart() {
        rule.openRestartedQueue(::capture)
        rule.verifyRecoveredChapter("resume", ::capture, ::fixture)
    }

    @Test
    fun offlineQueueAndRetry() {
        signIn()
        waitFor("Your library is here")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        waitFor("Island Notes")
        open("Settings")
        open("Kavita")
        waitFor("Sync now")
        fixture("unreachable")
        rule.onNodeWithText("Sync now").performScrollTo().performClick()
        capture("connection-result")
        waitFor("Sync now")
        rule.openLibraryTab()
        val retry = hasContentDescription("Kavita connection is offline", substring = true)
        rule.waitUntil(20_000) { rule.onAllNodes(retry).fetchSemanticsNodes().isNotEmpty() }
        capture("offline")
        enqueueIslandNotes()
        val waiting = hasText("Waiting for Kavita") and hasAnyAncestor(hasScrollToIndexAction())
        rule.waitUntil(12_000) { rule.onAllNodes(waiting).fetchSemanticsNodes().isNotEmpty() }
        capture("waiting")
        back()
        rule.waitUntil(10_000) { rule.onAllNodesWithText("Waiting for Kavita").fetchSemanticsNodes().isEmpty() }
        fixture("checking")
        rule.onNode(retry).performClick()
        val checking = hasContentDescription("Kavita connection is checking")
        rule.waitUntil(10_000) { rule.onAllNodes(checking).fetchSemanticsNodes().isNotEmpty() }
        capture("checking")
        fixture("ready")
        rule.waitUntil(30_000) { rule.onAllNodes(checking).fetchSemanticsNodes().isEmpty() }
        check(rule.onAllNodes(retry).fetchSemanticsNodes().isEmpty())
        capture("restored")
    }

    @Test
    fun stopping() {
        signIn()
        waitFor("Your library is here")
        rule.onNodeWithText("Open library").performScrollTo().performClick()
        waitFor("Island Notes")
        fixture("paused")
        val pending = java.util.concurrent.CompletableFuture<Unit>()
        try {
            enqueueIslandNotes()
            waitFor("Downloading")
            check(LoopDownloadScheduler.holdStop.compareAndSet(null) { cancel ->
                pending.thenRun { cancel() }
            })
            rule.onNodeWithContentDescription("Stop").performClick()
            waitFor("Stopping after this file")
            check(rule.onAllNodes(hasContentDescription("Stop")).fetchSemanticsNodes().isEmpty())
            capture("stopping")
        } finally {
            LoopDownloadScheduler.holdStop.set(null)
            pending.complete(Unit)
            fixture("ready")
        }
        waitFor("Retry")
    }

    private fun islandNotesCard() = SemanticsMatcher("Library grid card") {
        it.config.getOrNull(SemanticsProperties.TestTag)?.startsWith("library-grid-card-") == true
    } and hasAnyDescendant(hasText("Island Notes"))

    private fun enqueueIslandNotes() {
        val gridCell = islandNotesCard()
        val item = hasContentDescription("More actions") and hasAnyAncestor(gridCell)
        rule.onNode(item, useUnmergedTree = true).performTouchInput { longClick() }
        waitFor("Download")
        rule.onNodeWithText("Download").performClick()
        val downloads = rule.onAllNodes(hasContentDescription("Downloads", substring = true))
        rule.waitUntil(15_000) { downloads.fetchSemanticsNodes().isNotEmpty() }
        downloads.onFirst().performClick()
    }

    private fun downloadAndRetry() {
        enqueueIslandNotes()
        rule.waitUntil(20_000) {
            rule.onAllNodes(hasContentDescription("Stop")).fetchSemanticsNodes().isNotEmpty()
        }
        rule.waitUntil(15_000) {
            rule.onAllNodesWithText("In queue").fetchSemanticsNodes().isEmpty()
        }
        capture("downloads")
        rule.onNodeWithContentDescription("Stop").performClick()
        waitFor("Retry")
        capture("canceled")
        rule.onNodeWithText("Retry").performClick()
        waitFor("Read")
        capture("downloaded")
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
    }

    @Test
    fun readingDefaults() {
        signIn()
        waitFor("Your library is here")
        open("Open library")
        waitFor("Island Notes")
        inspectAccount()
    }

    private fun inspectAccount() {
        open("Settings")
        open("Kavita")
        waitFor("Cached covers")
        capture("account")
        rule.openAccount()
        capture("credentials")
        back()
        waitFor("Cached covers")
        rule.onNodeWithText("Cached covers").performScrollTo().performClick()
        waitFor("Remove cached covers")
        capture("cache")
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        waitFor("Reading defaults")
        rule.onNodeWithText("Reading defaults").performScrollTo().performClick()
        waitFor("Local Test")
        rule.onAllNodesWithText("Local Test").onFirst().performScrollTo()
        rule.onAllNodesWithText("Paged").onFirst().performScrollTo()
        capture("defaults")
        back()
    }

    @Test
    fun seriesCompletion() {
        signIn()
        waitFor("Your library is here")
        open("Open library")
        waitFor("Island Notes")
        inspectSeries(leaveFirstIssueOpen = true)
        open("Start reading")
        val strip = hasAnyAncestor(hasTestTag("comic-page-preview-strip"))
        val fourth = hasContentDescription(" page 4", substring = true) and strip and hasClickAction()
        rule.waitUntil(30_000) { rule.onAllNodes(fourth).fetchSemanticsNodes().isNotEmpty() }
        InstrumentationRegistry.getInstrumentation().uiAutomation.waitForIdle(500, 5_000)
        rule.onNode(fourth).performClick()
        turnPastLastComicPage(rule, "4 / 4")
        waitFor("Your rating")
        waitFor("Review")
        rule.onNode(hasSetTextAction()).assertIsDisplayed()
        waitFor("Connected services can sync reviews.")
        waitFor("Read next")
        rule.onNodeWithText("Up next in Tidal Atlas").assertIsDisplayed()
        rule.onNodeWithText("Headlands").assertIsDisplayed()
        capture("end")
        open("Read next")
        // The dismissed sheet briefly uncovers issue 1's preview strip before the new reader mounts.
        waitFor("Tidal Atlas #2")
        rule.waitUntil(30_000) {
            rule.onAllNodesWithText("Read next").fetchSemanticsNodes().isEmpty() &&
                rule.onAllNodes(hasTestTag("reader-opening"), useUnmergedTree = true).fetchSemanticsNodes().isEmpty() &&
                rule.onAllNodes(fourth).fetchSemanticsNodes().isNotEmpty()
        }
        rule.onNodeWithText("Headlands").assertIsDisplayed()
        rule.onNodeWithText("Arrival").assertDoesNotExist()
        capture("next-issue")
    }

    private fun inspectSeries(leaveFirstIssueOpen: Boolean = false) {
        // This series sorts past the first viewport on the compact emulator.
        val grid = rule.onAllNodes(hasScrollToIndexAction()).onFirst()
        grid.performScrollToNode(hasText("Tidal Atlas"))
        val series = SemanticsMatcher("Tidal Atlas grid card") {
            it.config.getOrNull(SemanticsProperties.TestTag)?.startsWith("library-grid-card-") == true
        } and hasAnyDescendant(hasText("Tidal Atlas"))
        val issue = hasTestTag("library-grid-card-kavita:item:11")
        showBookPage(series)
        waitFor("Show issues")
        capture("series-empty")
        open("Show issues")
        rule.waitUntil(20_000) {
            rule.onAllNodes(issue, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
        }
        capture("issues")
        showBookPage(issue)
        waitFor("Start reading")
        capture("unread")
        open("Download")
        rule.waitUntil(30_000) {
            rule.onAllNodesWithText("On device", substring = true).fetchSemanticsNodes().isNotEmpty()
        }
        rule.waitUntil(10_000) {
            rule.onAllNodesWithText("Downloading", substring = true).fetchSemanticsNodes().isEmpty()
        }
        capture("comic")
        if (leaveFirstIssueOpen) return
        open("Close book page")
        rule.waitUntil(10_000) { rule.onAllNodesWithText("Start reading").fetchSemanticsNodes().isEmpty() }
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        grid.performScrollToNode(hasText("Tidal Atlas"))
        showBookPage(series)
        waitFor("1 of 3 issues on device")
        capture("series")
        open("Close book page")
        rule.waitUntil(10_000) { rule.onAllNodesWithText("Show issues").fetchSemanticsNodes().isEmpty() }
    }

    private fun showBookPage(card: SemanticsMatcher) {
        val actions = hasContentDescription("More actions") and hasAnyAncestor(card)
        rule.onNode(actions, useUnmergedTree = true).performScrollTo().performSemanticsAction(SemanticsActions.OnLongClick)
        open("Book details")
        waitFor("About")
    }

    private fun open(label: String) {
        val buttons = rule.onAllNodes(hasText(label) or hasContentDescription(label))
        rule.waitUntil(20_000) { buttons.fetchSemanticsNodes().isNotEmpty() }
        buttons.onFirst().performClick()
    }
}

private fun ComposeTestRule.openAccount() {
    onNodeWithContentDescription("Edit account").performScrollTo().performClick()
    // The button says Reconnect, or Try again after a failure.
    onNodeWithText("Server URL").assertExists()
}

/** A server's page has a Library heading too, and the tabs come back only when the keyboard has gone. */
private fun ComposeTestRule.openLibraryTab() {
    val tab = (hasText("Library") or hasContentDescription("Library")) and hasClickAction()
    waitUntil(10_000) { onAllNodes(tab).fetchSemanticsNodes().isNotEmpty() }
    onNode(tab).performClick()
}
