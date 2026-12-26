package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.readium.r2.shared.publication.Link
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.util.Url
import org.readium.r2.shared.util.mediatype.MediaType
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class EpubNoteReturnTest {
    @Test
    fun aNoteLeadsBackToThePageItWasOpenedFrom() {
        val jump = (null as EpubNoteReturn?).openingNote("notes.xhtml", locator("one.xhtml"), page = 4, progress = 0.1)

        assertEquals(EpubNoteReturn(locator("one.xhtml"), 4, 0.1, "notes.xhtml"), jump)
        assertNull((null as EpubNoteReturn?).openingNote("notes.xhtml", null, page = 4, progress = 0.1))
    }

    @Test
    fun aNoteOpenedAmongTheNotesStillLeadsBackToTheText() {
        val first = EpubNoteReturn(locator("one.xhtml"), 4, 0.1, "notes.xhtml")

        assertEquals(first, first.openingNote("notes.xhtml", locator("notes.xhtml"), page = 140, progress = 0.9))
        assertEquals(
            first.copy(noteHref = "more.xhtml"),
            first.openingNote("more.xhtml", locator("notes.xhtml"), page = 140, progress = 0.9),
        )
    }

    @Test
    fun aLaterNoteAtTheEndOfTheSameChapterLeadsBackToItsOwnPage() {
        val first = EpubNoteReturn(locator("one.xhtml"), 4, 0.1, "one.xhtml")

        assertEquals(6, first.openingNote("one.xhtml", locator("one.xhtml"), page = 6, progress = 0.2)?.page)
    }

    @Test
    fun aNoteThatDoesNotOpenEndsItsVisit() {
        val visit = EpubNoteVisit()

        assertFalse(visit.open(book, note("missing.xhtml"), locator("one.xhtml"), page = 4, progress = 0.1))
        assertNull(visit.place)

        assertTrue(visit.open(book, note("notes.xhtml"), locator("one.xhtml"), page = 4, progress = 0.1))
        visit.refused()
        assertNull(visit.place)
    }

    @Test
    fun aNoteThatDoesNotOpenFromTheNotesLeavesYouAtTheNoteBefore() {
        val visit = EpubNoteVisit()
        visit.open(book, note("notes.xhtml"), locator("one.xhtml"), page = 4, progress = 0.1)
        visit.moved(from = "one.xhtml", to = "notes.xhtml")
        val first = visit.place

        assertFalse(visit.open(book, note("missing.xhtml"), locator("notes.xhtml"), page = 140, progress = 0.9))
        assertEquals(first, visit.place)
        visit.open(book, note("more.xhtml"), locator("notes.xhtml"), page = 140, progress = 0.9)
        visit.refused()
        assertEquals(first, visit.place)

        visit.moved(from = "notes.xhtml", to = "one.xhtml")
        assertNull(visit.place)
    }

    @Test
    fun aNoteIsKnownByTheBooksOwnSpellingOfItsFile() {
        val visit = EpubNoteVisit()

        visit.open(book, note("text/../my%2Dnotes.xhtml"), locator("one.xhtml"), page = 4, progress = 0.1)
        assertEquals("my-notes.xhtml", visit.place?.noteHref)
    }

    private val book = listOf("one.xhtml", "notes.xhtml", "more.xhtml", "my-notes.xhtml").map { Link(href = Url(it)!!) }

    private fun note(href: String) = Link(href = Url("$href#n1")!!)

    private fun locator(href: String) = Locator(href = Url(href)!!, mediaType = MediaType.XHTML)
}
