import Foundation
import Testing

@testable import FeatureJournal

struct JournalLayoutTest {
  @Test("a full month is Time, Books and Taste in rows of twelve") func test0() throws {
    let groups = journalLayout(month: true, wide: true, present: Set(JournalSlot.allCases))
    #expect(groups.map(\.label) == ["Time", "Books", "Taste"])
    #expect(
      groups[0].rows == [
        [JournalCellLayout(12, [.Summary])],
        [JournalCellLayout(7, [.ReadingDays]), JournalCellLayout(5, [.WhenYouRead, .Pages])],
      ])
    for row in groups.flatMap(\.rows) { #expect(row.reduce(0) { $0 + $1.span } == 12) }
  }
  @Test("an empty panel steps aside and its neighbour widens") func test1() throws {
    let groups = journalLayout(
      month: true, wide: true, present: [.Summary, .ReadingDays, .WhenYouRead, .WhatYouRead])
    #expect(groups.map(\.label) == ["Time", "Books"])
    #expect(
      groups[0].rows[1] == [
        JournalCellLayout(7, [.ReadingDays]), JournalCellLayout(5, [.WhenYouRead]),
      ])
    #expect(groups[1].rows == [[JournalCellLayout(12, [.WhatYouRead])]])
  }
  @Test("below the grid every panel is a row of its own, in the same order") func test2() throws {
    let groups = journalLayout(month: true, wide: false, present: Set(JournalSlot.allCases))
    #expect(
      groups.flatMap(\.rows).flatMap { $0 }.flatMap(\.slots) == [
        .Summary, .ReadingDays, .WhenYouRead, .Pages, .WhatYouRead, .Finished, .NeedsRating, .Lists,
        .Ratings, .MostRead,
      ])
    #expect(groups.flatMap(\.rows).allSatisfy { $0.count == 1 && $0[0].slots.count == 1 })
  }
  @Test("the year puts its calendar beside time and pages by month") func test3() throws {
    let groups = journalLayout(month: false, wide: true, present: Set(JournalSlot.allCases))
    #expect(
      groups[0].rows[1] == [
        JournalCellLayout(8, [.ReadingDays]), JournalCellLayout(4, [.TimeByMonth, .Pages]),
      ])
    #expect(!groups.flatMap(\.rows).flatMap { $0 }.flatMap(\.slots).contains(.WhatYouRead))
  }
}
