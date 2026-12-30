package com.example.unifiedreader

import com.example.unifiedreader.core.model.remoteLibraryId
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitFullPullTest {
    private val catalog = List(80) { number ->
        page(number, 16_000, (1..200).joinToString { index ->
            val id = number * 200 + index
            val entry = card(id).replace(":3058,", ":$id,")
            if (id > 300) entry else entry.dropLast(1) + ""","readStatus":{"status":"read"},"readingProgress":100}"""
        })
    }
    private var changed = false

    @Test
    fun fullPullOnlyChecksBooksWithHistoryEvenWhenCardsNeverChange() = runTest {
        checkPull(setOf("2"), 686)
    }

    @Test
    fun eachSelectedLibraryGetsScopedHistoryAndTimelineOnAllThreePulls() = runTest {
        checkPull(setOf("2", "3", "4"), 690)
    }

    @Test
    fun onlyDistinctUnsentMissingBooksAddLookupsAndMissingIdsShareOneCheck() = runTest {
        val item = orbitItem(9, 12)
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/9/annotations" -> "[]"
                "GET books/7" -> throw OrbitHttpFailure(io.ktor.http.HttpStatusCode.NotFound)
                else -> error(call.route)
            }
        }.use { device ->
            val store = device.store()
            val key = store.bind(com.example.unifiedreader.feature.annotations.AnnotationItem(item))
            val passage = com.example.unifiedreader.feature.annotations.HighlightPassage(
                "{}", "Sample", 0.1, cfi = "epubcfi(/6/2!/4/2,/1:0,/1:6)",
            )
            store.add(key, passage, com.example.unifiedreader.feature.annotations.AnnotationColor.Blue)
            val row = device.marks().single()
            val dao = device.db.annotationDao()
            dao.upsert(row.copy(syncState = "CLEAN", remoteId = "1"))
            dao.upsert(row.copy(id = "Sample second", syncState = "CLEAN", remoteId = "2"))
            dao.upsert(row.copy(id = "Sample kept", itemId = 6L.localKey(), syncState = "LOCAL_ONLY"))
            dao.upsert(row.copy(id = "Sample gone", itemId = 8L.localKey(), syncState = "CLEAN"))
            repeat(2) { dao.upsert(row.copy(id = "Sample pending $it", itemId = 7L.localKey())) }
            repeat(2) { pass ->
                device.calls.clear()
                device.queue.run(device.session) { api ->
                    device.sync.plan(api, setOf(item.id), emptyList(), device.session)
                }
                device.service().full(listOf(item))
                // Two hub pages, one missing pending book and one confirmation for both IDs on the first pass.
                assertEquals(if (pass == 0) 4 else 3, device.calls.size)
                assertEquals(1, device.calls.count { it.route == "GET books/7" })
            }
        }
    }

    @Test
    fun settledDeniedBookNeedsNoRepeatCheckUntilItReappears() = runTest {
        val item = orbitItem(9, 12)
        var denied = false
        OrbitReadingDevice {
            if (denied) throw OrbitHttpFailure(io.ktor.http.HttpStatusCode.Forbidden)
            fixture("highlight-book")
        }.use { device ->
            val service = device.service()
            service.open(item)
            denied = true
            device.calls.clear()
            repeat(2) { service.full(listOf(item)) }
            assertEquals(1, device.calls.count { it.route == "GET books/9/annotations" })
            assertEquals("5", device.marks().single().remoteId)
            denied = false
            service.open(item)
            service.full(listOf(item))
            assertEquals(3, device.calls.count { it.route == "GET books/9/annotations" })
        }
    }

    private suspend fun checkPull(selected: Set<String>, expected: Int) {
        OrbitReadingDevice(::answer).use { device ->
            device.hub = { call ->
                if ("trashed" in call.query) """{"page":1,"pageSize":100,"total":0,"items":[]}"""
                else highlightPage(call.query.substringAfter("page=").substringBefore('&').toInt())
            }
            val ids = selected.map { orbit.remoteLibraryId(it) }.toSet()
            device.credentials.save(device.session.copy(librarySync = device.session.librarySync.copy(ids = ids)))
            repeat(3) { pass ->
                changed = pass == 2
                device.calls.clear()
                device.refresh()
                assertEquals(80, device.calls.count { it.route == "POST books/query" })
                assertEquals(300, device.calls.count { it.route.startsWith("GET books/") })
                val books = (1..300).toSet()
                val details = device.calls.filter { it.route.startsWith("GET books/") }
                assertEquals(books, details.map { it.route.substringAfterLast('/').toInt() }.toSet())
                val precise = device.calls.filter { it.route == "GET reading-progress" }
                assertEquals(300, precise.size)
                assertEquals(books, precise.map { it.query.substringAfter("bookId=").substringBefore('&').toInt() }.toSet())
                // 3 discovery + 80 catalogue + (2+1+1) history + 3 timeline + 300 details + 300 places
                assertEquals(13, device.calls.count { it.route == "GET annotations" })
                assertEquals(expected + 13, device.calls.size)
                val marks = device.db.annotationDao().forOwner(orbit.name, device.session.listOwner)
                assertEquals(1200, marks.size)
                assertEquals(40, marks.map { it.itemId }.distinct().size)
                for (id in selected) {
                    val scoped = device.calls.filter { "libraryId=$id" in it.query }
                    assertEquals(if (id == "2") 2 else 1, scoped.count { it.route == "GET reading-history" })
                    assertEquals(1, scoped.count { it.route == "GET reading-timeline/days" })
                }
                val rows = device.rows.snapshot()
                assertEquals(300, rows.size)
                assertEquals(if (changed) 25_000L else 20_000L, rows.getValue(1L.localKey()).sessions.single().durationMillis)
                val event = rows.getValue(2L.localKey()).events.single()
                assertEquals(day(2), event.occurredAtEpochMillis.localDay().toString())
                assertEquals(note(), rows.getValue(3L.localKey()).entry?.reviewText)
            }
        }
    }

    private fun highlightPage(page: Int): String {
        val rows = (1..100).joinToString { index ->
            val id = (page - 1) * 100 + index
            """{"id":$id,"bookId":${1 + id % 40},"text":"Sample $id","color":"#FACC15","style":"highlight",
                "cfi":"epubcfi(/6/2!/4/2,/1:0,/1:6)","createdAt":"2026-01-02T03:04:05Z"}"""
        }
        return """{"page":$page,"pageSize":100,"total":1200,"items":[$rows]}"""
    }

    private fun answer(call: OrbitCall): String = when (call.route) {
        "GET app-info" -> """{"version":"3.14.0","features":["reading-timeline"]}"""
        "GET auth/me" -> fixture("auth-me")
        "GET libraries" -> fixture("libraries")
        "POST books/query" -> catalog[call.json.getValue("pagination").jsonObject.getValue("page").toString().toInt()]
        "GET reading-history" -> if ("libraryId=2" in call.query) history(if ("offset=200" in call.query) 200 else 0)
            else """{"total":0,"items":[]}"""
        "GET reading-timeline/days" -> if ("libraryId=2" in call.query) timeline() else """{"days":[]}"""
        "GET reading-progress" -> """{"items":[]}"""
        "GET books/3" -> """{"id":3,"personalNote":"${note()}"}"""
        else -> """{"id":${call.route.removePrefix("GET books/").toLong()}}"""
    }

    private fun day(id: Int) = if (changed && id == 2) "2025-03-02" else "2025-03-01"
    private fun note() = if (changed) "Sample edit" else "Sample note"

    private fun history(offset: Int): String {
        val records = (offset + 1..minOf(300, offset + 200)).joinToString {
            """{"id":$it,"bookId":$it,"endedOn":"${day(it)}","outcome":"completed"}"""
        }
        return """{"total":300,"offset":$offset,"items":[$records]}"""
    }

    private fun timeline() = """{"days":[{"sittings":[],"brief":{"sittings":[{"bookId":1,"sessions":[
        {"id":1,"startedAt":"2025-03-01T10:00:00Z","endedAt":"2025-03-01T10:00:30Z","durationSeconds":${if (changed) 25 else 20}}
    ]}]}}]}"""
}
