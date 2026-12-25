import Foundation
import Testing

@testable import FeatureJournal

struct JournalStateComputerTest {
  @Test("opening a book for the first time does not count its saved place as pages read")
  func test0() throws {
    let oct = jDate(10, 19)
    let stats = stats(
      [jEvent(to: 0.5, page: 978, at: oct + 7_200_000)],
      [jSession(start: oct + 3_600_000, end: oct + 7_200_000, from: 958, to: 978)])
    #expect(stats.pagesRead == 20)
  }
  @Test("a jump is held to the pages the session's time allows") func test1() throws {
    let oct = jDate(10, 22)
    let minutes: Int64 = 26
    let events = [
      jEvent(type: .CONTINUED, from: 0, to: 0.6, fromPage: 1, page: 238, at: oct + minutes * 60_000)
    ]
    let sessions = [jSession(start: oct, end: oct + minutes * 60_000, from: 1, to: 238)]
    let allowed = journalPlausiblePages(.BOOK, minutes * 60_000)
    #expect(stats(events, sessions).pagesRead == allowed)
    #expect(try jSingle(days(events, sessions)).pagesRead == allowed)
    #expect(stats(events).pagesRead == 237)
  }
  @Test("a period's ratings are of the books read in it") func test2() throws {
    let oct = jDate(10, 10)
    let sep = jDate(9, 10)
    let now = book("finished-now")
    let before = book("finished-before")
    let reread = book("reread-now")
    let snapshot = snapshot(
      [
        jEvent("now", item: now, type: .FINISHED, to: 1, page: 100, at: oct),
        jEvent("before", item: before, type: .FINISHED, to: 1, page: 100, at: sep),
        jEvent("reread-before", item: reread, type: .FINISHED, to: 1, page: 100, at: sep),
      ], sessions: [jSession(item: reread, start: oct, end: oct + 600_000)],
      entries: [
        jEntry(now, rating: 8, at: oct), jEntry(before, rating: 4, at: oct),
        jEntry(reread, rating: 6, at: sep), jEntry(book("never-read"), rating: 2, at: oct),
      ], now: oct)
    #expect(overview(snapshot, oct).stats.ratingCountsByMediaType[.BOOK] == [8: 1, 6: 1])
    #expect(overview(snapshot, sep).stats.ratingCountsByMediaType[.BOOK] == [6: 1, 4: 1])
    #expect(snapshot.monthStats.ratingCountsByMediaType[.BOOK] == [8: 1, 6: 1])
  }
  @Test func hourlyTotalsReconcileWithYearAndClipAtMidnight() {
    let midnight = jDate(10, 20)
    let sessions = [midnight, jDate(1, 1)].map { jSession(start: $0 - 60_000, end: $0 + 60_000) }
    let year = computePeriodOverview(snapshot: .init(sessions: sessions), period: .YEAR,
                                     referenceEpochMillis: midnight, timeZone: journalTestZone)
    let hours = year.hourlyReading(sessions, timeZone: journalTestZone)
    #expect(hours.count == 24)
    #expect(hours[23].totalMillis == 60_000)
    #expect(hours[0].totalMillis == 120_000)
    let total = year.averageReadingTimeBuckets.reduce(Int64.zero) { $0 + $1.totalMillis }
    #expect(hours.reduce(Int64.zero) { $0 + $1.totalMillis } == total)
    #expect(journalOverviewDuration(90_062_000) == "25 h 1 min")
  }
  @Test("a day carries its reading time, a session past midnight split between its days")
  func test3() throws {
    let oct = jDate(10, 20)
    let days = days(
      [], [jSession(start: oct + 23 * 3_600_000 + 1_800_000, end: oct + 24 * 3_600_000 + 1_800_000)]
    )
    #expect(days.map(\.dayOfMonth) == [20, 21])
    #expect(days.map(\.readingMillis) == [1_800_000, 1_800_000])
  }
  @Test("first reader progress creates started event") func test4() throws {
    let event = try #require(
      buildJournalEvent(
        input: jInput(page: 4, percent: 0.2, at: 1_004), latestEvent: nil, timeZone: journalTestZone
      ))
    #expect(event.eventType == .STARTED)
    #expect(event.fromPage == nil)
    #expect(event.toPage == 4)
  }
  @Test("first completed reader progress creates finished event") func test5() throws {
    let event = try #require(
      buildJournalEvent(
        input: jInput(page: 100, percent: 1, at: 1_100, finished: true), latestEvent: nil,
        timeZone: journalTestZone))
    #expect(event.eventType == .FINISHED)
    #expect(event.fromPage == nil)
    #expect(event.toPage == 100)
  }
  @Test("small progress movement is ignored") func test6() throws {
    #expect(
      buildJournalEvent(
        input: jInput(page: 11, percent: 0.11, at: 1_011), latestEvent: jEvent(to: 0.1, page: 10),
        timeZone: journalTestZone) == nil)
  }
  @Test("meaningful progress movement creates continued event") func test7() throws {
    let event = try #require(
      buildJournalEvent(
        input: jInput(page: 14, percent: 0.14),
        latestEvent: jEvent(to: 0.1, page: 10, at: -86_400_000), timeZone: journalTestZone))
    #expect(event.eventType == .CONTINUED)
    #expect(event.fromPage == 10)
    #expect(event.toPage == 14)
  }
  @Test("same day progress updates existing journal event") func test8() throws {
    let event = try #require(
      buildJournalEvent(
        input: jInput(page: 14, percent: 0.14),
        latestEvent: jEvent("same-day", to: 0.1, page: 10, at: 1_000), timeZone: journalTestZone))
    #expect(event.id == "same-day")
    #expect(event.eventType == .STARTED)
    #expect(event.fromPage == nil)
    #expect(event.toPage == 14)
  }
  @Test("finished event is deduped after item is already finished") func test9() throws {
    #expect(
      buildJournalEvent(
        input: jInput(page: 100, percent: 1, at: 1_100, finished: true),
        latestEvent: jEvent(type: .FINISHED, to: 1, page: 100), timeZone: journalTestZone) == nil)
  }
  @Test("stats are derived from journal events only") func test10() throws {
    let stats = stats([
      jEvent(to: 0.01, page: 1),
      jEvent("book-continued", type: .CONTINUED, from: 0.01, to: 0.31, fromPage: 1, page: 31),
      jEvent("book-finished", type: .FINISHED, from: 0.31, to: 1, fromPage: 31, page: 100),
    ])
    #expect(stats.booksFinished == 1)
    #expect(stats.pagesRead == 99)
    #expect(stats.activeDays == 1)
    #expect(stats.sourceCounts == [.GRIMMORY: 3])
  }
  @Test("snapshot rating stats are scoped to current periods") func test11() throws {
    // Calendar dates retain the intended January/December periods in the fixed DST zone.
    let jan = jDate(1, 1)
    let dec = jDate(12, 1, year: 2025)
    let snapshot = snapshot(
      [
        jEvent(
          "current-finished", item: book("current"), type: .FINISHED, to: 1, page: 100, at: jan),
        jEvent("old-finished", item: book("old"), type: .FINISHED, to: 1, page: 100, at: dec),
      ],
      entries: [
        jEntry(book("current"), rating: 5, at: jan), jEntry(book("old"), rating: 3, at: jan),
      ], now: jan)
    #expect(snapshot.monthStats.ratingCountsByMediaType[.BOOK] == [5: 1])
    #expect(snapshot.yearStats.ratingCountsByMediaType[.BOOK] == [5: 1])
  }
  @Test("rating stats use item kind for PDF media classification") func test12() throws {
    let now = jDate(1, 1)
    let kavita = book("kavita:item:pdf").copy {
      $0.sourceType = .KAVITA
      $0.format = .PDF
      $0.kind = .BOOK
    }
    let grimmory = book("grimmory:item:pdf").copy {
      $0.sourceType = .GRIMMORY
      $0.format = .PDF
      $0.kind = .COMIC
    }
    let snapshot = snapshot(
      [kavita, grimmory].map {
        jEvent("\($0.id):finished", item: $0, type: .FINISHED, to: 1, page: 100, at: now)
      }, entries: [jEntry(kavita, rating: 7, at: now), jEntry(grimmory, rating: 9, at: now)],
      catalog: [kavita, grimmory], now: now)
    #expect(snapshot.monthStats.ratingCountsByMediaType[.BOOK] == [7: 1])
    #expect(snapshot.monthStats.ratingCountsByMediaType[.COMIC] == [9: 1])
  }
  @Test("period overview splits session time across hour buckets") func test13() throws {
    let april = jDate(4, 10)
    let snapshot = snapshot(
      [],
      sessions: [
        jSession(
          start: april + 10 * 3_600_000 + 45 * 60_000, end: april + 11 * 3_600_000 + 15 * 60_000)
      ], now: april)
    let view = overview(snapshot, april)
    #expect(view.stats.readingTimeMillis == 30 * 60_000)
    #expect(view.averageReadingTimeBuckets[10].averageMillis == 15 * 60_000 / 30)
    #expect(view.averageReadingTimeBuckets[11].averageMillis == 15 * 60_000 / 30)
  }
  @Test("stats add pages across event-only and session-only items") func test14() throws {
    let stats = stats(
      [jEvent("event-pages", item: book("event-item"), from: 0, to: 0.4, fromPage: 0, page: 40)],
      [
        jSession(
          item: book("session-item"), start: 1_000, end: 1_000 + 20 * 60_000, from: 0, to: 20)
      ])
    #expect(stats.pagesRead == 60)
    #expect(stats.bookPagesRead == 60)
    #expect(stats.comicPagesRead == 0)
  }
  @Test("stats avoid double counting pages when event and session describe same item") func test15()
    throws
  {
    let stats = stats(
      [jEvent("event-pages", from: 0, to: 0.4, fromPage: 0, page: 40)],
      [jSession(start: 1_000, end: 1_000 + 20 * 60_000, from: 0, to: 20)])
    #expect(stats.pagesRead == 40)
    #expect(stats.bookPagesRead == 40)
  }
  @Test("stats split pages by item kind media type") func test16() throws {
    let pdf = book("pdf-book").copy {
      $0.sourceType = .KAVITA
      $0.format = .PDF
      $0.kind = .BOOK
    }
    let comic = book("comic").copy { $0.kind = .COMIC }
    let stats = stats(
      [jEvent("pdf-book-pages", item: pdf, from: 0, to: 0.3, fromPage: 0, page: 30)],
      [jSession(item: comic, start: 1_000, end: 121_000, from: 0, to: 15)])
    #expect(stats.pagesRead == 45)
    #expect(stats.bookPagesRead == 30)
    #expect(stats.comicPagesRead == 15)
  }
  @Test("stats split active days by media type") func test17() throws {
    let pdf = book("pdf-book").copy {
      $0.sourceType = .KAVITA
      $0.format = .PDF
    }
    let stats = stats(
      [
        jEvent("book-day-1", to: 0.1, page: 10, at: jDate(4, 10)),
        jEvent("book-day-2", to: 0.2, page: 20, at: jDate(4, 11)),
      ], [jSession(item: pdf, start: jDate(4, 20), end: jDate(4, 21) + 1_000)])
    #expect(stats.activeDays == 4)
    #expect(stats.bookActiveDays == 4)
    #expect(stats.comicActiveDays == 0)
  }
  @Test("period reading time uses active duration proportionally instead of wall time")
  func test18() throws {
    let april = jDate(4, 10)
    let view = overview(
      snapshot(
        [],
        sessions: [
          jSession(
            start: april + 10 * 3_600_000, end: april + 12 * 3_600_000, duration: 30 * 60_000)
        ], now: april), april)
    #expect(view.stats.readingTimeMillis == 30 * 60_000)
    #expect(view.averageReadingTimeBuckets[10].averageMillis == 15 * 60_000 / 30)
    #expect(view.averageReadingTimeBuckets[11].averageMillis == 15 * 60_000 / 30)
  }
  @Test("activity day finished counts use item kind media classification") func test19() throws {
    let kavita = book("kavita-pdf").copy {
      $0.sourceType = .KAVITA
      $0.format = .PDF
      $0.kind = .BOOK
    }
    let grimmory = book("grimmory-pdf").copy {
      $0.sourceType = .GRIMMORY
      $0.format = .PDF
      $0.kind = .COMIC
    }
    let day = try jSingle(
      days([
        jEvent("kavita-finished", item: kavita, type: .FINISHED, to: 1, page: 100),
        jEvent("grimmory-finished", item: grimmory, type: .FINISHED, to: 1, page: 100),
      ]))
    #expect(day.finishedBooks == 1)
    #expect(day.finishedComics == 1)
  }
  @Test("calendar days match active days when a book's sessions fall on days without its events")
  func test20() throws {
    let events = [jEvent(to: 0.4, page: 40, at: jDate(4, 10, 9))]
    let sessions = [
      jSession(start: jDate(4, 11, 20), end: jDate(4, 11, 20) + 600_000, from: 40, to: 52)
    ]
    let days = days(events, sessions)
    let stats = stats(events, sessions)
    #expect(stats.activeDays == 2)
    #expect(stats.activeDays == days.count)
    #expect(days.map(\.pagesRead) == [0, 12])
    #expect(days.map(\.readingMillis) == [0, 600_000])
  }
  @Test("period overview activity days include session only reading") func test21() throws {
    let april = jDate(4, 10)
    let view = overview(
      snapshot(
        [], sessions: [jSession(start: jDate(4, 10, 10), end: jDate(4, 10, 11), from: 0, to: 20)],
        now: april), april)
    let day = try #require(view.activityDays.first)
    #expect(view.activityDays.count == 1)
    #expect(day.dayOfMonth == 10)
    #expect(day.pagesRead == 20)
    #expect(day.eventCount == 1)
    #expect(view.stats.pagesRead == 20)
    #expect(view.stats.readingTimeMillis == 3_600_000)
  }
  @Test("top facets omit items without metadata values") func test22() throws {
    let known = book("known").copy {
      $0.bookMetadata = BookMetadata(authors: ["Ursula Le Guin"], genres: ["Fantasy"])
    }
    let missing = book("missing")
    let view = finishedOverview([known, missing])
    let genres = try #require(view.topFacets.first { $0.title == "Book genres" })
    #expect(try jSingle(genres.rows, matching: { $0.label == "Fantasy" }).itemIds == [known.id])
    #expect(genres.rows.filter { $0.itemIds.contains(missing.id) }.isEmpty)
  }
  @Test("top facets include event-only finished items") func test23() throws {
    let item = book("finished").copy {
      $0.bookMetadata = BookMetadata(authors: ["Octavia Butler"], genres: ["Science Fiction"])
    }
    let genres = try #require(
      finishedOverview([item]).topFacets.first { $0.title == "Book genres" })
    #expect(genres.rows.first { $0.label == "Science Fiction" }?.itemIds == [item.id])
  }
  @Test("top facets match catalog metadata when journal item id is stale") func test24() throws {
    let stale = book("stale-id").copy { $0.title = "Same Book" }
    let fresh = book("fresh-id").copy {
      $0.title = "Same Book"
      $0.bookMetadata = BookMetadata(genres: ["Fantasy"])
    }
    let view = overview(
      snapshot(
        [
          jEvent("stale-finished", item: stale, type: .FINISHED, to: 1, page: 100, at: jDate(4, 10))
        ], catalog: [fresh], now: jDate(4, 10)), jDate(4, 10))
    let genres = try #require(view.topFacets.first { $0.title == "Book genres" })
    #expect(try jSingle(genres.rows, matching: { $0.label == "Fantasy" }).itemIds == [stale.id])
    #expect(genres.rows.filter { $0.label == "Unknown" }.isEmpty)
  }
  @Test("top facets exclude unfinished active items") func test25() throws {
    let started = book("started").copy {
      $0.bookMetadata = BookMetadata(authors: ["Started Author"], genres: ["Started Genre"])
    }
    let continued = book("continued").copy {
      $0.bookMetadata = BookMetadata(authors: ["Continued Author"], genres: ["Continued Genre"])
    }
    let session = book("session-only").copy {
      $0.bookMetadata = BookMetadata(authors: ["Session Author"], genres: ["Session Genre"])
    }
    let finished = book("finished").copy {
      $0.bookMetadata = BookMetadata(authors: ["Finished Author"], genres: ["Finished Genre"])
    }
    let april = jDate(4, 10)
    let view = overview(
      snapshot(
        [
          jEvent("started-event", item: started, to: 0.2, page: 20, at: april),
          jEvent(
            "continued-event", item: continued, type: .CONTINUED, to: 0.4, page: 40, at: april),
          jEvent("finished-event", item: finished, type: .FINISHED, to: 1, page: 100, at: april),
        ], sessions: [jSession(item: session, start: april, end: april + 1_000)],
        catalog: [started, continued, session, finished], now: april), april)
    #expect(
      Set(view.activeItems.map { $0.item.itemId })
        == Set([started.id, continued.id, session.id, finished.id]))
    let genres = try #require(view.topFacets.first { $0.title == "Book genres" })
    let authors = try #require(view.topFacets.first { $0.title == "Book authors" })
    #expect(
      try jSingle(genres.rows, matching: { $0.label == "Finished Genre" }).itemIds == [finished.id])
    #expect(
      try jSingle(authors.rows, matching: { $0.label == "Finished Author" }).itemIds == [
        finished.id
      ])
    #expect(genres.rows.filter { $0.label != "Finished Genre" }.isEmpty)
  }
  @Test("top facets exclude rating-only journal entries") func test26() throws {
    let item = book("rated-only").copy {
      $0.bookMetadata = BookMetadata(authors: ["Unopened Author"], genres: ["Unopened Genre"])
    }
    let april = jDate(4, 10)
    let view = overview(
      snapshot([], entries: [jEntry(item, rating: 8, at: april)], catalog: [item], now: april),
      april)
    #expect(view.stats.ratingCountsByMediaType[.BOOK] == nil)
    #expect(
      view.topFacets.map(\.title) == [
        "Book genres", "Book authors", "Comic genres", "Comic tags", "Comic writers",
        "Comic pencillers",
      ])
    #expect(view.topFacets.flatMap(\.rows).isEmpty)
    #expect(view.activeItems.isEmpty)
  }
  @Test("top facets split comic writers and pencillers") func test27() throws {
    let comic = book("comic").copy {
      $0.sourceType = .KAVITA
      $0.kind = .COMIC
      $0.format = .CBZ
      $0.comicMetadata = ComicMetadata(
        series: "Saga", writers: ["Brian K. Vaughan"], pencillers: ["Fiona Staples"],
        genres: ["Science Fiction"])
    }
    let view = finishedOverview([comic])
    let writers = try #require(view.topFacets.first { $0.title == "Comic writers" })
    let pencillers = try #require(view.topFacets.first { $0.title == "Comic pencillers" })
    #expect(writers.facetType == .WRITER)
    #expect(
      try jSingle(writers.rows, matching: { $0.label == "Brian K. Vaughan" }).itemIds == [comic.id])
    #expect(pencillers.facetType == .PENCILLER)
    #expect(
      try jSingle(pencillers.rows, matching: { $0.label == "Fiona Staples" }).itemIds == [comic.id])
  }
  @Test("finished shelf helper keeps only unrated finished items") func test28() throws {
    let april = jDate(4, 10)
    let rated = book("rated")
    let unrated = book("unrated")
    let extraFinishedItems = (1...30).map { book("extra-\($0)") }
    let allFinishedItems = [rated, unrated] + extraFinishedItems
    let result = snapshot(
      allFinishedItems.map {
        jEvent("\($0.id)-finished", item: $0, type: .FINISHED, to: 1, page: 100, at: april)
      }, entries: [jEntry(rated, rating: 8, at: april)], catalog: allFinishedItems, now: april)
    let view = overview(result, april)
    #expect(
      Set(finishedItemsNeedingRating(view).map { $0.item.itemId })
        == Set(allFinishedItems.map(\.id)).subtracting([rated.id]))
  }
  @Test("snapshot groups timeline into one summary per item") func test29() throws {
    let result = snapshot(
      [
        jEvent("started", to: 0.02, page: 2),
        jEvent("continued", type: .CONTINUED, from: 0.02, to: 0.2, fromPage: 2, page: 20),
        jEvent("finished", type: .FINISHED, from: 0.2, to: 1, fromPage: 20, page: 100),
      ], entries: [jEntry(rating: 4, at: 130_000)], now: 123_000)
    #expect(result.itemSummaries.count == 1)
    let summary = try #require(result.itemSummaries.first)
    #expect(summary.item.itemId == testBook.id)
    #expect(summary.events.count == 3)
    #expect(summary.isFinished)
    #expect(summary.entry?.rating == 4)
  }
  @Test("item summaries include review-only entries") func test30() throws {
    let result = snapshot([], entries: [jEntry(rating: 5, at: 130_000)], now: 123_000)
    #expect(result.itemSummaries.count == 1)
    #expect(result.itemSummaries.first?.item.itemId == testBook.id)
  }
  @Test("item summary prefers newest event cover when older events have no cover") func test31()
    throws
  {
    let old = jEvent("old-without-cover", to: 0.02, page: 2, at: 100_000).copy { $0.coverUrl = nil }
    let new = jEvent(
      "new-with-cover", type: .CONTINUED, from: 0.02, to: 0.2, fromPage: 2, page: 20, at: 130_000
    ).copy { $0.coverUrl = "https://example.test/cover.jpg" }
    #expect(
      try jSingle(snapshot([old, new], now: 123_000).itemSummaries).item.coverUrl
        == "https://example.test/cover.jpg")
  }
  @Test("item summary uses catalog display metadata and cover") func test32() throws {
    let comic = testBook.copy {
      $0.kind = .COMIC
      $0.format = .CBZ
      $0.title = "Chapter v24"
      $0.coverUrl = "https://example.test/catalog-cover.jpg"
      $0.comicMetadata = ComicMetadata(series: "Chainsaw Man", issueTitle: "Chapter v24")
    }
    let result = snapshot(
      [jEvent(item: comic, to: 0.02, page: 2).copy { $0.coverUrl = nil }], catalog: [comic],
      now: 123_000)
    let item = try jSingle(result.itemSummaries).item
    #expect(item.displayTitle == "Chainsaw Man")
    #expect(item.displaySubtitle == "Volume 24")
    #expect(item.stackLabel == "Chainsaw Man, Volume 24")
    #expect(item.coverUrl == "https://example.test/catalog-cover.jpg")
  }
  @Test("period overview scopes activity to selected month") func test33() throws {
    let result = snapshot(
      [
        jEvent("april-started", to: 0.01, page: 1, at: jDate(4, 10)),
        jEvent(
          "april-continued", type: .CONTINUED, from: 0.01, to: 0.41, fromPage: 1, page: 41,
          at: jDate(4, 26)),
        jEvent(
          "may-finished", type: .FINISHED, from: 0.41, to: 1, fromPage: 41, page: 100,
          at: jDate(5, 2)),
      ], now: jDate(5, 2))
    let april = overview(result, jDate(4, 26))
    let may = overview(result, jDate(5, 2))
    #expect(april.stats.pagesRead == 40)
    #expect(april.stats.activeDays == 2)
    #expect(april.stats.booksFinished == 0)
    #expect(april.activityDays.map(\.dayOfMonth) == [10, 26])
    #expect(may.stats.pagesRead == 59)
    #expect(may.stats.booksFinished == 1)
    #expect(may.finishedItems.map { $0.item.itemId } == [testBook.id])
  }
  @Test("first journal timestamp uses earliest activity or entry") func test34() throws {
    let result = JournalSnapshot(
      events: [jEvent("may-started", to: 0.05, page: 5, at: jDate(5, 2))],
      entries: [jEntry(rating: 4, at: jDate(4, 10))])
    #expect(result.firstJournalAtEpochMillis() == jDate(4, 10))
  }
  @Test("millis until next local day advances to midnight") func test35() throws {
    #expect(millisUntilNextLocalDay(jDate(4, 10, 23, 30), timeZone: journalTestZone) == 1_800_000)
  }
}
private func book(_ id: String) -> ReadableItem { testBook.copy { $0.id = id } }
private func stats(_ events: [JournalReadingEvent], _ sessions: [JournalReadingSession] = [])
  -> JournalStats
{ computeStats(events: events, sessions: sessions, timeZone: journalTestZone) }
private func days(_ events: [JournalReadingEvent], _ sessions: [JournalReadingSession] = [])
  -> [JournalActivityDay]
{ computeActivityDays(events: events, sessions: sessions, timeZone: journalTestZone) }
private func snapshot(
  _ events: [JournalReadingEvent], sessions: [JournalReadingSession] = [],
  entries: [ItemJournalEntry] = [], catalog: [ReadableItem] = [], now: Int64
) -> JournalSnapshot {
  JournalStateComputer(nowEpochMillis: { now }).snapshot(
    events: events, sessions: sessions, entries: entries,
    catalogItemsById: ModelStringMap(catalog.map { ($0.id, $0) }), timeZone: journalTestZone)
}
private func overview(_ snapshot: JournalSnapshot, _ now: Int64) -> JournalPeriodOverview {
  computePeriodOverview(
    snapshot: snapshot, period: .MONTH, referenceEpochMillis: now, timeZone: journalTestZone)
}
private func finishedOverview(_ items: [ReadableItem]) -> JournalPeriodOverview {
  let now = jDate(4, 10)
  return overview(
    snapshot(
      items.map {
        jEvent("\($0.id)-finished", item: $0, type: .FINISHED, to: 1, page: 100, at: now)
      }, catalog: items, now: now), now)
}
