package com.example.unifiedreader

import android.graphics.Bitmap
import android.os.Build
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToNode
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.After
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Rule

/** Only for the offline, disposable screenshot AVD. All screen transitions go through MainActivity. */
abstract class LoopInstalledWalkthrough {
    @get:Rule val compose = createEmptyComposeRule()
    protected var scenario: ActivityScenario<MainActivity>? = null

    @Before
    fun launch() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        scenario = ActivityScenario.launch(MainActivity::class.java)
        returnToCatalogIfReading(compose)
    }

    @After
    fun close() {
        scenario?.close()
    }

    protected fun find(matcher: SemanticsMatcher, unmerged: Boolean = false) =
        compose.onAllNodes(matcher, useUnmergedTree = unmerged).also { nodes ->
            compose.waitUntil(16_000) {
                nodes.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()
            }
        }.onFirst()

    protected fun label(name: String) = hasText(name) or hasContentDescription(name)
    protected fun open(name: String) {
        find(label(name) and hasClickAction()).performClick()
    }

    protected fun capture(scene: String, expected: SemanticsMatcher) {
        find(expected).assertIsDisplayed()
        compose.waitForIdle()
        if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.waitForIdleSync()
        instrumentation.uiAutomation.waitForIdle(400, 8_000)
        check(instrumentation.uiAutomation.rootInActiveWindow?.packageName?.toString() == instrumentation.targetContext.packageName) {
            "The application is obscured for $scene"
        }
        val frame = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
        try {
            File(instrumentation.targetContext.cacheDir, "loop-cat-$scene.png").outputStream().use {
                check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
            }
        } finally {
            frame.recycle()
        }
    }

    protected fun reveal(target: SemanticsMatcher) {
        find(hasScrollToIndexAction()).performScrollToNode(target)
        find(target).performClick()
    }

}
