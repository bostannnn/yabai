package com.example.unifiedreader

import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.journal.JournalReadingSessionInput
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitPullScopeTest {
    @Test
    fun historyAloneFindsABookAndRechecksItsNote() = runTest {
        var note = "\"Sample note\""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
                "GET auth/me" -> fixture("auth-me")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> page(0, 1, card(1))
                "GET reading-timeline/days" -> """{"days":[]}"""
                "GET reading-history" ->
                    """{"total":1,"items":[{"bookId":1,"id":2,"outcome":"completed","endedOn":"2025-01-03"}]}"""
                "GET books/1" -> """{"id":1,"personalNote":$note}"""
                else -> error(call.route)
            }
        }.use { device ->
            device.refresh()
            assertEquals("Sample note", device.rows.entry(1L.localKey())?.reviewText)
            note = "null"
            device.refresh()
            assertEquals(null, device.rows.entry(1L.localKey()))
        }
    }

    @Test
    fun descriptionAlsoPullsNoteAndDistinguishesMissingRatingFromNull() = runTest {
        var rating = ""","ratingExact":3"""
        OrbitReadingDevice { call ->
            assertEquals("GET books/2351", call.route)
            """{"id":2351,"personalNote":" memo "$rating}"""
        }.use { device ->
            val source = BookOrbitBookDescriptionSource(device.credentials, device.server, device.rows)
            val item = orbitItem()
            source.fetch(item)
            assertEquals("memo", device.rows.entry(item.id)?.reviewText)
            rating = ""
            source.fetch(item)
            assertEquals(6, device.rows.entry(item.id)?.rating)
            rating = ""","ratingExact":null"""
            source.fetch(item)
            assertEquals(null, device.rows.entry(item.id)?.rating)
            assertEquals(3, device.calls.size)
        }
    }

    @Test
    fun fiveActiveOfFourHundredAreRecheckedOnEveryPull() = runTest {
        var changed = false
        OrbitReadingDevice { call ->
            val route = call.route
            when {
                route == "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
                route == "GET auth/me" -> fixture("auth-me")
                route == "GET libraries" -> fixture("libraries")
                route == "POST books/query" -> catalogPage(call, changed)
                route == "GET reading-timeline/days" -> """{"days":[]}"""
                route == "GET reading-history" || route.endsWith("reading-attempts") -> """{"items":[],"total":0}"""
                route == "GET reading-progress" -> """{"items":[]}"""
                route.startsWith("GET books/") -> """{"id":${route.substringAfterLast('/')},"personalNote":"memo"}"""
                else -> error(route)
            }
        }.use { device ->
            device.refresh()
            assertEquals(24, device.calls.size)
            assertEquals(5, device.rows.snapshot().size)
            device.calls.clear()
            device.refresh()
            assertEquals(24, device.calls.size)
            assertEquals(2, device.calls.count { it.route == "POST books/query" })
            assertEquals(5, device.calls.count { it.route.endsWith("reading-attempts") })
            changed = true
            device.calls.clear()
            device.refresh()
            assertEquals(25, device.calls.size)
            assertEquals("memo", device.rows.snapshot()[400L.localKey()]?.entry?.reviewText)
            changed = false
            device.calls.clear()
            device.refresh()
            assertEquals(1, device.calls.count { it.route == "GET books/400" })
        }
    }

    @Test
    fun weeklyDiscoveryFindsASittingWithoutPositionOrAttempt() = runTest {
        for (incomplete in listOf(false, true)) {
            var weeks = 0
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET app-info" -> if (incomplete) """{"version":"3.14.0","features":["reading-timeline"]}"""
                        else """{"version":"3.14.0"}"""
                    "GET auth/me" -> fixture("auth-me")
                    "GET libraries" -> fixture("libraries")
                    "POST books/query" -> page(0, 2, card(2351).replace("3058", "2319") + "," + card(2))
                    "GET reading-timeline/days" -> """{"days":[{"more":{"count":1}}]}"""
                    "GET user-statistics/session-timeline" -> {
                        weeklyPage(call) { ++weeks }
                    }
                    "GET books/2351" -> """{"id":2351,"readStatus":{"status":"unread"}}"""
                    "GET books/2351/sessions" -> fixture("book-sessions")
                    "GET reading-history", "GET books/2351/reading-attempts" -> """{"total":0,"items":[]}"""
                    else -> error(call.route)
                }
            }.use { device ->
                device.refresh()
                assertEquals("10", device.rows.snapshot().values.single().sessions.single().remoteSessionId)
                assertEquals(1, device.calls.count { it.route.endsWith("sessions") })
            }
        }
    }

    @Test
    fun incompleteLibraryCannotHideAnotherLibrarysTimeline() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
                "GET auth/me" -> fixture("auth-me")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> page(0, 1, card(1))
                "GET reading-history", "GET books/1/reading-attempts" -> """{"total":0,"items":[]}"""
                "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-timeline/days" -> if ("libraryId=2" in call.query) {
                    """{"days":[{"sittings":[{"bookId":1,"sessions":[
                    {"id":5,"startedAt":"1970-01-01T00:00:20Z","endedAt":"1970-01-01T00:00:50Z","durationSeconds":30}
                    ]}]}]}"""
                } else """{"days":[{"more":{"count":1}}]}"""
                "GET books/1" -> """{"id":1}"""
                else -> error(call.route)
            }
        }.use { device ->
            val ids = device.session.librarySync.ids + orbit.remoteLibraryId("3")
            device.credentials.save(device.session.copy(librarySync = device.session.librarySync.copy(ids = ids)))
            device.refresh()
            assertEquals("5", device.rows.snapshot().values.single().sessions.single().remoteSessionId)
        }
    }

    @Test
    fun pullMatchesUnlinkedSittingOnceAndQueuesTheOther() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET reading-history", "GET books/2351/reading-attempts" -> """{"total":0,"items":[]}"""
                "GET reading-timeline/days" -> """{"days":[{"sittings":[{"bookId":2351,"sessions":[
                    {"id":5,"format":"pdf","startedAt":"1970-01-01T00:00:20Z","endedAt":"1970-01-01T00:00:50Z","durationSeconds":30}
                ]}]}]}"""
                "GET books/2351" -> """{"id":2351}"""
                else -> error(call.route)
            }
        }.use { device ->
            for (start in listOf(1000L, 200_000L)) {
                device.journal.recordReadingSession(
                    JournalReadingSessionInput(orbitItem(), start, start + 30_000, syncState = SyncState.CLEAN),
                )
            }
            device.pull(timeline = true)
            val sessions = device.rows.snapshot().values.single().sessions
            assertEquals(2, sessions.size)
            assertEquals("5", sessions.single { it.syncState == SyncState.CLEAN }.remoteSessionId)
            assertEquals(200_000L, sessions.single { it.syncState == SyncState.DIRTY }.startedAtEpochMillis)
        }
    }

    @Test
    fun unreadAndZeroProgressStillDiscoverExactNewerLocators() = runTest {
        for (percentage in listOf(0, 1)) {
            val status = """{"status":"unread","updatedAt":"2025-01-01T00:00:00Z"}"""
            val book = card(1).dropLast(1) + ""","readingProgress":$percentage,"readStatus":$status}"""
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
                    "GET auth/me" -> fixture("auth-me")
                    "GET libraries" -> fixture("libraries")
                    "POST books/query" -> page(0, 1, book)
                    "GET reading-timeline/days" -> """{"days":[]}"""
                    "GET reading-history", "GET books/1/reading-attempts" -> """{"total":0,"items":[]}"""
                    "GET books/1" -> book
                    "GET reading-progress" -> """{"items":[{"fileId":3058,"percentage":$percentage,
                        "updatedAt":"2025-01-02T00:00:00Z","text":{"cfi":"epubcfi(/2)"}}]}"""
                    else -> error(call.route)
                }
            }.use { device ->
                device.refresh()
                assertEquals("epubcfi(/2)", device.reader.getProgress(device.item())?.cfi)
            }
        }
    }

    private fun catalogPage(call: OrbitCall, changed: Boolean): String {
        val number = call.json.getValue("pagination").jsonObject.getValue("page").toString().toInt()
        return page(number, 400, (1..200).joinToString { index ->
            val id = number * 200 + index
            when {
                id <= 5 -> card(id).dropLast(1) + ""","readingProgress":20}"""
                id == 400 && changed -> card(id).dropLast(1) + ""","personalNote":"Sample note"}"""
                changed -> card(id).dropLast(1) + ""","updatedAt":"2026-01-03T00:00:00Z"}"""
                else -> card(id)
            }
        })
    }

    private fun weeklyPage(call: OrbitCall, next: () -> Int): String {
        assertTrue("year=" in call.query && "week=" in call.query)
        return if (next() == 2) """{"items":[{"bookId":2351}]}""" else """{"items":[]}"""
    }
}
