package com.example.unifiedreader

import android.system.Os
import android.system.OsConstants
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.performClick
import androidx.lifecycle.ViewModelProvider
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import java.io.File
import org.junit.Test

class LoopInstalledReaderWalkthrough : LoopInstalledWalkthrough() {
    @Test
    fun damagedFile() {
        openOfflineDocument(compose, "Damaged.cbz")
        capture("invalid", hasText("Choose another"))
        open("Close")
    }

    @Test
    fun lockedPdf() {
        openOfflineDocument(compose, "Locked.pdf")
        capture("locked", hasText("Can’t open this PDF"))
        open("Back to library")
    }

    /**
     * All current formats have a reader. Exercise dispatch without one for just this file in
     * the isolated instrumentation process, leaving the importer and ReaderHost untouched.
     */
    @Test
    fun unavailableReader() {
        val activity = requireNotNull(scenario)
        lateinit var factories: MutableList<ReaderScreenFactory>
        lateinit var original: List<ReaderScreenFactory>
        activity.onActivity {
            factories = ViewModelProvider(it)[AppViewModel::class.java].readerFactories as MutableList<ReaderScreenFactory>
            original = factories.toList()
        }
        try {
            activity.onActivity {
                original.forEachIndexed { index, factory ->
                    factories[index] = object : ReaderScreenFactory by factory {
                        override fun supports(item: ReadableItem) =
                            !(item.isLocalImport && item.title == "Field Notes") && factory.supports(item)
                    }
                }
            }
            openOfflineDocument(compose, "Field Notes.pdf")
            capture("unsupported", hasText("Unsupported format"))
            open("Back to library")
        } finally {
            activity.onActivity { original.forEachIndexed { index, factory -> factories[index] = factory } }
        }
    }

    @Test
    fun emptyPdf() {
        openOfflineDocument(compose, "Empty.pdf")
        capture("nopages", hasText("No readable pages"))
        open("Back to library")
    }

    /** Hold only the file stream while the real importer opens its progress sheet. */
    @Test
    fun delayedPdfThenMoved() {
        val root = File(InstrumentationRegistry.getInstrumentation().targetContext.filesDir, "loop-documents")
        val source = File(root, "Field Notes.pdf")
        val document = File(root, "Dunes.pdf")
        val ready = source.copyTo(File(root, "Dunes.ready"), overwrite = true)
        if (document.exists()) check(document.delete())
        Os.mkfifo(document.path, 384) // Owner read and write.
        val stream = Os.open(document.path, OsConstants.O_RDWR or OsConstants.O_NONBLOCK, 0)
        try {
            openOfflineDocument(compose, document.name)
            capture("importing", hasText("Reading metadata"))
        } finally {
            // A regular file serves subsequent reads, including PdfRenderer's seekable descriptor.
            try {
                check(ready.renameTo(document))
                val bytes = source.readBytes()
                Os.write(stream, bytes, 0, bytes.size)
            } finally {
                Os.close(stream)
            }
        }
        find(hasContentDescription("PDF page 1"))
        open("Back to library")
        find(hasText("Dunes", substring = true))
        check(document.renameTo(ready))
        try {
            find(hasText("Dunes", substring = true) and hasClickAction()).performClick()
            capture("lost", hasText("File moved or deleted"))
            open("Back to library")
        } finally {
            check(ready.renameTo(document))
        }
    }

    @Test
    fun prepareLocalComicRelaunch() {
        openOfflineDocument(compose, "Tidal Atlas.cbz")
        val strip = hasAnyAncestor(hasTestTag("comic-page-preview-strip"))
        val third = hasContentDescription(" page 3", substring = true) and strip and hasClickAction()
        val added = compose.onAllNodes(hasText("Added to Local"))
        find(third)
        compose.waitUntil(20_000) { added.fetchSemanticsNodes().isEmpty() }
        find(third).performClick()
        InstrumentationRegistry.getInstrumentation().uiAutomation.waitForIdle(1_000, 8_000)
        capture("before-relaunch", hasContentDescription("Pages"))
        // Keep the active route on disk for the external process-stop and launch check.
    }

    @Test
    fun completeReadingOrder() {
        openOfflineDocument(compose, "Night shift.cbl")
        find(hasText("Imported all 2 issues", substring = true))
        val added = compose.onAllNodes(hasText("Imported all 2 issues", substring = true))
        compose.waitUntil(20_000) { added.fetchSemanticsNodes().isEmpty() }
        // The series walkthrough can leave the first issue at page 1.
        find((hasText("Read next") or hasText("Continue · Page", substring = true)) and hasClickAction()).performClick()
        finishComic(issue = 2)
        capture("orderend", hasText("Night shift · 2 of 2", substring = true))
        open("Read next")
        finishComic(issue = 3)
        capture("listend", hasText("List finished"))
        open("Done")
        open("Back to the list")
    }

