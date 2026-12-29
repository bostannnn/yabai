package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.annotations.HighlightPassage
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EpubHighlightsCfiTest {
    @Test
    fun spineCountsFromOneInEvenSteps() {
        assertEquals("/6/2!", epubSpinePrefix(1))
        assertEquals("/6/10!", epubSpinePrefix(5))
        assertNull(epubSpinePrefix(0))
        assertNull(epubSpinePrefix(null))
    }

    @Test
    fun rangesKeepTheCommonPathAndBothOffsets() {
        assertEquals("epubcfi(/6/4!/4/2,/1:3,/1:8)", epubHighlightCfi(2, "/4/2,/1:3,/1:8"))
        assertEquals("epubcfi(/6/8!/4,/2/3:0,/4/12/1:27)", epubHighlightCfi(4, "/4,/2/3:0,/4/12/1:27"))
    }

    @Test
    fun unavailableOrMalformedRangesLeaveTheLocatorAlone() {
        assertNull(epubHighlightCfi(null, "/4,/1:0,/1:5"))
        listOf(null, "null", "", "/4,/1:0", "/4,/2:0,/1:2", "/2".repeat(1000) + ",/1:0,/1:2").forEach {
            assertNull(epubHighlightCfi(1, it))
        }
    }

    @Test
    fun measurementMustMatchTheOriginalWordsIgnoringWhitespace() {
        val book = EpubBookProgress(1, emptyList(), emptyList())
        val capture = CapturedHighlight(HighlightPassage("{}", "  A road\n ahead ", 0.4), "one.xhtml", 0, 1)
        fun measure(text: String, href: String = "one.xhtml") = capture.measured(book, href, text, "/4,/1:0,/1:12", 0.5)

        assertEquals("epubcfi(/6/2!/4,/1:0,/1:12)", measure("A\troad\u00a0  ahead").cfi)
        assertEquals(capture.passage, measure("A different road"))
        assertNull(measure("a road ahead").cfi)
        assertNull(measure("A road ahead", "two.xhtml").cfi)
    }

    @Test
    @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
    fun timeoutAndScriptErrorsDoNotCancelTheSave() = runTest {
        assertNull(readHighlightScript { awaitCancellation() })
        assertEquals(400L, testScheduler.currentTime)
        assertNull(readHighlightScript { error("WebView gone") })
        assertEquals("result", readHighlightScript { "result" })
    }
}
