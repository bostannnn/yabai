import Foundation
import Testing

@testable import FeatureJournal

struct JournalAddedTests {
  @Test("Added: Java decimal formatting rounds half up") func javaDecimal() {
    #expect(javaFixedDecimal(0.25, digits: 1) == "0.3")
    #expect(javaFixedDecimal(0.35, digits: 1) == "0.4")
    #expect(javaFixedDecimal(-0.25, digits: 1) == "-0.3")
  }
  @Test("Added: every rating value label") func ratingLabels() {
    #expect(
      (1...10).map(journalRatingValueLabel) == [
        "0.5", "1.0", "1.5", "2.0", "2.5", "3.0", "3.5", "4.0", "4.5", "5.0",
      ])
  }
  @Test("Added: local midnight on 23 and 25 hour days") func daylightSaving() throws {
    let zone = try #require(TimeZone(identifier: "America/New_York"))
    let c = calendarIn(zone)
    for (month, day, hours) in [(3, 8, 23), (11, 1, 25)] {
      let date = try #require(c.date(from: DateComponents(year: 2026, month: month, day: day)))
      #expect(
        millisUntilNextLocalDay(journalMillis(date), timeZone: zone) == Int64(hours) * 3_600_000)
    }
    #expect(c.firstWeekday == 1)
    #expect(c.minimumDaysInFirstWeek == 1)
  }
  @Test("Added: remote item prefix and blank remainder") func remoteId() {
    #expect(remoteItemIdSegment("kavita:item:42", sourceType: .KAVITA) == "42")
    #expect(remoteItemIdSegment("42", sourceType: .KAVITA) == nil)
    #expect(remoteItemIdSegment("kavita:item: ", sourceType: .KAVITA) == nil)
  }
}

extension JournalAddedTests {
  @Test("Added: autumn hour buckets use Java Calendar's later repeated wall time")
  func autumnHourBuckets() throws {
    let format = ISO8601DateFormatter()
    let start = journalMillis(try #require(format.date(from: "2026-11-01T04:30:00Z")))
    let end = journalMillis(try #require(format.date(from: "2026-11-01T07:30:00Z")))
    let snapshot = JournalStateComputer(nowEpochMillis: { start }).snapshot(
      events: [], sessions: [jSession(start: start, end: end)], entries: [],
      timeZone: journalTestZone)
    let overview = computePeriodOverview(
      snapshot: snapshot, period: .MONTH, referenceEpochMillis: start,
      timeZone: journalTestZone)
    #expect(
      overview.averageReadingTimeBuckets.prefix(3).map(\.totalMillis)
        == [5_400_000, 3_600_000, 1_800_000])
    #expect(
      overview.averageReadingTimeBuckets.prefix(3).map(\.averageMillis)
        == [180_000, 120_000, 60_000])
    #expect(overview.averageReadingTimeBuckets.dropFirst(3).allSatisfy { $0.totalMillis == 0 })
    #expect(overview.stats.readingTimeMillis == 10_800_000)
  }
  @Test("Added: session day walk crosses spring DST in Sunday week") func weekWalk() throws {
    let start = jDate(3, 8)
    let end = jDate(3, 15)
    #expect(end - start == 167 * 3_600_000)
    let session = jSession(start: start, end: end)
    let days = computeActivityDays(events: [], sessions: [session], timeZone: journalTestZone)
    #expect(days.map(\.dayOfMonth) == Array(8...14))
    #expect(days.first?.readingMillis == Int64(23 * 3_600_000), "days: \(days)")
    #expect(days.dropFirst().allSatisfy { $0.readingMillis == 24 * 3_600_000 })
    #expect(calendarIn(journalTestZone).component(.weekday, from: journalDate(start)) == 1)
  }
  @Test("Added: month buckets clip a session crossing year end") func yearEndWalk() {
    let session = jSession(start: jDate(12, 31, 23, year: 2025), end: jDate(1, 1, 1))
    let snapshot = JournalStateComputer(nowEpochMillis: { jDate(1, 1, 12) }).snapshot(
      events: [], sessions: [session], entries: [], timeZone: journalTestZone)
    let previous = computePeriodOverview(
      snapshot: snapshot, period: .YEAR, referenceEpochMillis: jDate(12, 31, year: 2025),
      timeZone: journalTestZone)
    let next = computePeriodOverview(
      snapshot: snapshot, period: .YEAR, referenceEpochMillis: jDate(1, 1),
      timeZone: journalTestZone)
    #expect(previous.averageReadingTimeBuckets[11].totalMillis == 3_600_000)
    #expect(next.averageReadingTimeBuckets[0].totalMillis == 3_600_000)
  }
  @Test("Added: cover conversion uses title and optional remote ID") func coverConversion() {
    for (id, remote) in [
      ("grimmory:item:42", Optional("42")), ("42", nil), ("grimmory:item: ", nil),
    ] {
      let ref = jEntry(rating: 2, at: 0).toItemRef().copy {
        $0.itemId = id
        $0.itemPrimaryText = "Display"
      }
      let item = ref.toReadableItem()
      #expect(item.id == id)
      #expect(item.remoteId == remote)
      #expect(item.title == "Display")
      #expect(item.sourceType == ref.sourceType)
      #expect(item.libraryId == ref.libraryId)
      #expect(item.format == ref.format)
      #expect(item.kind == ref.itemKind)
      #expect(item.coverUrl == ref.coverUrl)
    }
  }
}

extension JournalAddedTests {
  @Test("Added: single rejects duplicate matches instead of accepting their first fields")
  func singleUniqueness() throws {
    let row = JournalFacetRow(label: "Fantasy", itemIds: ["known"])
    let day = jDay(22, pages: 107)
    let event = jEvent("again", type: .FINISHED)
    #expect(throws: JournalSingleError.matchCount(2)) {
      try jSingle([row, row], matching: { $0.label == "Fantasy" })
    }
    #expect(throws: JournalSingleError.matchCount(2)) { try jSingle([day, day]) }
    #expect(throws: JournalSingleError.matchCount(2)) {
      try jSingle([event, event], matching: { $0.id == "again" })
    }
    #expect(throws: JournalSingleError.matchCount(0)) { try jSingle([Int]()) }
    #expect(throws: JournalSingleError.matchCount(0)) {
      try jSingle([row], matching: { $0.label == "Missing" })
    }
    #expect(try jSingle([day]) == day)
    #expect(try jSingle([1, 2, 3], matching: { $0 == 2 }) == 2)
  }
}
