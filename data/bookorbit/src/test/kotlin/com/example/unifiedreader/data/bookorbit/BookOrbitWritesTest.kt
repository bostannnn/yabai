package com.example.unifiedreader.data.bookorbit

import com.example.unifiedreader.core.model.runSuspendCatching
import io.ktor.http.HttpStatusCode
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitWritesTest {
    private val start = "2026-01-02T03:04:05Z"
    private val end = "2026-01-02T03:05:05Z"
    private val firstDay = LocalDate.parse("2026-01-02")
    private val lastDay = LocalDate.parse("2026-01-03")

    @Test
    fun progressCarriesClientTimeAndReturnsServerTime() = withApi(
        Exchange(
            "PUT reading-progress",
            response = """{"results":[
                {"fileId":1,"status":"saved","progress":{"fileId":1,"percentage":12.5,"updatedAt":"$end","text":{"cfi":"abc"}}},
                {"fileId":2,"status":"superseded","progress":{"fileId":2,"percentage":50,"updatedAt":"$end","text":{"page":8}}}]}""",
            body = """{"writes":[
                {"fileId":1,"percentage":12.5,"editedAt":"$start","text":{"cfi":"abc"}},
                {"fileId":2,"percentage":25.0,"editedAt":"$start","text":{"page":4}}]}""",
        ),
        Exchange("DELETE reading-progress/2"),
    ) {
        val results = reading.writeProgress(
            listOf(
                BookOrbitProgressWrite(1, 12.5, start, cfi = "abc"),
                BookOrbitProgressWrite(2, 25.0, start, page = 4),
            ),
        )
        assertEquals(listOf("saved", "superseded"), results.map { it.status })
        assertEquals(end, results.first().progress?.updatedAt)
        assertEquals("abc", results.first().progress?.cfi)
        assertEquals(8, results.last().progress?.page)
        reading.deleteProgress(2)
    }

    private fun batch(ids: LongRange): Exchange {
        val writes = ids.joinToString { """{"fileId":$it,"percentage":1.0,"editedAt":"$start"}""" }
        val results = ids.joinToString {
            """{"fileId":$it,"status":"saved","progress":{"fileId":$it,"percentage":1.0,"updatedAt":"$end"}}"""
        }
        return Exchange("PUT reading-progress", """{"results":[$results]}""", body = """{"writes":[$writes]}""")
    }

    @Test
    fun chunkingPreservesOrderAndSkipsEmptyCalls() = withApi(batch(1L..25L), batch(26L..50L), batch(51L..51L)) {
        assertTrue(reading.writeProgress(emptyList()).isEmpty())
        val ids = (1L..51L).toList()
        val results = reading.writeProgress(ids.map { BookOrbitProgressWrite(it, 1.0, start) })
        assertEquals(ids, results.map { it.fileId })
    }

    @Test
    fun clientSessionIdAndServerDeletionIdAreDifferent() = withApi(
        Exchange(
            "POST books/files/12/sessions",
            body = """{"sessionId":"client-id","startedAt":"$start","endedAt":"$end","durationSeconds":60,
                "progressDelta":2.5,"endProgress":45.0,"source":"android"}""",
        ),
        Exchange(
            "POST books/files/12/sessions",
            body = """{"sessionId":"short","startedAt":"$start","endedAt":"$end","durationSeconds":6,"source":"android"}""",
        ),
        Exchange("DELETE books/9/sessions/10"),
    ) {
        sessions.createSession(12, BookOrbitSessionWrite("client-id", start, end, 60, 2.5, 45.0))
        sessions.createSession(12, BookOrbitSessionWrite("short", start, end, 6))
        sessions.deleteSession(9, 10)
    }

    @Test
    fun statusUsesDaysAndNullsAreExplicitOnlyForClearing() = withApi(
        Exchange("PATCH books/9/status", body = """{"status":"read","startedAt":"2026-01-02","finishedAt":"2026-01-03"}"""),
        Exchange("PATCH books/9/status", body = """{"status":"want_to_read"}"""),
        Exchange("PATCH books/9/personal-rating", body = """{"rating":3.5}"""),
        Exchange("PATCH books/9/personal-rating", body = """{"rating":null}"""),
        Exchange("PATCH books/9/personal-note", body = """{"note":"memo"}"""),
        Exchange("PATCH books/9/personal-note", body = """{"note":null}"""),
    ) {
        reading.updateStatus(9, BookOrbitStatus.READ, firstDay, lastDay)
        reading.updateStatus(9, BookOrbitStatus.WANT_TO_READ)
        reading.updateRating(9, 3.5)
        reading.updateRating(9, null)
        reading.updateNote(9, "memo")
        reading.updateNote(9, null)
    }

    @Test
    fun invalidWritesAreRejectedBeforeSending() = withApi {
        for (rating in listOf(0.0, 3.25, 5.5)) {
            assertTrue(runSuspendCatching { reading.updateRating(9, rating) }.exceptionOrNull() is IllegalArgumentException)
        }
        assertTrue(runSuspendCatching { BookOrbitSessionWrite("x".repeat(65), start, end, 60) }.isFailure)
        assertTrue(runSuspendCatching { history.getHistory(limit = 201) }.exceptionOrNull() is IllegalArgumentException)
    }

    @Test
    fun acceptsBothRatingBoundaries() = withApi(
        Exchange("PATCH books/9/personal-rating", body = """{"rating":0.5}"""),
        Exchange("PATCH books/9/personal-rating", body = """{"rating":5.0}"""),
    ) {
        reading.updateRating(9, 0.5)
        reading.updateRating(9, 5.0)
    }

    @Test
    fun attemptWrites() = withApi(
        Exchange(
            "POST books/9/reading-attempts",
            body = """{"startedOn":"2026-01-02","endedOn":"2026-01-03","outcome":"completed"}""",
        ),
        Exchange("POST books/9/reading-attempts/start-reread", body = """{"resetProgress":false}"""),
        Exchange("DELETE books/9/reading-attempts/11"),
    ) {
        sessions.createAttempt(9, firstDay, lastDay, "completed")
        sessions.startReread(9, resetProgress = false)
        sessions.deleteAttempt(9, 11)
    }

    @Test
    fun collectionOrderAndMembershipBodies() = withApi(
        Exchange(
            "POST collections", """{"id":7,"name":"Mixed"}""", HttpStatusCode.Created,
            """{"name":"Mixed","icon":"Library","description":"Mine"}""",
        ),
        Exchange("POST collections/7/books", body = """{"bookIds":[42,9]}"""),
        Exchange("DELETE collections/7/books", body = """{"bookIds":[9,42]}"""),
    ) {
        assertEquals(7L, collections.create("Mixed", "Mine")?.id)
        collections.addBooks(7, listOf(42, 9))
        collections.removeBooks(7, listOf(9, 42))
    }

    @Test
    fun epubHighlightAndComicNote() = withApi(
        Exchange(
            "POST books/9/annotations", """{"id":5,"cfi":"range"}""", HttpStatusCode.Created,
            """{"bookFileId":12,"cfi":"range","text":"line","note":"memo","color":"red","chapterTitle":"One"}""",
        ),
        Exchange("PATCH books/9/annotations/5", body = """{"note":"edited"}"""),
        Exchange("DELETE books/9/annotations/5"),
        Exchange(
            "POST books/8/annotations", """{"id":6,"page":{"page":4}}""", HttpStatusCode.Created,
            """{"bookFileId":11,"page":{"page":4},"text":"","note":"memo"}""",
        ),
    ) {
        val highlight = BookOrbitAnnotation(
            bookFileId = 12, cfi = "range", text = "line", note = "memo", color = "red", chapterTitle = "One",
        )
        assertEquals(5L, annotations.createAnnotation(9, highlight)?.id)
        annotations.updateAnnotation(9, 5, BookOrbitAnnotationEdit(note = "edited"))
        annotations.deleteAnnotation(9, 5)
        val note = BookOrbitAnnotation(bookFileId = 11, page = 4, note = "memo")
        assertEquals(4, annotations.createAnnotation(8, note)?.page)
    }

    @Test
    fun mapsPageIndexAndToleratesUnknownAttemptOutcomes() = withApi(
        Exchange("GET books/9/bookmarks", """[{"id":5,"bookFileId":2,"pageIndex":0,"title":"Here"}]"""),
        Exchange(
            "GET books/9/reading-attempts",
            """{"items":[{"id":7,"outcome":"future","rating":4}],"page":1,"pageSize":20,"total":1}""",
        ),
    ) {
        assertEquals(0, annotations.getBookmarks(9).single().pageIndex)
        val attempt = sessions.getAttempts(9).items.single()
        assertEquals("future", attempt.outcome)
        assertEquals(4.0, attempt.personalRating)
    }

    @Test
    fun bookmarksUseOneLocation() = withApi(
        Exchange("POST books/9/bookmarks", body = """{"bookFileId":12,"cfi":"place","title":"Here"}"""),
        Exchange("POST books/7/bookmarks", body = """{"bookFileId":10,"page":3,"title":"There"}"""),
        Exchange("DELETE books/9/bookmarks/4"),
    ) {
        annotations.createBookmark(9, BookOrbitBookmark(bookFileId = 12, cfi = "place", title = "Here"))
        annotations.createBookmark(7, BookOrbitBookmark(bookFileId = 10, page = 3, title = "There"))
        annotations.deleteBookmark(9, 4)
    }
}
