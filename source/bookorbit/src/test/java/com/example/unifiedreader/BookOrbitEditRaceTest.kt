package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitEditRaceTest {
    private val item = orbitItem()

    @Test
    fun lostRatingResponseDoesNotEraseTheNextRating() = runTest {
        var rating = "3"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"ratingExact":$rating}"""
                "GET user-statistics/session-timeline", "GET reading-history" -> """{"total":0,"items":[]}"""
                "PATCH books/2351/personal-rating" -> {
                    rating = call.json["rating"].toString()
                    if (rating == "4.0") throw java.net.ConnectException()
                    null
                }
                else -> error(call.route)
            }
        }.use { device ->
            device.pull()
            device.journal.saveJournalEntry(item, 8, "")
            assertTrue(device.push().isNotEmpty())
            assertEquals("4.0", rating)
            device.journal.saveJournalEntry(item, 10, "")
            assertTrue(device.push().isEmpty())
            assertEquals("5.0", rating)
            assertEquals(10, device.rows.entry(item.id)?.rating)
            assertEquals(SyncState.CLEAN, device.rows.entry(item.id)?.syncState)
        }
    }

    @Test
    fun newerRatingUploadsAgainstTheAcknowledgedRating() = runTest {
        var rating = "3"
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> """{"id":2351,"ratingExact":$rating}"""
                "GET user-statistics/session-timeline", "GET reading-history" -> """{"total":0,"items":[]}"""
                "PATCH books/2351/personal-rating" -> null.also { rating = call.json["rating"].toString() }
                else -> error(call.route)
            }
        }.use { device ->
            device.pull()
            device.journal.saveJournalEntry(item, 8, "")
            device.beforeResponse = { call ->
                if (call.route.endsWith("personal-rating") && rating == "3") device.journal.saveJournalEntry(item, 10, "")
            }
            assertTrue(device.push().isEmpty())
            assertEquals("pending:8", device.rows.entry(item.id)?.remoteEntryId)
            assertEquals(SyncState.DIRTY, device.rows.entry(item.id)?.syncState)
            assertTrue(device.push().isEmpty())
            assertEquals("5.0", rating)
            assertEquals(10, device.rows.entry(item.id)?.rating)
            assertEquals(SyncState.CLEAN, device.rows.entry(item.id)?.syncState)
        }
    }

    @Test
    fun newerNoteSurvivesEarlierPatchWithLaterServerClock() = runTest {
        checkNoteRace(withBody = true)
        checkNoteRace(withBody = false)
    }

    private suspend fun checkNoteRace(withBody: Boolean) {
        var note = "null"
        val stamp = "2099-01-01T00:00:00Z"
        fun detail() = """{"id":2351,"personalNote":$note,"personalNoteUpdatedAt":"$stamp"}"""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/2351" -> if (note == "null") """{"id":2351,"personalNote":null}""" else detail()
                "PATCH books/2351/personal-note" -> {
                    note = call.json["note"].toString()
                    if (withBody) detail() else null
                }
                else -> error(call.route)
            }
        }.use { device ->
            device.journal.saveJournalEntry(item, null, "Sample first")
            device.beforeResponse = { call ->
                if (call.route.endsWith("personal-note") && note == "null") {
                    device.journal.saveJournalEntry(item, null, "Sample second")
                }
            }
            assertTrue(device.push().isEmpty())
            assertEquals(SyncState.DIRTY, device.rows.entry(item.id)?.syncState)
            assertTrue(device.push().isEmpty())
            assertEquals("Sample second", device.rows.entry(item.id)?.reviewText)
            assertEquals(2, device.calls.count { it.route.endsWith("personal-note") })
            assertEquals(SyncState.CLEAN, device.rows.entry(item.id)?.syncState)
        }
    }
}
