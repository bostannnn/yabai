import Foundation
import Testing

@testable import FeatureJournal

struct JournalLayoutTest {
  @Test("rotating a populated journal regroups the existing panels without changing period")
  @MainActor func tabletRotation() {
    let time = JournalCurrentTimeState(timeZone: journalTestZone, clock: { jDate(10, 20) })
    let session = jSession(start: jDate(10, 19, 10), end: jDate(10, 19, 11), from: 1, to: 21)
    let state = JournalScreenState(snapshot: .init(sessions: [session]), time: time)
    for year in [false, true] {
      state.selectYear(year)
      let saved = state.saved
      let compact = state.groups(hasLists: false)
      let wide = state.groups(hasLists: false, wide: true)
      let rows = wide.flatMap(\.rows)
      #expect(rows.contains { $0.map(\.span) == (year ? [8, 4] : [7, 5]) })
      #expect(rows.flatMap { $0.flatMap(\.slots) } == compact.flatMap(\.rows).flatMap { $0.flatMap(\.slots) })
      #expect(state.saved == saved)
    }
  }
  @Test("a full month is Time, Books and Taste in rows of twelve") func test0() throws {
    let groups = journalLayout(month: true, wide: true, present: Set(JournalSlot.allCases))
    #expect(groups.map(\.label) == ["Time", "Books", "Taste"])
    #expect(
      groups[0].rows == [
        [JournalCellLayout(12, [.WhenYouRead])],
        [JournalCellLayout(7, [.ReadingDays]), JournalCellLayout(5, [.Pages])],
        [JournalCellLayout(12, [.Summary])],
      ])
    for row in groups.flatMap(\.rows) { #expect(row.reduce(0) { $0 + $1.span } == 12) }
  }
  @Test("an empty panel steps aside and its neighbour widens") func test1() throws {
    let groups = journalLayout(
      month: true, wide: true, present: [.Summary, .ReadingDays, .WhenYouRead, .WhatYouRead])
    #expect(groups.map(\.label) == ["Time", "Books"])
    #expect(
      groups[0].rows[1] == [
        JournalCellLayout(12, [.ReadingDays]),
      ])
    #expect(groups[1].rows == [[JournalCellLayout(12, [.WhatYouRead])]])
  }
  @Test("below the grid every panel is a row of its own, in the same order") func test2() throws {
    let groups = journalLayout(month: true, wide: false, present: Set(JournalSlot.allCases))
    #expect(
      groups.flatMap(\.rows).flatMap { $0 }.flatMap(\.slots) == [
        .WhenYouRead, .ReadingDays, .Pages, .Summary, .WhatYouRead, .Finished, .NeedsRating, .Lists,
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
