import Foundation
import Testing

@testable import CoreModel

struct JournalReadingPaceTest {

  private func session(_ minutes: Int64, _ from: Double?, _ to: Double?, _ itemId: String = "book")
    -> JournalReadingSession
  {
    JournalReadingSession(
      id: "\(itemId)-\(minutes)-\(String(describing: from))-\(String(describing: to))",
      itemId: itemId, sourceType: .LOCAL, libraryId: "local", itemTitle: "Glass Meridian",
      coverUrl: nil,
      itemKind: .BOOK, format: .EPUB, mediaType: .BOOK, startedAtEpochMillis: 0,
      endedAtEpochMillis: minutes * 60_000, durationMillis: minutes * 60_000,
      fromPercent: from, toPercent: to, fromPage: nil, toPage: nil, pageCount: nil)
  }

  @Test("time left follows the pace of the sessions that moved forward")
  func case1() throws {
    let snapshot = JournalSnapshot(sessions: [
      session(12, 0, 0.25), session(8, 0.25, 0.4), session(3, 0.4, 0.3),
      session(30, 0, 0.1, "other"), session(10, nil, 0.5),
    ])
    #expect(try snapshot.readingTimeLeftMillis("book", fraction: 0.5) == 25 * 60_000)
  }
  @Test("no estimate until there is enough reading to go on")
  func case2() throws {
    #expect(
      try JournalSnapshot(sessions: [session(4, 0, 0.2)]).readingTimeLeftMillis(
        "book", fraction: 0.2) == nil)
    #expect(
      try JournalSnapshot(sessions: [session(10, 0, 0.01)]).readingTimeLeftMillis(
        "book", fraction: 0.01) == nil)
    #expect(try JournalSnapshot().readingTimeLeftMillis("book", fraction: 0.3) == nil)
  }
  @Test("no estimate once the book is done")
  func case3() throws {
    let snapshot = JournalSnapshot(sessions: [session(20, 0, 1)])
    #expect(try snapshot.readingTimeLeftMillis("book", fraction: 1) == nil)
  }
}
