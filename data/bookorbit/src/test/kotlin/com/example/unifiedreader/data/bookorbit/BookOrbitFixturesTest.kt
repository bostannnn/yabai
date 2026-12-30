package com.example.unifiedreader.data.bookorbit

import io.ktor.http.HttpStatusCode
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitFixturesTest {
    @Test
    fun fullDayIncludesBriefSittings() = withApi(
        Exchange("GET reading-timeline/days/2025-03-01",
            """{"day":{"day":"2025-03-01","sittings":[],"brief":{"sittings":[{"bookId":1,"sessions":[{"id":2}]}]}}}"""),
    ) {
        assertEquals(2L, history.getTimelineDay("2025-03-01").sittings.single().sessions.single().id)
    }

    @Test
    fun serverAndLibraries() = withApi(
        Exchange("GET app-info", fixture("app-info")),
        Exchange("GET auth/me", fixture("auth-me")),
        Exchange("GET libraries", fixture("libraries")),
    ) {
        val info = catalog.getServerInfo()
        assertEquals("v3.14.0", info.version)
        assertEquals("00000000-0000-4000-8000-000000000000", info.instanceId)
        assertTrue(info.hasFeature("reading-timeline"))
        val user = catalog.getMe()
        assertEquals(1L, user.id)
        assertEquals("api_key", user.authenticationMethod)
        assertTrue(user.canDownload)
        val libraries = catalog.getLibraries()
        assertEquals(listOf(2L, 3L, 4L), libraries.map { it.id })
        assertEquals(98.0, libraries.first().markAsFinishedPercentComplete)
        assertEquals(2200, libraries.first().bookCount)
    }

    @Test
    fun cardsFromBothQueryRoutes() = withApi(
        Exchange(
            "POST books/query", fixture("books-query-books"), HttpStatusCode.Created,
            """{"sort":[{"field":"lastReadAt","dir":"desc"}],"pagination":{"page":0,"size":4},
                "filter":{"type":"group","join":"AND","rules":[
                  {"type":"rule","field":"readStatus","operator":"includesAny","value":["reading","rereading"]}]}}""",
        ),
        libraryQuery(3, "library-books-comics"),
        libraryQuery(4, "library-books-manga"),
    ) {
        val query = BookOrbitQuery(
            sort = BookOrbitSort.LAST_READ_AT,
            descending = true,
            rules = listOf(BookOrbitFilterRule("readStatus", "includesAny", listOf("reading", "rereading"))),
        )
        val books = catalog.getBooksPage(query, size = 4)
        assertEquals(20, books.total)
        val first = books.items.first()
        assertEquals(listOf("Sample authors 4"), first.authors)
        assertEquals("reading", first.readStatus?.status)
        assertEquals(33.207222, first.readingProgress)
        assertEquals("epub", first.primaryFile?.format)
        val comic = catalog.getBooksPage(BookOrbitQuery(3), size = 3).items.first()
        assertNull(comic.seriesUnit)
        assertEquals("1", comic.seriesIndex)
        assertEquals(251710690L, comic.primaryFile?.sizeBytes)
        val manga = catalog.getBooksPage(BookOrbitQuery(4), size = 3).items.last()
        assertEquals("volume", manga.seriesUnit)
        assertEquals("3", manga.seriesMemberships.single().seriesIndex)
    }

    private fun libraryQuery(id: Long, name: String) = Exchange(
        "POST libraries/$id/books", fixture(name), HttpStatusCode.Created,
        """{"sort":[{"field":"addedAt","dir":"asc"}],"pagination":{"page":0,"size":3}}""",
    )

    @Test
    fun detailsAndImages() = withApi(
        Exchange("GET books/2351", fixture("book-detail-epub")),
        Exchange("GET books/5069", fixture("book-detail-cbz")),
        Exchange("GET cbz/files/5037/pages", fixture("cbz-pages")),
    ) {
        val epub = catalog.getBook(2351)
        assertEquals("Sample File.ext", epub.primaryFile?.filename)
        assertEquals("sample-fileHash", epub.primaryFile?.fileHash)
        assertEquals("Sample name 12", epub.authors.single())
        assertEquals(29L, epub.collections.single().id)
        assertNull(epub.personalNote)
        assertEquals("2025-11-12T04:52:48.128Z", epub.personalNoteUpdatedAt)
        val comic = catalog.getBook(5069)
        assertEquals("/library/Sample Folder/Sample File.ext", comic.primaryFile?.absolutePath)
        assertEquals(6001L, comic.seriesId)
        assertEquals("cbz", comic.primaryFile?.format)
        assertEquals(30, media.getPageCount(5037))
        assertEquals("$ROOT/cbz/files/5037/pages/0", media.pageUrl(5037, 0))
        assertEquals("$ROOT/books/5069/thumbnail", media.thumbnailUrl(5069))
        assertEquals("$ROOT/books/5069/cover", media.coverUrl(5069))
    }

    @Test
    fun seriesAndNextBook() = withApi(
        Exchange("GET series?page=0&size=3", fixture("series-list")),
        Exchange("GET series/6001/books?page=0&size=3", fixture("series-books")),
        Exchange("GET series/6001/books/5069/next", fixture("series-next")),
    ) {
        val series = catalog.getSeries(size = 3)
        assertEquals(1174, series.total)
        assertEquals(4777L, series.items.first().nextBookId)
        val page = catalog.getSeriesBooks(6001, size = 3)
        assertEquals(9, page.seriesInfo?.unitCounts?.get("volume"))
        assertEquals(5069L, page.items.first().id)
        val next = catalog.getNextBook(6001, 5069)
        assertEquals(5070L, next?.bookId)
        assertEquals(5038L, next?.fileId)
    }

    @Test
    fun progressSessionsAndAttempts() = withApi(
        Exchange("GET reading-progress?bookId=2351", fixture("reading-progress")),
        Exchange("GET reading-progress?fileId=2319", fixture("reading-progress")),
        Exchange("GET books/2351/sessions?page=1&pageSize=25", fixture("book-sessions")),
        Exchange("GET books/2351/reading-attempts", fixture("reading-attempts-empty")),
    ) {
        val progress = reading.getBookProgress(2351).single()
        assertEquals(2319L, progress.fileId)
        assertEquals(0.0, progress.percentage)
        assertNull(progress.updatedAt)
        assertEquals(progress, reading.getFileProgress(2319).single())
        val page = sessions.getSessions(2351)
        assertEquals(10L, page.stats?.totalSeconds)
        assertEquals(2319L, page.items.single().bookFileId)
        assertEquals(2.2, page.items.single().progressDelta)
        val attempts = sessions.getAttempts(2351)
        assertEquals(1, attempts.page)
        assertTrue(attempts.items.isEmpty())
    }

    @Test
    fun readingHistoryAndBothTimelines() = withApi(
        Exchange("GET reading-history?limit=3&offset=0&outcomes=completed&outcomes=skimmed&outcomes=abandoned", fixture("reading-history")),
        Exchange("GET reading-timeline/days?limit=3&cursor=2025-11-13", fixture("reading-timeline-days")),
        Exchange("GET user-statistics/session-timeline?year=2026&week=45", fixture("session-timeline")),
    ) {
        val reads = history.getHistory(limit = 3)
        assertEquals(8, reads.total)
        assertEquals("completed", reads.items.first().outcome)
        assertEquals(4.0, reads.items.first().personalRating)
        assertEquals(13462L, reads.months.first().seconds)
        assertNull(history.getTimelineDays(BookOrbitServerInfo(version = "99.0.0")))
        val server = BookOrbitServerInfo(features = listOf("reading-timeline"))
        val timeline = requireNotNull(history.getTimelineDays(server, 3, "2025-11-13"))
        assertEquals("2025-10-25", timeline.nextCursor)
        assertEquals("UTC", timeline.timezone)
        val sitting = timeline.days.last().sittings.single()
        assertEquals(timeline.books.single().id, sitting.bookId)
        assertEquals(92, sitting.sessions.single().secondsOnDay)
        assertEquals(127L, sitting.sessions.single().id)
        val week = history.getSessionTimeline(2026, 45)
        assertEquals("2025-09-16", week.weekStart)
        assertEquals(76L, week.items.first().id)
        assertEquals(3090L, week.items.first().bookId)
    }

    @Test
    fun collectionsAnnotationsAndBookmarks() = withApi(
        Exchange("GET collections", fixture("collections")),
        Exchange("GET collections/1/books?page=0&size=3", fixture("collection-books")),
        Exchange("GET books/2351/annotations", fixture("annotations-empty")),
        Exchange("GET books/2351/bookmarks", fixture("bookmarks-empty")),
    ) {
        assertEquals(64, collections.getCollections().first().bookCount)
        val books = collections.getBooks(1, size = 3)
        assertEquals(listOf(2351L, 2355L, 2350L), books.items.map { it.id })
        assertTrue(annotations.getAnnotations(2351).isEmpty())
        assertTrue(annotations.getBookmarks(2351).isEmpty())
    }

    @Test
    fun annotationsKeepFileAndBothPageValues() = withApi(
        Exchange("GET books/2351/annotations", fixture("annotations")),
    ) {
        val (highlight, note) = annotations.getAnnotations(2351)
        assertEquals(2351L, highlight.bookId)
        assertEquals(2319L, highlight.bookFileId)
        assertEquals("epubcfi(/6/8!/4/2,/1:0,/1:10)", highlight.cfi)
        assertEquals("Sample text 1", highlight.text)
        assertEquals("exact", highlight.positionStatus)
        assertNull(highlight.page)
        assertNull(highlight.pageno)
        assertEquals(5069L, note.bookId)
        assertEquals(5037L, note.bookFileId)
        assertEquals(2, note.page)
        assertEquals(3, note.pageno)
        assertEquals("Sample note 2", note.note)
        assertNull(note.cfi)
    }

    @Test
    fun bookmarkIncludesClientIdentity() = withApi(
        Exchange("GET books/2351/bookmarks", fixture("bookmarks")),
    ) {
        val bookmark = annotations.getBookmarks(2351).single()
        assertEquals(2L, bookmark.id)
        assertEquals(2351L, bookmark.bookId)
        assertEquals(2319L, bookmark.bookFileId)
        assertEquals("sample-clientId", bookmark.clientId)
        assertEquals("epubcfi(/6/8!/4/2/1:0)", bookmark.cfi)
        assertEquals("Sample title 1", bookmark.title)
        assertNull(bookmark.pageIndex)
    }

    @Test
    fun attemptsKeepExactAndRoundedRatings() = withApi(
        Exchange("GET books/5069/reading-attempts", fixture("reading-attempts")),
    ) {
        val result = sessions.getAttempts(5069)
        assertEquals(3, result.total)
        assertEquals(listOf(25L, 24L, 23L), result.items.map { it.id })
        val (manual, open, rated) = result.items
        assertEquals("2025-04-15", manual.startedOn)
        assertEquals("2025-04-17", manual.endedOn)
        assertEquals("completed", manual.outcome)
        assertNull(manual.personalRating)
        assertNull(open.endedOn)
        assertNull(open.outcome)
        assertEquals(5069L, rated.bookId)
        assertEquals(4.0, rated.rating)
        assertEquals(3.5, rated.ratingExact)
        assertEquals(3.5, rated.personalRating)
        assertEquals(1, rated.totalSessions)
        assertEquals(180L, rated.totalSeconds)
    }

    @Test
    fun progressWriteMapsBothServerPositions() = withApi(
        Exchange(
            "PUT reading-progress", fixture("reading-progress-write"),
            body = """{"writes":[
                {"fileId":2319,"percentage":12.5,"editedAt":"2025-11-12T04:50:00Z","text":{"cfi":"epubcfi(/6/8!/4/2/1:0)"}},
                {"fileId":5037,"percentage":10.0,"editedAt":"2025-11-12T04:50:00Z","text":{"page":2}}]}""",
        ),
    ) {
        val time = "2025-11-12T04:50:00Z"
        val cfi = "epubcfi(/6/8!/4/2/1:0)"
        val (saved, superseded) = reading.writeProgress(
            listOf(BookOrbitProgressWrite(2319, 12.5, time, cfi), BookOrbitProgressWrite(5037, 10.0, time, page = 2)),
        )
        assertEquals("saved", saved.status)
        assertEquals(2319L, saved.fileId)
        assertEquals(cfi, saved.progress?.cfi)
        assertEquals("2025-11-12T04:50:59.530Z", saved.progress?.textUpdatedAt)
        assertEquals("superseded", superseded.status)
        assertEquals(5037L, superseded.progress?.fileId)
        assertEquals(13.3, superseded.progress?.percentage)
        assertEquals(4, superseded.progress?.page)
        assertEquals("2025-11-12T04:50:59.576Z", superseded.progress?.updatedAt)
    }

    @Test
    fun statusDaysAndDetailTimestampsMapToTheSameDates() = withApi(
        Exchange(
            "PATCH books/5069/status", fixture("status-write"),
            body = """{"status":"read","startedAt":"2025-11-01","finishedAt":"2025-11-03"}""",
        ),
        Exchange(
            "GET books/5069",
            """{"readStatus":{"status":"read","startedAt":"2025-11-01T00:00:00.000Z","finishedAt":"2025-11-03T23:00:00-03:00"}}""",
        ),
    ) {
        val start = LocalDate.parse("2025-11-01")
        val end = LocalDate.parse("2025-11-03")
        val written = requireNotNull(reading.updateStatus(5069, BookOrbitStatus.READ, start, end))
        assertEquals("read", written.status)
        assertEquals("manual", written.source)
        assertEquals("2025-11-12T04:51:34.454Z", written.updatedAt)
        assertEquals(start, written.startedAt)
        assertEquals(end, written.finishedAt)
        val detail = requireNotNull(catalog.getBook(5069).readStatus)
        assertEquals(written.startedAt, detail.startedAt)
        assertEquals(written.finishedAt, detail.finishedAt)
    }
}
