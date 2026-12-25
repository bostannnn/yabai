package com.example.unifiedreader

import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.graphics.PointF
import android.os.Build
import android.os.SystemClock
import android.view.KeyEvent
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToNode
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.feature.reader.core.ReaderOpeningLayerTag
import java.io.File
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/**
 * One book in the running app: a note opens over the page, Go to note and the way back return to the
 * same passage, and Finished opens on the turn after the last page. Only a local file on a disposable emulator.
 */
class LoopReaderBookWalkthrough {
    @get:Rule val compose = createEmptyComposeRule()
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    @Test
    fun noteAndBackThenFinish() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        assumeTrue(instrumentation.targetContext.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0)
        ActivityScenario.launch(MainActivity::class.java).use { activity ->
            openOfflineDocument(compose, "Meridian Notes.epub")
            waitForBook()
            chapter("A line of lamps")

            openNote(activity)
            capture("note")
            find("Go to note").performClick()
            find("Back to", partial = true).assertIsDisplayed()
            bookPosition(compose, activity, NOTE_TEXT)
            capture("endnote")
            find("Back to", partial = true).performClick()
            bookPosition(compose, activity, NOTE_MARK)
            capture("noteback")

            chapter("Notes")
            staysOnTheLastPage()
            capture("lastpage")
            swipeOnward()
            find("Your rating").assertIsDisplayed()
            capture("end")
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            compose.waitUntil(20_000) { compose.onAllNodes(hasText("Your rating")).fetchSemanticsNodes().isEmpty() }
            bookPosition(compose, activity, NOTE_TEXT)
            staysOnTheLastPage()
            tapOnward()
            find("Your rating").assertIsDisplayed()
            find("Back to library").performClick()
        }
    }

    /** Longer than the reader needs to settle on a page and save it. */
    private fun staysOnTheLastPage() {
        instrumentation.uiAutomation.waitForIdle(800, 8_000)
        SystemClock.sleep(1_500)
        compose.onAllNodes(hasText("Your rating")).assertCountEquals(0)
    }

    private fun swipeOnward() = with(instrumentation.targetContext.resources.displayMetrics) {
        swipeBook(PointF(widthPixels * 0.8f, heightPixels * 0.6f), PointF(widthPixels * 0.3f, heightPixels * 0.6f))
    }

    private fun tapOnward() = with(instrumentation.targetContext.resources.displayMetrics) {
        touchBook(PointF(widthPixels * 0.95f, heightPixels * 0.6f))
    }

    private fun waitForBook() {
        val opening = compose.onAllNodes(hasTestTag(ReaderOpeningLayerTag), useUnmergedTree = true)
        compose.waitUntil(30_000) { opening.fetchSemanticsNodes().isEmpty() }
        val added = compose.onAllNodes(hasText("Added to Local"))
        compose.waitUntil(60_000) { added.fetchSemanticsNodes().isEmpty() }
    }

    /** The mark is a few millimetres wide, and a page still settling takes no taps. */
    private fun openNote(activity: ActivityScenario<MainActivity>) {
        val note = compose.onAllNodes(hasText("Go to note"))
        repeat(3) {
            if (note.fetchSemanticsNodes().isNotEmpty()) return@repeat
            touchBook(bookPosition(compose, activity, NOTE_MARK))
            runCatching { compose.waitUntil(6_000) { note.fetchSemanticsNodes().isNotEmpty() } }
        }
        find("Go to note").assertIsDisplayed()
    }

    private fun chapter(title: String) {
        val contents = compose.onAllNodes(hasContentDescription("Table of contents"))
        // The middle of the screen: each page of a spread turns it from its own middle.
        if (contents.fetchSemanticsNodes().isEmpty()) {
            val display = instrumentation.targetContext.resources.displayMetrics
            touchBook(PointF(display.widthPixels / 2f, display.heightPixels / 2f))
        }
        find("Table of contents").performClick()
        compose.onNode(hasScrollToNodeAction()).performScrollToNode(hasText(title))
        find(title).performClick()
        compose.waitUntil(20_000) { contents.fetchSemanticsNodes().isNotEmpty() }
        instrumentation.uiAutomation.waitForIdle(800, 8_000)
    }

    private fun find(name: String, partial: Boolean = false) =
        compose.onAllNodes((hasText(name, substring = partial) or hasContentDescription(name, substring = partial))).also { nodes ->
            compose.waitUntil(20_000) { nodes.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty() }
        }.let { nodes ->
            val named = hasText(name, substring = partial) or hasContentDescription(name, substring = partial)
            val buttons = compose.onAllNodes(named and hasClickAction())
            if (buttons.fetchSemanticsNodes().isEmpty()) nodes.onFirst() else buttons.onFirst()
        }

    private fun capture(scene: String) {
        if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
        val automation = instrumentation.uiAutomation
        automation.waitForIdle(700, 8_000)
        val frame = requireNotNull(automation.takeScreenshot())
        File(instrumentation.targetContext.cacheDir, "book-$scene.png").outputStream().use {
            check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
        }
        frame.recycle()
    }

    private companion object {
        fun centre(selector: String) = """(function() {
          const node = document.querySelector('$selector');
          if (!node) return null;
          const rect = node.getBoundingClientRect();
          if (!rect.width || !rect.height) return null;
          return [(rect.left + rect.width / 2) / window.innerWidth, (rect.top + rect.height / 2) / window.innerHeight];
        })()"""

        val NOTE_MARK = centre("#r12")
        val NOTE_TEXT = centre("#n12 p")
    }
}
