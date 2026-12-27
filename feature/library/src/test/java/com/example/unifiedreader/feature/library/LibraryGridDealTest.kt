package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.VectorConverter
import com.example.unifiedreader.ui.theme.AppMotion
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryGridDealTest {
    @Test
    fun onlyAQuietKeptGridDeals() {
        assertEquals(GridChange.Ordinary, gridChange(false, false, true, false, false))
        assertEquals(GridChange.Deal, gridChange(true, false, true, false, false))
        assertEquals(GridChange.Still, gridChange(true, true, true, false, false))
        assertEquals(GridChange.Still, gridChange(true, false, false, false, false))
        assertEquals(GridChange.Still, gridChange(true, false, true, true, true))
        assertEquals(CardMotion.Still, gridCardMotion(GridChange.Deal, sliding = true, wasVisible = true))
        assertEquals(CardMotion.Spatial, gridCardMotion(GridChange.Ordinary, sliding = false, wasVisible = false))
    }

    @Test
    fun onlyReturningBooksTravelUnlessTheGridJumps() {
        val jump = gridChange(true, false, true, false, true)
        assertEquals(GridChange.Jump, jump)
        assertEquals(CardMotion.Appear, gridCardMotion(jump, false, true))
        assertEquals(CardMotion.Appear, gridCardMotion(GridChange.Deal, false, false))
        assertEquals(CardMotion.Travel, gridCardMotion(GridChange.Deal, false, true))
        assertEquals(480, AppMotion.gridDeal.durationMillis)
        assertEquals(AppMotion.gridDealEasing, AppMotion.gridDeal.easing)
    }

    @Test
    fun onlyArrivalsCountAndTheTenthDelayIsTheLast() {
        val order = arrivingCards(setOf("old", "gone"), listOf("old") + (0..15).map { "new$it" })
        assertEquals(16, order.size)
        assertEquals(0, order["new0"])
        assertEquals(1, order["new1"])
        assertEquals(9, order["new9"])
        assertEquals(9, order["new15"])
        assertEquals(0f, arrivalShare(60f, 0), 0f)
        assertTrue(arrivalShare(82f, 0) > 0f)
        assertEquals(0f, arrivalShare(82f, 1), 0f)
        assertEquals(1f, arrivalShare(400f, 0), 0f)
        assertTrue(arrivalShare(597f, 9) < 1f)
        assertEquals(1f, arrivalShare(598f, 15), 0f)
    }

    @Test
    fun removedItemsReadTheExitSpecWhenTheyLeave() {
        val exit = GridExit()
        fun duration() = exit.vectorize(Float.VectorConverter).durationMillis
        assertEquals(0, duration())
        exit.fading = true
        assertEquals(150, duration())
        exit.fading = false
        assertEquals(0, duration())
    }
}
