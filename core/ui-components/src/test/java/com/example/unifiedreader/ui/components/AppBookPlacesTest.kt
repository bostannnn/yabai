package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AppBookPlacesTest {
    private val window = Rect(50f, 50f, 800f, 800f)
    private val pile = BookSpot("pile", Rect(100f, 100f, 300f, 400f))
    private val cover = BookSpot("cover", Rect(400f, 100f, 600f, 400f))
    private val page = BookSpot("page", Rect(500f, 500f, 700f, 800f))

    @Test
    fun filmAndSpreadReleaseTheirOwnJacketHolds() {
        val place = AppBookPlace("book", "cover")
        assertTrue(place.drawsJacket)
        place.isAway = true
        assertFalse(place.drawsJacket)
        place.isInFilm = true
        place.isAway = false
        assertFalse(place.drawsJacket)
        place.isInFilm = false
        assertTrue(place.drawsJacket)
    }

    @Test
    fun theSheetGoingAwayLeavesTheJacketToTheReader() {
        val place = AppBookPlace("book", "cover")
        place.isInSheet = true
        place.isInFilm = true
        place.isInSheet = false
        assertTrue(place.isLifted)
        assertFalse(place.drawsJacket)
        place.isInFilm = false
        assertTrue(place.drawsJacket)
    }

    @Test
    fun pageLeadsOnDepartureOtherwiseTouchDecides() {
        val touch = pile.box.center
        assertEquals(page, nearestBook(listOf(pile, page, cover), window, "page", touch))
        assertEquals(pile, nearestBook(listOf(cover, pile), window, "page", touch))
    }

    @Test
    fun originalKindLeadsOnReturnThenDistance() {
        val near = cover.box.center
        assertEquals(pile, nearestBook(listOf(cover, pile), window, "pile", near))
        assertEquals(cover, nearestBook(listOf(cover, page), window, "pile", near))
    }

    @Test
    fun aThirdOfTheAreaIncludingBothAxesMustBeInside() {
        val third = BookSpot("cover", Rect(100f, 700f, 300f, 1000f))
        val corner = BookSpot("page", Rect(700f, 700f, 900f, 1000f))
        val empty = BookSpot("page", Rect.Zero)
        assertNull(nearestBook(listOf(corner, empty), window, "page", Offset.Zero))
        assertEquals(third, nearestBook(listOf(third, corner), window, "page", Offset.Zero))
    }
}
