package com.example.unifiedreader

import android.os.Build
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Assume.assumeTrue

internal fun ComposeTestRule.verifyTruncatedDownload(capture: (String) -> Unit) {
    capture("transfer-active")
    waitUntil(60_000) { onAllNodesWithText("Retry").fetchSemanticsNodes().isNotEmpty() }
    onNodeWithText("Connection interrupted").assertIsDisplayed()
    onNodeWithText("Read").assertDoesNotExist()
    onNodeWithText("Retry").assertIsEnabled().assertIsDisplayed()
    capture("transfer-broken")
}

/** The host stops the package between two independent instrumentation sessions. */
internal fun ComposeTestRule.openRestartedQueue(capture: (String) -> Unit) {
    val args = InstrumentationRegistry.getArguments()
    assumeTrue(args.getString("loopOffline") == "true" && args.getString("loopRestart") == "true")
    assumeTrue(Build.HARDWARE.startsWith("ranchu"))
    val context = InstrumentationRegistry.getInstrumentation().targetContext
    check(File(context.cacheDir, "server-resume-running.png").isFile)
    openDownloadsQueue(30_000)
    val retry = onAllNodesWithText("Retry")
    val read = onAllNodesWithText("Read")
    waitUntil(60_000) { retry.fetchSemanticsNodes().isNotEmpty() || read.fetchSemanticsNodes().isNotEmpty() }
    if (retry.fetchSemanticsNodes().isNotEmpty()) {
        onNodeWithText("Read").assertDoesNotExist()
        capture("resume-retry")
        onNodeWithText("Retry").assertIsEnabled().assertIsDisplayed().performClick()
    }
}

internal fun ComposeTestRule.verifyRecoveredChapter(
    prefix: String,
    capture: (String) -> Unit,
    fixture: (String) -> Unit,
) {
    waitUntil(60_000) { onAllNodesWithText("Read").fetchSemanticsNodes().isNotEmpty() }
    onNodeWithText("Retry").assertDoesNotExist()
    onNodeWithText("Read").assertIsEnabled().assertIsDisplayed()
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    val automation = instrumentation.uiAutomation
    automation.waitForIdle(500, 2_000)
    capture("$prefix-ready")

    // Fail every server request so page three must come from the downloaded archive.
    fixture("unreachable")
    onNodeWithText("Read").performClick()
    selectOfflinePageThree()
    automation.waitForIdle(1_000, 8_000)
    check(automation.rootInActiveWindow?.packageName?.toString() == instrumentation.targetContext.packageName) {
        "Dismiss the emulator's full-screen tutorial before recording the offline reader"
    }
    onNodeWithContentDescription("Pages").assertIsDisplayed()
    capture("$prefix-read")
}

private fun ComposeTestRule.selectOfflinePageThree() {
    // The loaded image identifies page three even when it shares a tile with page two.
    val strip = hasAnyAncestor(hasTestTag("comic-page-preview-strip"))
    val third = hasContentDescription(" page 3", substring = true) and strip and hasClickAction()
    waitUntil(30_000) {
        onAllNodes(third).fetchSemanticsNodes().isNotEmpty() &&
            onAllNodes(hasTestTag("reader-opening"), useUnmergedTree = true).fetchSemanticsNodes().isEmpty()
    }
    val label = if (onAllNodes(third and hasText("2–3")).fetchSemanticsNodes().isNotEmpty()) "2–3" else "3"
    val tile = onNode(third and hasText(label))
    tile.assertIsDisplayed().performClick()
    val position = "$label / 4"
    waitUntil(30_000) { onAllNodesWithText(position).fetchSemanticsNodes().isNotEmpty() }
    tile.assertIsSelected()
    onNodeWithText(position).assertIsDisplayed()
}
