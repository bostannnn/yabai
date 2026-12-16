package com.example.unifiedreader

import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.os.Build
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/** Installed debug app on an onboarded offline emulator. Never trigger the live release check. */
class LoopInstalledVersionTest {
    @get:Rule val compose = createEmptyComposeRule()

    @Test
    fun settingsVersion() {
        val arguments = InstrumentationRegistry.getArguments()
        assumeTrue(arguments.getString("loopOffline") == "true")
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        assumeTrue(context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0)
        val installed = requireNotNull(context.packageManager.getPackageInfo(context.packageName, 0).versionName)
        check(installed.isNotBlank())

        ActivityScenario.launch(MainActivity::class.java).use {
            find(hasContentDescription("Settings") or hasText("Settings")).performClick()
            find(hasText("Open-source licenses")).performScrollTo()
            find(hasText("Version")).assertIsDisplayed().performClick()
            find(hasText("Yabai")).assertIsDisplayed()
            find(hasText(installed)).assertIsDisplayed()
            find(hasText("Check for updates")).assertIsDisplayed()
            find(hasText("Check for updates daily")).assertIsDisplayed()
            find(hasText("What's new")).assertIsDisplayed()
            find(hasText("Off on debug builds", substring = true)).assertIsDisplayed()
            if (arguments.getString("capture") != "true") return@use
            compose.waitForIdle()
            instrumentation.waitForIdleSync()
            val frame = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
            try {
                File(context.cacheDir, "server-version.png").outputStream().use { output ->
                    check(frame.compress(Bitmap.CompressFormat.PNG, 100, output))
                }
            } finally {
                frame.recycle()
            }
        }
    }

    private fun find(matcher: SemanticsMatcher) = compose.onAllNodes(matcher).also { nodes ->
        compose.waitUntil(30_000) {
            nodes.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()
        }
    }.onFirst()
}
