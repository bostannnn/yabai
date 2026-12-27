package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.MonotonicFrameClock
import com.example.unifiedreader.ui.components.AppFolderPlaces
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class ListFlightTest {
    private class Frames : MonotonicFrameClock {
        private var time = 0L

        override suspend fun <R> withFrameNanos(onFrame: (Long) -> R): R {
            delay(16)
            time += 16_000_000
            return onFrame(time)
        }
    }

    @Test
    fun `a finger that swipes back takes an opening page where it is`() = runTest {
        withContext(Frames()) {
            val flight = ListFlight()
            val opening = launch { flight.flyTo(page = true) }
            while (flight.progress < 0.2f) delay(16)
            val lifted = CompletableDeferred<Unit>()
            val finger = launch {
                flight.follow { moved ->
                    moved(0f)
                    delay(500)
                    moved(0.5f)
                    lifted.await()
                }
            }
            delay(50)
            val taken = flight.progress
            assertTrue("$taken", taken in 0.2f..0.9f)
            delay(250)

            assertTrue(opening.isCancelled)
            assertEquals(taken, flight.progress, 0.001f)
            delay(500)
            assertEquals(taken * 0.7f, flight.progress, 0.001f)
            assertTrue(flight.isFlying)

            lifted.complete(Unit)
            finger.join()
            flight.flyTo(page = false)
            assertEquals(0f, flight.progress, 0.001f)
            assertFalse(flight.isFlying)
        }
    }

    @Test
    fun `reopening through another folder starts a new flight from the drawer`() = runTest {
        withContext(Frames()) {
            val flight = ListFlight()
            val list = UserList("id", "Club", null, UserListKind.User, UserListOrder.Custom, false, 1, 1, 0, emptyList())
            val main = ListFolderSpot("main", list.id)
            val recent = ListFolderSpot("recent", list.id)
            flight.folders.add(main, AppFolderPlaces())
            flight.folders.add(recent, AppFolderPlaces())
            flight.folders.touch(main)
            flight.settle(list)
            flight.follow { moved -> moved(0.8f) }
            assertTrue(flight.progress > 0f)

            flight.folders.touch(recent)
            val opening = launch { flight.flyTo(page = true) }
            delay(1)
            assertEquals(0f, flight.progress, 0f)
            assertEquals(list, flight.shown)
            opening.join()
            assertEquals(1f, flight.progress, 0f)
        }
    }

    @Test
    fun `a list that stands in two sections flies from the folder that was touched`() {
        val folders = ListFlightFolders()
        val recent = ListFolderSpot("recent", "noir")
        val main = ListFolderSpot("main", "noir")
        val away = folders.add(recent, AppFolderPlaces())
        folders.add(main, AppFolderPlaces())

        folders.touch(main)
        assertEquals(main, folders.spotOf("noir"))
        folders.touch(recent)
        assertEquals(recent, folders.spotOf("noir"))
        away()
        assertEquals(main, folders.spotOf("noir"))
        assertNull(folders.spotOf("other"))
    }

    @Test
    fun `a folder that left late doesn't take the new one with it`() {
        val folders = ListFlightFolders()
        val spot = ListFolderSpot("main", "noir")
        val old = folders.add(spot, AppFolderPlaces())
        val new = AppFolderPlaces()
        folders.add(spot, new)

        old()

        assertTrue(folders[spot] === new)
    }
}