    private fun finishComic(issue: Int) {
        // Closing Finished briefly uncovers the previous issue and its clickable
        // thumbnails. Wait for the new reader before resolving the last page.
        val title = hasText("#$issue", substring = true)
        val opening = compose.onAllNodes(hasTestTag("reader-opening"), useUnmergedTree = true)
        val readNext = compose.onAllNodes(hasText("Read next"))
        val current = compose.onAllNodes(title)
        compose.waitUntil(30_000) {
            current.fetchSemanticsNodes().isNotEmpty() &&
                opening.fetchSemanticsNodes().isEmpty() && readNext.fetchSemanticsNodes().isEmpty()
        }
        val strip = hasAnyAncestor(hasTestTag("comic-page-preview-strip"))
        val page = hasContentDescription(" page 4", substring = true) and strip
        find(page and hasClickAction())
        InstrumentationRegistry.getInstrumentation().uiAutomation.waitForIdle(500, 5_000)
        capture("reading-issue-$issue", title)
        find(page and hasClickAction()).performClick()
        turnPastLastComicPage(compose, "4 / 4")
    }

    /** Touches sent past Compose must wait until what the last click started has been drawn. */
    private fun settle() {
        compose.waitForIdle()
        InstrumentationRegistry.getInstrumentation().uiAutomation.waitForIdle(1_000, 8_000)
    }

    @Test
    fun comicEndsOnTheNextTurn() {
        openOfflineDocument(compose, "Tidal Atlas.cbz")
        val strip = hasAnyAncestor(hasTestTag("comic-page-preview-strip"))
        fun openPage(page: Int) {
            find(hasContentDescription(" page $page", substring = true) and strip and hasClickAction()).performClick()
            find(hasText("$page / 4", substring = true))
            settle()
        }
        fun choose(vararg settings: String) {
            open("Reading settings")
            settings.forEach(::open)
            open("Close")
            compose.waitUntil(8_000) { compose.onAllNodes(hasContentDescription("Close sheet")).fetchSemanticsNodes().isEmpty() }
            settle()
        }
        fun lastPageStaysOpen() {
            find(hasText("4 / 4"))
            settle()
            compose.onNode(hasText("Your rating")).assertDoesNotExist()
        }
        fun finishes(turn: () -> Unit) {
            turn()
            find(hasText("Your rating"))
            open("Close")
            compose.waitUntil(8_000) { compose.onAllNodes(hasText("Your rating")).fetchSemanticsNodes().isEmpty() }
            lastPageStaysOpen()
        }
        find(hasContentDescription(" page 3", substring = true) and strip and hasClickAction())
        val added = compose.onAllNodes(hasText("Added to Local"))
        compose.waitUntil(20_000) { added.fetchSemanticsNodes().isEmpty() }
        choose("Paged", "Left to right", "Display", "Slide")
        openPage(3)
        swipeScreen(fromX = 0.85f, fromY = 0.5f, toX = 0.25f, toY = 0.5f)
        lastPageStaysOpen()
        capture("comic-last", hasContentDescription("Pages"))
        finishes { swipeScreen(fromX = 0.85f, fromY = 0.5f, toX = 0.25f, toY = 0.5f) }
        finishes { turnPastLastComicPage(compose, "4 / 4") }
        choose("Display", "Curl")
        finishes { swipeScreen(fromX = 0.85f, fromY = 0.5f, toX = 0.15f, toY = 0.5f) }
        openPage(1)
        swipeScreen(fromX = 0.2f, fromY = 0.5f, toX = 0.94f, toY = 0.5f)
        settle()
        find(hasText("1 / 4"))
        swipeScreen(fromX = 0.94f, fromY = 0.5f, toX = 0.2f, toY = 0.5f)
        find(hasText("2 / 4") or hasText("2–3 / 4"))
        choose("Display", "Slide")

        choose("Scroll")
        openPage(2)
        repeat(12) {
            if (compose.onAllNodes(hasText("4 / 4")).fetchSemanticsNodes().isEmpty()) {
                swipeScreen(fromX = 0.5f, fromY = 0.7f, toX = 0.5f, toY = 0.35f)
                settle()
            }
        }
        lastPageStaysOpen()
        capture("comic-strip-last", hasContentDescription("Pages"))
        repeat(2) { finishes { swipeScreen(fromX = 0.5f, fromY = 0.7f, toX = 0.5f, toY = 0.35f) } }
        choose("Paged")
        open("Back to library")
    }

    @Test
    fun continuousAndRightToLeft() {
        openOfflineDocument(compose, "Lunar Atlas.cbr")
        open("Reading settings")
        open("Scroll")
        open("Close")
        val strip = hasAnyAncestor(hasTestTag("comic-page-preview-strip"))
        val second = hasContentDescription(" page 2", substring = true) and strip
        find(second and hasClickAction()).performClick()
        val added = compose.onAllNodes(hasText("Added to Local"))
        compose.waitUntil(20_000) { added.fetchSemanticsNodes().isEmpty() }
        capture("cbr", hasContentDescription("Pages"))
        open("Reading settings")
        open("Paged")
        open("Right to left")
        open("Close")
        capture("rtl", hasContentDescription("Pages"))
        open("Back to library")
    }
}
