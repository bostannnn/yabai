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
      let compact = state.rows(hasLists: false)
      let rows = state.rows(hasLists: false, wide: true)
      #expect(rows.contains { $0.map(\.span) == [7, 5] })
      #expect(rows.flatMap { $0.flatMap(\.slots) } == compact.flatMap { $0.flatMap(\.slots) })
      #expect(state.saved == saved)
    }
  }
  private let everything = Set(JournalSlot.allCases)
  typealias Cell = JournalCellLayout

  @Test func fullMonthOpensWithTime() {
    let rows = journalLayout(month: true, wide: true, present: everything.subtracting([.TimeByMonth]))
    #expect(rows == [
      [Cell(12, [.WhenYouRead])],
      [Cell(7, [.ReadingDays]), Cell(5, [.Ratings, .Pages])],
      [Cell(7, [.WhatYouRead]), Cell(5, [.Finished])],
      [Cell(12, [.MostRead])],
      [Cell(12, [.Lists])],
    ])
  }
  @Test func emptyPanelsStepAside() {
    let rows = journalLayout(month: true, wide: true, present: [.WhenYouRead, .ReadingDays, .Pages, .WhatYouRead])
    #expect(rows == [[Cell(12, [.WhenYouRead])], [Cell(7, [.ReadingDays]), Cell(5, [.Pages])], [Cell(12, [.WhatYouRead])]])
  }
  @Test func everySetIsPlacedOnceInRowsOfTwelve() {
    for mask in 0..<(1 << everything.count) {
      let present = Set(JournalSlot.allCases.enumerated().compactMap { mask & (1 << $0.offset) != 0 ? $0.element : nil })
      for month in [true, false] {
        let expected = month ? present.subtracting([.TimeByMonth]) : present
        let rows = journalLayout(month: month, wide: true, present: present)
        for row in rows { #expect(row.map(\.span).reduce(0, +) == 12) }
        let slots = rows.flatMap { $0.flatMap(\.slots) }
        #expect(Set(slots) == expected)
        #expect(slots.count == expected.count)
      }
    }
  }
  @Test func compactOrder() {
    let rows = journalLayout(month: false, wide: false, present: everything)
    #expect(rows.allSatisfy { $0.count == 1 && $0[0].slots.count == 1 })
    #expect(rows.flatMap { $0.flatMap(\.slots) } == [.WhenYouRead, .ReadingDays, .Ratings, .Pages, .WhatYouRead,
      .Finished, .TimeByMonth, .MostRead, .Lists])
  }
  @Test func yearPairsTimeByMonthWithMostRead() {
    let rows = journalLayout(month: false, wide: true, present: everything)
    #expect(rows[3] == [Cell(5, [.TimeByMonth]), Cell(7, [.MostRead])])
  }
}
