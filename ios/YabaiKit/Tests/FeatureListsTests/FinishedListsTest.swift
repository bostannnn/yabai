import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct FinishedListsTest {
  var all: ModelStringMap<ReadableItem> {
    ModelStringMap(
      [("a", "Eclipse" as String?), ("b", "eclipse "), ("c", "Neon"), ("d", nil)].map {
        id, series in
        (
          id,
          book(id, series: series)
        )
      })
  }
  var list: UserList {
    testList(
      "list:order", name: "The Long Eclipse",
      entries: ["a", "b", "c", "d"].enumerated().compactMap { i, id in
        all[id]?.toUserListEntry(position: i, addedAtEpochMillis: 1)
      }, opened: 10
    ).copy {
      $0.createdAtEpochMillis = 5
      $0.updatedAtEpochMillis = 5
    }
  }
  @Test("a list is read to the end when the book just finished was its last unread one") func end()
  {
    #expect(list.isReadToTheEnd("d", all, ["a": finished(), "b": finished(), "c": finished()]))
    #expect(!list.isReadToTheEnd("c", all, ["a": finished(), "c": finished()]))
    #expect(
      !list.isReadToTheEnd(
        "elsewhere", all, ["a": finished(), "b": finished(), "c": finished(), "d": finished()]))
  }
  @Test("the journal keeps its books, series, time read and first day read") func journal() {
    let sessions = [session("a", 100, 60_000), session("c", 50, 30_000), session("x", 1, 9)]
    let kept = list.toFinishedList(all, sessions, nowEpochMillis: 1000)
    #expect(kept.bookCount == 4)
    #expect(kept.seriesCount == 2)
    #expect(kept.readMillis == 90_000)
    #expect(kept.startedAtEpochMillis == 50)
    #expect(kept.itemIds == ["a", "b", "c", "d"])
    #expect([kept].alreadyKeeps(list))
    #expect(![kept.copy { $0.bookCount = 3 }].alreadyKeeps(list))
  }
  func session(_ id: String, _ start: Int64, _ millis: Int64) -> JournalReadingSession {
    JournalReadingSession(
      id: "s:\(id)", itemId: id, sourceType: .LOCAL, libraryId: "l", itemTitle: id, coverUrl: nil,
      itemKind: .BOOK, format: .EPUB, mediaType: JournalMediaType.allCases[0],
      startedAtEpochMillis: start, endedAtEpochMillis: start + millis, durationMillis: millis,
      fromPercent: nil, toPercent: nil, fromPage: nil, toPage: nil, pageCount: nil)
  }
  private func book(_ id: String, series: String? = nil) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "l", title: "Book \(id)", format: .EPUB,
      bookMetadata: series.map { BookMetadata(seriesName: $0) })
  }
  private func finished() -> ItemProgressSummary {
    ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
  }
}
