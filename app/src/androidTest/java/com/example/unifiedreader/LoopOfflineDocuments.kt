package com.example.unifiedreader

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.system.Os
import android.system.OsConstants
import android.view.KeyEvent
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File

/**
 * Supply the external picker result from the emulator's staged fixture directory. The installed
 * application still performs its own import validation, catalog update and reader launch.
 */
internal fun openOfflineDocument(compose: ComposeTestRule, fileName: String) {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    check(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
    check(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
    val directory = File(instrumentation.targetContext.filesDir, "loop-documents")
    val document = File(directory, fileName)
    check(document.canonicalFile.parentFile == directory.canonicalFile)
    check(document.isFile || OsConstants.S_ISFIFO(Os.stat(document.path).st_mode))
    // The first book opened on a fresh emulator is covered by the system's "Viewing full screen".
    instrumentation.uiAutomation.executeShellCommand("settings put secure immersive_mode_confirmations confirmed").close()
    fun click(vararg names: String) {
        val buttons = names.map { compose.onAllNodes((hasText(it) or hasContentDescription(it)) and hasClickAction()) }
        fun shown() = buttons.firstOrNull { it.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty() }
        compose.waitUntil(20_000) { shown() != null }
        checkNotNull(shown()).onFirst().performClick()
    }
    returnToCatalogIfReading(compose)
    val order = fileName.endsWith(".cbl")
    if (order) click("Lists") else click("Library", LocalOnTheRail)
    click(if (order) "New" else "More options")
    val filter = IntentFilter(Intent.ACTION_OPEN_DOCUMENT).apply {
        addCategory(Intent.CATEGORY_OPENABLE)
        addDataType("*/*")
    }
    val result = Instrumentation.ActivityResult(Activity.RESULT_OK, Intent().setData(Uri.fromFile(document)))
    val monitor = instrumentation.addMonitor(filter, result, true)
    try {
        click(if (order) "Import a reading order" else "Import a file")
        compose.waitUntil(12_000) { monitor.hits > 0 }
    } finally {
        instrumentation.removeMonitor(monitor)
    }
}

/** The landscape rail lists the sources themselves instead of a Library tab. */
private const val LocalOnTheRail = "Local"

/** A previous session may resume inside the reader, without a navigation bar. */
internal fun returnToCatalogIfReading(compose: ComposeTestRule) {
    val tab = (hasText("Library") or hasContentDescription("Library") or hasText(LocalOnTheRail)) and hasClickAction()
    val back = hasContentDescription("Back to library") or hasText("Back to library")
    val matches = compose.onAllNodes(tab or back)
    compose.waitUntil(15_000) {
        matches.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()
    }
    if (compose.onAllNodes(tab).fetchSemanticsNodes().isEmpty()) {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        compose.waitUntil(5_000) {
            instrumentation.uiAutomation.rootInActiveWindow?.packageName?.toString() == instrumentation.targetContext.packageName
        }
        instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
    }
}
