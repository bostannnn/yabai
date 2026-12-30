package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class EpubCfiRangeTest {
    private val sample = checkNotNull(javaClass.getResourceAsStream("/sample-highlights.xhtml"))
        .bufferedReader().use { it.readText() }
    private val chapter = checkNotNull(CfiChapter.parse(sample))

    private fun quote(path: String, words: String) =
        checkNotNull(chapter.resolve(checkNotNull(parseCfiRange("epubcfi(/6/14!$path)")), words))

    @Test
    fun intermediateIdCannotPlaceRepeatedWordsOnTheWrongParagraph() {
        val html = """<html><head/><body><p id="other">echo here</p><p id="target">echo there</p></body></html>"""
        val parsed = checkNotNull(CfiChapter.parse(html))
        fun resolve(id: String) = parsed.resolve(checkNotNull(parseCfiRange("epubcfi(/6/2!/4/2[$id],/1:0,/1:4)")), "echo")
        assertEquals(" there", resolve("target")?.after)
        assertNull(resolve("missing"))
    }

    @Test
    fun capturedAndFoliateRangesShareTheSameSpine() {
        val own = checkNotNull(parseCfiRange("epubcfi(/6/14!/4/34,/1:65,/1:116)"))
        val web = checkNotNull(parseCfiRange("epubcfi(/6/14[id154]!/4/36[p12],/1:0,/1:30)"))
        assertEquals(7, own.ordinal)
        assertEquals(own.ordinal, web.ordinal)
        val text = "Sample passage with a very small green leaf on top."
        assertEquals(text, chapter.resolve(own, text)?.highlight)
        assertEquals("Sample passage for a short CFI", chapter.resolve(web, "Sample passage for a short CFI")?.highlight)
    }

    @Test
    fun paragraphInlineElementAndVirtualBoundaries() {
        assertEquals("first\nSample", quote("/4,/2/1:7,/4/1:6", "first Sample").highlight)
        assertEquals("mall and bright", quote("/4/6,/2/1:1,/4/1:6", "mall and bright").highlight)
        assertEquals("A small and ", quote("/4/6,/1:0,/4", "A small and").highlight)
        assertEquals("Sample", quote("/4/14,/1:0,/5:0", "Sample").highlight)
        assertEquals("light", quote("/4/14,/4/0,/4/2", "light").highlight)
        assertEquals("small and bright", quote("/4,/6:1,/6:4", "small and bright").highlight)
    }

    @Test
    fun commentEntitiesAndUtf16Offsets() {
        assertEquals("ampl", quote("/4/8,/1:1,/1:5", "ampl").highlight)
        assertEquals("& 🌱", quote("/4/10,/1:2,/1:6", "& 🌱").highlight)
        assertEquals("sample", quote("/4/8/1,:0,:6", "sample").highlight)
    }

    @Test
    fun virtualFirstAndLastUseRealChildrenIncludingComments() {
        val html = "<html><head/><body><p><!--first--><i>Sample</i><!--last--></p></body></html>"
        val range = checkNotNull(parseCfiRange("epubcfi(/6/2!/4/2,/1:0,/3:0)"))
        assertEquals("Sample", CfiChapter.parse(html)?.resolve(range, "Sample")?.highlight)
    }

    @Test
    fun cdataCanShiftTheRenderedRangeEvenWhenTheQuoteMatches() {
        val html = "<html><head/><body><p><![CDATA[xx]]>roadmap road</p></body></html>"
        val range = checkNotNull(parseCfiRange("epubcfi(/6/2!/4/2,/1:2,/1:6)"))
        assertNull(CfiChapter.parse(html)?.resolve(range, "road"))
    }

    @Test
    fun escapedLastIdOverridesAnObsoleteElementStep() {
        val changed = checkNotNull(CfiChapter.parse(sample.replace("id=\"s1\"", "id=\"x],^y\"")))
        val range = checkNotNull(parseCfiRange("epubcfi(/6/14!/4,/2/1:7,/80[x^]^,^^y])"))
        assertEquals("first\n", changed.resolve(range, "first")?.highlight)
    }

    @Test
    fun repeatedQuoteUsesItsActualNeighborsAndMismatchesNeverFallBackToSearch() {
        val second = quote("/4/12,/1:22,/1:26", "echo")
        assertTrue(second.before.endsWith("next "))
        assertTrue(second.after.startsWith(" there"))
        assertTrue(second.share > quote("/4/12,/1:6,/1:10", "echo").share)
        for (path in listOf("/4/2,/1:0,/1:4", "/4/2,/1:0,/1:500", "/4/50,/1:0,/1:4")) {
            assertNull(chapter.resolve(checkNotNull(parseCfiRange("epubcfi(/6/14!$path)")), "echo"))
        }
        assertNull(parseCfiRange("epubcfi(/6/3!/4,/1:0,/1:2)"))
        assertNull(parseCfiRange("epubcfi(/6/2!/4[bad,/1:0,/1:2)"))
    }

    @Test
    fun captureAndFoliateRoundTripEveryRangeAcrossInlineNodes() {
        val words = "A small and bright leaf"
        val generators = SampleCfiWriters(sample, "s2")
        for (start in words.indices) for (end in start + 1..words.length) {
            val expected = words.substring(start, end)
            if (expected.isBlank()) continue
            val bare = generators.capture(start, end)
            val web = generators.foliate(start, end)
            assertTrue(bare != web)
            for (cfi in listOf(bare, web)) {
                val range = checkNotNull(parseCfiRange(cfi))
                assertEquals(expected, chapter.resolve(range, expected)?.highlight)
            }
        }
    }
}
