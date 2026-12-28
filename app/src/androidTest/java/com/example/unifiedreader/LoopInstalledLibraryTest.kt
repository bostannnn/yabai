package com.example.unifiedreader

import android.graphics.Bitmap
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToKey
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Rule
import org.junit.Test
import org.junit.Assume.assumeTrue

/**
 * Runs the installed app on the disposable Grimmory screenshot catalog. Opt in with
 * -e loopOffline true -e capture true. Pull cache/loop-library-*.png from the debug app.
 * No test substitutes a panel, repository or callback for the production navigation.
 */
class LoopInstalledLibraryTest {
    @get:Rule val compose = createEmptyComposeRule()

    private fun onLibrary(block: () -> Unit) {
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        ActivityScenario.launch(MainActivity::class.java).use {
            open("Library")
            node(hasContentDescription("Filters"))
            // Only a tablet on its side has a reading pane.
            val hide = hasContentDescription("Hide reading pane") or hasText("Hide reading pane")
            val show = hasContentDescription("Show reading pane") or hasText("Show reading pane")
            val visible = compose.onAllNodes(hide).fetchSemanticsNodes().isNotEmpty()
            if (visible) node(hide).performClick()
            block()
            if (visible) node(show).performClick()
        }
    }

    private fun node(matcher: SemanticsMatcher) = compose.onAllNodes(matcher).also { matches ->
        compose.waitUntil(20_000) { matches.fetchSemanticsNodes().isNotEmpty() }
    }.onFirst()

    private fun open(label: String) {
        node(hasText(label) or hasContentDescription(label)).performClick()
    }

    private fun capture(scene: String, expected: SemanticsMatcher) {
        node(expected).assertIsDisplayed()
        compose.waitForIdle()
        if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val frame = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
        try {
            File(instrumentation.targetContext.cacheDir, "loop-library-$scene.png").outputStream().use {
                check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
            }
        } finally {
            frame.recycle()
        }
    }

    private fun filterPage(section: String, link: String, scene: String, heading: String) {
        val inSheet = hasAnyAncestor(isDialog())
        node(hasScrollToIndexAction() and inSheet).performScrollToKey("section:$section")
        node(hasText(link, substring = true) and inSheet).performScrollTo().performClick()
        val done = if (section == "Pages") "Apply range" else "Done"
        node(hasText(done))
        capture(scene, hasText(heading) and inSheet)
        open(done)
        node(hasContentDescription("Close filters"))
    }

    @Test
    fun filterPages() = onLibrary {
        open("Filters")
        node(hasContentDescription("Close filters"))
        filterPage("Pages", "Exact pages", "pages", "Page range")
        filterPage("Genre", "All ", "facet", "Genre")
        // The offline screenshot library has uncategorized tags only.
        open("Close filters")
    }

    @Test
    fun alphabetRail() = onLibrary {
        node(hasContentDescription("Sort by Last read") or hasContentDescription("Sort by Title")).performClick()
        node(hasText("Title") and hasAnyAncestor(isDialog())).performClick()
        capture("alpha", hasTestTag("alphabet-navigation-section-A"))
        open("Sort by Title")
        node(hasText("Last read") and hasAnyAncestor(isDialog())).performClick()
    }
}
