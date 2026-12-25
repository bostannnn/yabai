package com.example.unifiedreader.feature.reader.epub

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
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
        val jump = (null as EpubNoteReturn?).openingNote(note("notes.xhtml"), locator("one.xhtml"), page = 4, progress = 0.1)

        assertEquals(EpubNoteReturn(locator("one.xhtml"), 4, 0.1, "notes.xhtml"), jump)
        assertNull((null as EpubNoteReturn?).openingNote(note("notes.xhtml"), null, page = 4, progress = 0.1))
    }

    @Test
    fun aNoteOpenedAmongTheNotesStillLeadsBackToTheText() {
        val first = EpubNoteReturn(locator("one.xhtml"), 4, 0.1, "notes.xhtml")

        assertEquals(first, first.openingNote(note("notes.xhtml"), locator("notes.xhtml"), page = 140, progress = 0.9))
        assertEquals(
            first.copy(noteHref = "more.xhtml"),
            first.openingNote(note("more.xhtml"), locator("notes.xhtml"), page = 140, progress = 0.9),
        )
    }

    @Test
    fun aLaterNoteAtTheEndOfTheSameChapterLeadsBackToItsOwnPage() {
        val first = EpubNoteReturn(locator("one.xhtml"), 4, 0.1, "one.xhtml")

        assertEquals(6, first.openingNote(note("one.xhtml"), locator("one.xhtml"), page = 6, progress = 0.2)?.page)
    }

    private fun note(href: String) = Link(href = Url("$href#n1")!!)

    private fun locator(href: String) = Locator(href = Url(href)!!, mediaType = MediaType.XHTML)
}
